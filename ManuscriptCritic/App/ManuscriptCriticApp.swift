import SwiftUI
import SwiftData

@main
struct ManuscriptCriticApp: App {
    var body: some Scene {
        WindowGroup {
            LibraryView()
        }
        .modelContainer(for: [Manuscript.self, Evaluation.self, ChatMessage.self])
    }
}
