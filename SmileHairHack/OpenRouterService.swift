import Foundation

struct OpenRouterMessage: Codable {
    let role: String
    let content: String
}

struct OpenRouterRequest: Codable {
    let model: String
    let messages: [OpenRouterMessage]
}

struct OpenRouterChoice: Codable {
    struct Message: Codable {
        let role: String
        let content: String
    }
    let message: Message
}

struct OpenRouterResponse: Codable {
    let choices: [OpenRouterChoice]
}

enum OpenRouterError: Error {
    case invalidURL
    case missingAPIKey
    case invalidResponse
}

final class OpenRouterService {
    private let endpoint = URL(string: "https://openrouter.ai/api/v1/chat/completions")
    
    func send(messages: [OpenRouterMessage], apiKey: String) async throws -> String {
        guard let endpoint else { throw OpenRouterError.invalidURL }
        guard !apiKey.isEmpty else { throw OpenRouterError.missingAPIKey }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("SmileHairCaptureTool", forHTTPHeaderField: "HTTP-Referer")
        request.addValue("SmileHairCaptureTool", forHTTPHeaderField: "X-Title")
        let body = OpenRouterRequest(
            model: "deepseek/deepseek-chat",
            messages: messages
        )
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            let debugString = String(data: data, encoding: .utf8) ?? ""
            throw OpenRouterError.invalidResponse
        }
        let decoded = try JSONDecoder().decode(OpenRouterResponse.self, from: data)
        return decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
