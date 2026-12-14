import SwiftUI
import SwiftData

@main
struct BluePencilApp: App {
    var body: some Scene {
        WindowGroup {
            LibraryView()
        }
        .modelContainer(for: [Manuscript.self, Evaluation.self, ChatMessage.self])
    }
}
