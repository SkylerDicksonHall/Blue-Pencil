import Foundation

/// The structured critique Claude returns. Must stay in sync with `EvaluationReport.jsonSchema`.
struct EvaluationReport: Codable, Hashable {
    struct Category: Codable, Hashable, Identifiable {
        var id: String { name }
        let name: String
        let score: Int            // 1–10
        let assessment: String
        let strengths: [String]
        let weaknesses: [String]
        let examples: [Example]
    }

    struct Example: Codable, Hashable, Identifiable {
        var id: String { quote + comment }
        let quote: String         // short excerpt from the manuscript
        let comment: String
    }

    struct Market: Codable, Hashable {
        let apparentGenre: String
        let targetAudience: String
        let comparableTitles: [String]
        let wordCountAssessment: String
        let readiness: String     // e.g. "Needs major revision", "Query-ready"
    }

    let overallScore: Int
    let logline: String
    let summary: String
    let categories: [Category]
    let revisionPriorities: [String]
    let market: Market

    enum CodingKeys: String, CodingKey {
        case overallScore = "overall_score"
        case logline, summary, categories
        case revisionPriorities = "revision_priorities"
        case market
    }
}

extension EvaluationReport.Market {
    enum CodingKeys: String, CodingKey {
        case apparentGenre = "apparent_genre"
        case targetAudience = "target_audience"
        case comparableTitles = "comparable_titles"
        case wordCountAssessment = "word_count_assessment"
        case readiness
    }
}

extension EvaluationReport {
    static let categoryNames = [
        "Opening & Hook", "Plot & Structure", "Pacing", "Characterization",
        "Dialogue", "Prose & Style", "Voice & Point of View",
        "Setting & Worldbuilding", "Theme & Emotional Impact",
    ]

    /// JSON Schema passed to `output_config.format` so the response always decodes.
    static let jsonSchema: [String: Any] = {
        func obj(_ props: [String: Any]) -> [String: Any] {
            ["type": "object", "properties": props,
             "required": Array(props.keys), "additionalProperties": false]
        }
        let str: [String: Any] = ["type": "string"]
        let int: [String: Any] = ["type": "integer"]
        let strArr: [String: Any] = ["type": "array", "items": str]
        let example = obj(["quote": str, "comment": str])
        let category = obj([
            "name": ["type": "string", "enum": categoryNames],
            "score": int,
            "assessment": str,
            "strengths": strArr,
            "weaknesses": strArr,
            "examples": ["type": "array", "items": example],
        ])
        return obj([
            "overall_score": int,
            "logline": str,
            "summary": str,
            "categories": ["type": "array", "items": category],
            "revision_priorities": strArr,
            "market": obj([
                "apparent_genre": str,
                "target_audience": str,
                "comparable_titles": strArr,
                "word_count_assessment": str,
                "readiness": str,
            ]),
        ])
    }()
}
