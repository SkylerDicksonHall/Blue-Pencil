import Foundation
import SwiftData

@Model
final class Manuscript {
    var title: String
    var genre: String
    var authorNotes: String
    var text: String
    var importedAt: Date
    @Relationship(deleteRule: .cascade, inverse: \Evaluation.manuscript)
    var evaluations: [Evaluation] = []

    init(title: String, genre: String = "", authorNotes: String = "", text: String) {
        self.title = title
        self.genre = genre
        self.authorNotes = authorNotes
        self.text = text
        self.importedAt = .now
    }

    var wordCount: Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    var sortedEvaluations: [Evaluation] {
        evaluations.sorted { $0.createdAt > $1.createdAt }
    }
}

@Model
final class Evaluation {
    var createdAt: Date
    var focus: String
    /// Raw JSON returned by the model; decoded on demand into `EvaluationReport`.
    var reportJSON: Data
    var inputTokens: Int
    var outputTokens: Int
    var manuscript: Manuscript?
    /// Title/genre/notes as they were when the chat started. Frozen so the conversation's
    /// prefix never changes (see ClaudeClient+Chat.swift).
    var chatHeader: String?
    /// The model that wrote this evaluation (nil = saved before model choice existed: Opus).
    var modelID: String?
    /// The model this evaluation's conversation uses. Set at the first question and kept for
    /// the whole conversation: switching models mid-chat would discard Claude's earlier
    /// reasoning and pay to re-cache the manuscript.
    var chatModelID: String?
    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.evaluation)
    var chatMessages: [ChatMessage] = []

    init(focus: String, model: ClaudeModel, reportJSON: Data, inputTokens: Int, outputTokens: Int) {
        self.createdAt = .now
        self.modelID = model.rawValue
        self.focus = focus
        self.reportJSON = reportJSON
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
    }

    var model: ClaudeModel { ClaudeModel.from(modelID) }

    var sortedChat: [ChatMessage] {
        chatMessages.sorted { $0.sequence < $1.sequence }
    }

    var report: EvaluationReport? {
        try? JSONDecoder().decode(EvaluationReport.self, from: reportJSON)
    }
}
