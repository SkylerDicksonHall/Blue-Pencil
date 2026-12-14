import SwiftUI
import SwiftData

struct ManuscriptDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var manuscript: Manuscript

    @State private var focus = ""
    @State private var isEvaluating = false
    @State private var phase = ""
    @State private var receivedChars = 0
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    @State private var newEvaluation: Evaluation?

    var body: some View {
        Form {
            Section("Details") {
                TextField("Title", text: $manuscript.title)
                TextField("Genre (optional)", text: $manuscript.genre)
                TextField("Notes for the editor (optional)", text: $manuscript.authorNotes, axis: .vertical)
                    .lineLimit(2...5)
                LabeledContent("Words", value: manuscript.wordCount.formatted())
            }

            Section {
                TextField("e.g. Is the middle too slow? Does the villain work?", text: $focus, axis: .vertical)
                    .lineLimit(1...4)
                    .disabled(isEvaluating)
                if isEvaluating {
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading) {
                            Text(phase)
                            if receivedChars > 0 {
                                Text("\(receivedChars.formatted()) characters received")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("Cancel", role: .cancel) { task?.cancel() }
                    }
                } else {
                    Button {
                        startEvaluation()
                    } label: {
                        Label("Evaluate Manuscript", systemImage: "sparkles")
                    }
                }
            } header: {
                Text("New Evaluation")
            } footer: {
                Text("A full novel can take several minutes. Estimated input: ~\(estimatedTokens.formatted()) tokens.")
            }

            if !manuscript.evaluations.isEmpty {
                Section("Past Evaluations") {
                    ForEach(manuscript.sortedEvaluations) { eval in
                        NavigationLink(value: eval) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(eval.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    if !eval.focus.isEmpty {
                                        Text(eval.focus).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                Spacer()
                                if let score = eval.report?.overallScore {
                                    ScoreBadge(score: score)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { manuscript.sortedEvaluations[$0] }.forEach(context.delete)
                    }
                }
            }

            Section("Preview") {
                Text(String(manuscript.text.prefix(1500)) + (manuscript.text.count > 1500 ? "…" : ""))
                    .font(.callout.leading(.loose))
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(manuscript.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Evaluation.self) { EvaluationView(evaluation: $0) }
        .navigationDestination(item: $newEvaluation) { EvaluationView(evaluation: $0) }
        .alert("Evaluation Failed", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .onDisappear { task?.cancel() }
    }

    /// Rough estimate: ~1.35 tokens per English word.
    private var estimatedTokens: Int { Int(Double(manuscript.wordCount) * 1.35) }

    private func startEvaluation() {
        guard let key = KeychainStore.load() else {
            errorMessage = "Add your Anthropic API key in Settings first."
            return
        }
        isEvaluating = true
        phase = "Sending manuscript…"
        receivedChars = 0
        let focusText = focus.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = ClaudeClient.Input(manuscript)

        task = Task {
            defer { isEvaluating = false }
            do {
                let result = try await ClaudeClient(apiKey: key).evaluate(input, focus: focusText) { p, n in
                    phase = p
                    receivedChars = n
                }
                let eval = Evaluation(focus: focusText, reportJSON: result.reportJSON,
                                      inputTokens: result.inputTokens, outputTokens: result.outputTokens)
                eval.manuscript = manuscript
                context.insert(eval)
                focus = ""
                newEvaluation = eval
            } catch is CancellationError {
                // user cancelled
            } catch let error as URLError where error.code == .cancelled {
                // user cancelled
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
