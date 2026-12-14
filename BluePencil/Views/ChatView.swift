import SwiftUI
import SwiftData

/// Follow-up conversation with Claude about one evaluation.
struct ChatView: View {
    @Environment(\.modelContext) private var context
    let evaluation: Evaluation

    @State private var draft: String
    @State private var isSending = false
    @State private var isThinking = false
    @State private var streamingText = ""
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    @State private var confirmingClear = false
    @FocusState private var inputFocused: Bool
    /// The model for a conversation that hasn't started yet (defaults to the Settings choice).
    @State private var newChatModel: ClaudeModel

    init(evaluation: Evaluation, draft: String = "") {
        self.evaluation = evaluation
        _draft = State(initialValue: draft)
        let saved = UserDefaults.standard.string(forKey: ClaudeModel.chatDefaultKey)
        _newChatModel = State(initialValue: ClaudeModel.from(saved))
    }

    private var messages: [ChatMessage] { evaluation.sortedChat }

    /// A started conversation keeps its model; conversations from before model choice were Opus.
    private var chatModel: ClaudeModel {
        if let id = evaluation.chatModelID { return ClaudeModel.from(id) }
        return messages.isEmpty ? newChatModel : .opus
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if messages.isEmpty && !isSending {
                        suggestions
                    } else {
                        Text(chatModel.name)
                            .font(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                    ForEach(messages) { message in
                        Bubble(text: message.text, isUser: message.isUser)
                            .id(message.persistentModelID)
                    }
                    if isSending {
                        Bubble(text: streamingText, isUser: false, placeholder: isThinking || streamingText.isEmpty)
                            .id("streaming")
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: streamingText) { proxy.scrollTo("streaming", anchor: .bottom) }
            .onChange(of: messages.count) {
                if let last = messages.last { withAnimation { proxy.scrollTo(last.persistentModelID, anchor: .bottom) } }
            }
            .onAppear {
                if let last = messages.last { proxy.scrollTo(last.persistentModelID, anchor: .bottom) }
            }
        }
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationTitle("Discuss")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !messages.isEmpty {
                Menu {
                    Button("Clear Conversation", systemImage: "trash", role: .destructive) {
                        confirmingClear = true
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                .disabled(isSending)
            }
        }
        .confirmationDialog("Clear this conversation?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear", role: .destructive, action: clearConversation)
        }
        .alert("Couldn't Send", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .onDisappear { task?.cancel() }
    }

    // MARK: - Subviews

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ask about the evaluation, push back on it, or ask for help revising.")
                .font(.subheadline).foregroundStyle(.secondary)
            Picker("Model", selection: $newChatModel) {
                ForEach(ClaudeModel.allCases) { Text($0.shortName).tag($0) }
            }
            .pickerStyle(.segmented)
            ForEach(suggestedQuestions, id: \.self) { q in
                Button {
                    draft = q
                    send()
                } label: {
                    Text(q)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(.bottom, 8)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Ask a follow-up question…", text: $draft, axis: .vertical)
                .lineLimit(1...6)
                .focused($inputFocused)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                .disabled(isSending)
            if isSending {
                Button { task?.cancel() } label: {
                    Image(systemName: "stop.circle.fill").font(.title)
                }
                .accessibilityLabel("Stop")
            } else {
                Button(action: send) {
                    Image(systemName: "arrow.up.circle.fill").font(.title)
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send")
            }
        }
        .padding(.horizontal).padding(.vertical, 8)
        .background(.bar)
    }

    private var suggestedQuestions: [String] {
        guard let report = evaluation.report else { return [] }
        var qs: [String] = []
        if let first = report.revisionPriorities.first {
            qs.append("Walk me through how to tackle your top priority: “\(first)”")
        }
        if let weakest = report.categories.min(by: { $0.score < $1.score }) {
            qs.append("Why did \(weakest.name) get a \(weakest.score)? Show me where it goes wrong.")
        }
        qs.append("What's working best that I should be careful not to lose in revision?")
        qs.append("Show me how you'd revise the first page, keeping my voice.")
        return qs
    }

    // MARK: - Sending

    private func send() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isSending else { return }
        guard let key = KeychainStore.load() else {
            errorMessage = "Add your Anthropic API key in Settings first."
            return
        }
        guard let manuscript = evaluation.manuscript else { return }

        // Freeze the context header the first time, so the conversation's prefix never changes.
        if evaluation.chatHeader == nil {
            var header = ClaudeClient.Input(manuscript).header
            if !evaluation.focus.isEmpty {
                header += "\nThe author asked this evaluation to focus on: \(evaluation.focus)"
            }
            evaluation.chatHeader = header
        }

        let history = messages
        let model = chatModel
        evaluation.chatModelID = model.rawValue   // locked for the rest of this conversation
        let userMessage = ChatMessage(role: "user", text: question,
                                      sequence: (history.last?.sequence ?? -1) + 1)
        userMessage.evaluation = evaluation
        context.insert(userMessage)
        draft = ""
        inputFocused = false

        let input = ClaudeClient.ChatInput(
            model: model,
            manuscriptText: manuscript.text,
            header: evaluation.chatHeader ?? "",
            reportJSON: String(decoding: evaluation.reportJSON, as: UTF8.self),
            turns: (history + [userMessage]).map {
                .init(role: $0.role, text: $0.text, contentJSON: $0.contentJSON)
            })

        isSending = true
        isThinking = true
        streamingText = ""

        task = Task {
            defer { isSending = false; streamingText = "" }
            do {
                let result = try await ClaudeClient(apiKey: key).chat(input) { event in
                    switch event {
                    case .thinking: isThinking = streamingText.isEmpty
                    case .text(let text): isThinking = false; streamingText = text
                    }
                }
                var shown = result.text
                if result.stopReason == "max_tokens" { shown += "\n\n*(Reply cut off at the length limit.)*" }
                let reply = ChatMessage(role: "assistant", text: shown,
                                        contentJSON: ClaudeClient.encodeBlocks(result.blocks),
                                        sequence: userMessage.sequence + 1)
                reply.evaluation = evaluation
                context.insert(reply)
            } catch {
                // Nothing was answered: take the question back off the end of the conversation
                // (removing the *last* turn keeps the history append-only) and restore the draft.
                context.delete(userMessage)
                draft = question
                if history.isEmpty {   // the conversation never started: unlock its model
                    evaluation.chatModelID = nil
                    evaluation.chatHeader = nil
                }
                if !Self.isCancellation(error) { errorMessage = error.localizedDescription }
            }
        }
    }

    private func clearConversation() {
        evaluation.chatMessages.forEach(context.delete)
        evaluation.chatHeader = nil
        evaluation.chatModelID = nil
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }
}

private struct Bubble: View {
    let text: String
    let isUser: Bool
    var placeholder = false

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 40) }
            Group {
                if placeholder {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Thinking…").foregroundStyle(.secondary)
                    }
                } else {
                    Text(rendered).textSelection(.enabled)
                }
            }
            .padding(12)
            .background(isUser ? Color.accentColor.opacity(0.18) : Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 16))
            if !isUser { Spacer(minLength: 24) }
        }
    }

    /// Renders **bold**, *italics* and the like; keeps line breaks.
    private var rendered: AttributedString {
        (try? AttributedString(markdown: text, options: .init(
            interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
