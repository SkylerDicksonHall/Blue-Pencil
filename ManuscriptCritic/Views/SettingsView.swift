import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = KeychainStore.load() ?? ""
    @AppStorage(ClaudeModel.evaluationDefaultKey) private var evaluationModel = ClaudeModel.opus
    @AppStorage(ClaudeModel.chatDefaultKey) private var chatModel = ClaudeModel.opus

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("sk-ant-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Anthropic API Key")
                } footer: {
                    Text("Create a key at console.anthropic.com. It's stored only in this device's Keychain and sent only to api.anthropic.com.")
                }
                if KeychainStore.load() != nil {
                    Section {
                        Button("Remove Key", role: .destructive) {
                            KeychainStore.delete()
                            apiKey = ""
                        }
                    }
                }
                Section {
                    Picker("Evaluations", selection: $evaluationModel) {
                        ForEach(ClaudeModel.allCases) { Text($0.name).tag($0) }
                    }
                    Picker("Chat", selection: $chatModel) {
                        ForEach(ClaudeModel.allCases) { Text($0.name).tag($0) }
                    }
                } header: {
                    Text("Default Models")
                } footer: {
                    Text("""
                    Opus: \(ClaudeModel.opus.blurb)
                    Sonnet: \(ClaudeModel.sonnet.blurb)
                    Both can read a full novel. You can also pick a model for each evaluation. \
                    A conversation keeps the model it started with.
                    """)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty { KeychainStore.save(trimmed) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
