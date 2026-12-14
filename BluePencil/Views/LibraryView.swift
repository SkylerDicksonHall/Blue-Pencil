import SwiftUI
import SwiftData

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Manuscript.importedAt, order: .reverse) private var manuscripts: [Manuscript]

    @State private var showingImporter = false
    @State private var showingSettings = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Group {
                if manuscripts.isEmpty {
                    ContentUnavailableView {
                        Label("No Manuscripts", systemImage: "book.closed")
                    } description: {
                        Text("Import a manuscript (PDF, RTF, TXT or Markdown) to get an AI editorial evaluation.")
                    } actions: {
                        Button("Import Manuscript") { showingImporter = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(manuscripts) { m in
                            NavigationLink(value: m) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(m.title).font(.headline)
                                    Text("\(m.wordCount.formatted()) words · \(m.evaluations.count) evaluation\(m.evaluations.count == 1 ? "" : "s")")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { manuscripts[$0] }.forEach(context.delete)
                        }
                    }
                }
            }
            .navigationTitle("Manuscripts")
            .navigationDestination(for: Manuscript.self) { ManuscriptDetailView(manuscript: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingImporter = true } label: { Image(systemName: "plus") }
                }
            }
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: ManuscriptImporter.supportedTypes) { result in
                importFile(result)
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .alert("Import Failed", isPresented: .constant(importError != nil)) {
                Button("OK") { importError = nil }
            } message: { Text(importError ?? "") }
            .onAppear { if KeychainStore.load() == nil { showingSettings = true } }
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let text = try ManuscriptImporter.extractText(from: url)
            let title = url.deletingPathExtension().lastPathComponent
            context.insert(Manuscript(title: title, text: text))
        } catch {
            importError = error.localizedDescription
        }
    }
}
