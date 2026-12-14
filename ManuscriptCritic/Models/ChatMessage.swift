import Foundation
import SwiftData

/// One turn of the follow-up conversation about an evaluation.
@Model
final class ChatMessage {
    var role: String            // "user" | "assistant"
    var text: String            // what's shown in the bubble
    /// Assistant turns: the raw content blocks from the API (thinking blocks + signatures
    /// included), replayed unchanged in later requests.
    var contentJSON: Data?
    var sequence: Int
    var createdAt: Date
    var evaluation: Evaluation?

    init(role: String, text: String, contentJSON: Data? = nil, sequence: Int) {
        self.role = role
        self.text = text
        self.contentJSON = contentJSON
        self.sequence = sequence
        self.createdAt = .now
    }

    var isUser: Bool { role == "user" }
}
