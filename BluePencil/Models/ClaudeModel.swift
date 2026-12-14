import Foundation

/// The models users can choose between. Both have a 1M-token context window,
/// so either can read a full novel in one pass.
enum ClaudeModel: String, CaseIterable, Identifiable, Sendable {
    case opus = "claude-opus-5-5"
    case sonnet = "claude-sonnet-5-5"

    var id: String { rawValue }

    /// UserDefaults keys for the defaults chosen in Settings.
    static let evaluationDefaultKey = "evaluationModel"
    static let chatDefaultKey = "chatModel"

    /// Looks up a stored model ID. Records saved before model choice existed were all Opus.
    static func from(_ id: String?) -> ClaudeModel {
        id.flatMap(ClaudeModel.init(rawValue:)) ?? .opus
    }

    var name: String {
        switch self {
        case .opus: "Claude Opus 5.5"
        case .sonnet: "Claude Sonnet 5.5"
        }
    }

    var shortName: String {
        switch self {
        case .opus: "Opus"
        case .sonnet: "Sonnet"
        }
    }

    var blurb: String {
        switch self {
        case .opus: "Most thorough and insightful critique."
        case .sonnet: "About half the cost and faster. Critiques may be less incisive."
        }
    }

    /// USD per million tokens.
    var inputPrice: Double { self == .opus ? 4 : 2 }
    var outputPrice: Double { self == .opus ? 20 : 10 }

    /// Rough cost of one evaluation: the whole manuscript in, plus ~10k tokens of
    /// reasoning and report out.
    func estimatedEvaluationCost(inputTokens: Int) -> Double {
        (Double(inputTokens) * inputPrice + 10_000 * outputPrice) / 1_000_000
    }
}
