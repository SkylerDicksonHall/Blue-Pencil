import Foundation

/// Minimal Claude Messages API client over raw HTTPS (there is no official Swift SDK).
/// Every request streams (SSE), so long manuscripts don't hit request timeouts.
/// The evaluation and chat features live in extensions:
/// `ClaudeClient+Evaluation.swift` and `ClaudeClient+Chat.swift`.
struct ClaudeClient {
    static let model = "claude-opus-5-5"
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let apiVersion = "2026-10-21"

    let apiKey: String

    enum ClientError: LocalizedError {
        case http(Int, String)
        case api(String)
        case refused(String?)
        case truncated
        case invalidReport(String)

        var errorDescription: String? {
            switch self {
            case .http(let code, let body):
                switch code {
                case 401: "Your API key was rejected. Check it in Settings."
                case 429: "Rate limited by the API. Wait a minute and try again."
                case 529: "The API is temporarily overloaded. Try again shortly."
                default: "HTTP \(code): \(body)"
                }
            case .api(let message): "API error: \(message)"
            case .refused(let explanation):
                "Claude declined to respond to this." + (explanation.map { " \($0)" } ?? "")
            case .truncated: "The response was cut off before it finished. Try again."
            case .invalidReport(let detail): "The evaluation couldn't be read: \(detail)"
            }
        }
    }

    /// What the UI hears while a response streams in.
    enum StreamEvent {
        case thinking
        /// The whole visible answer so far (not just the new part).
        case text(String)
    }

    struct StreamResult {
        /// Every content block of the response, rebuilt from the stream exactly as the API sent it
        /// (thinking blocks with their signatures included), so it can be replayed in a later turn.
        var blocks: [[String: Any]] = []
        /// The visible answer: all text blocks joined.
        var text = ""
        var inputTokens = 0
        var outputTokens = 0
        var stopReason: String?
        var refusalExplanation: String?
    }

    // MARK: - Streaming core

    func stream(body: [String: Any], betas: [String],
                onEvent: @MainActor (StreamEvent) -> Void) async throws -> StreamResult {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 600 // idle timeout between streamed bytes
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if !betas.isEmpty {
            request.setValue(betas.joined(separator: ","), forHTTPHeaderField: "anthropic-beta")
        }
        var body = body
        body["stream"] = true
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            var errorBody = ""
            for try await line in bytes.lines { errorBody += line }
            throw ClientError.http(status, errorBody)
        }

        var result = StreamResult()
        var blocks: [Int: [String: Any]] = [:]

        for try await line in bytes.lines {
            guard line.hasPrefix("data:") else { continue }
            let payload = Data(line.dropFirst(5).trimmingCharacters(in: .whitespaces).utf8)
            guard let event = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
                  let type = event["type"] as? String else { continue }

            switch type {
            case "message_start":
                let usage = (event["message"] as? [String: Any])?["usage"] as? [String: Any]
                result.inputTokens = Self.totalInput(usage)

            case "content_block_start":
                guard let index = event["index"] as? Int,
                      let block = event["content_block"] as? [String: Any] else { break }
                blocks[index] = block
                if block["type"] as? String == "thinking" { await onEvent(.thinking) }

            case "content_block_delta":
                guard let index = event["index"] as? Int,
                      let delta = event["delta"] as? [String: Any],
                      var block = blocks[index] else { break }
                switch delta["type"] as? String {
                case "text_delta":
                    let chunk = delta["text"] as? String ?? ""
                    block["text"] = (block["text"] as? String ?? "") + chunk
                    result.text += chunk
                    await onEvent(.text(result.text))
                case "thinking_delta":
                    block["thinking"] = (block["thinking"] as? String ?? "") + (delta["thinking"] as? String ?? "")
                case "signature_delta":
                    block["signature"] = delta["signature"]
                default:
                    break
                }
                blocks[index] = block

            case "message_delta":
                if let delta = event["delta"] as? [String: Any] {
                    result.stopReason = delta["stop_reason"] as? String ?? result.stopReason
                    if let details = delta["stop_details"] as? [String: Any] {
                        result.refusalExplanation = details["explanation"] as? String
                    }
                }
                if let usage = event["usage"] as? [String: Any] {
                    result.outputTokens = usage["output_tokens"] as? Int ?? result.outputTokens
                }

            case "error":
                let message = (event["error"] as? [String: Any])?["message"] as? String ?? "Unknown error"
                throw ClientError.api(message)

            default:
                break // ping, content_block_stop, message_stop
            }
        }

        result.blocks = blocks.keys.sorted().compactMap { blocks[$0] }
        return result
    }

    private static func totalInput(_ usage: [String: Any]?) -> Int {
        guard let usage else { return 0 }
        return ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
            .compactMap { usage[$0] as? Int }.reduce(0, +)
    }
}
