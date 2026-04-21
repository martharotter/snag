import Foundation

struct ReflectService {
    static let apiKey = "REDACTED"
    static let baseURL = "https://reflect.app/api"

    private static var cachedGraphId: String? = nil

    static func appendToDailyNote(text: String) async throws {
        let graphId = try await fetchGraphId()

        let url = URL(string: "\(baseURL)/graphs/\(graphId)/daily-notes")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "text": text,
            "transform_type": "list-append"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (_, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw URLError(.badServerResponse)
        }
    }

    private static func fetchGraphId() async throws -> String {
        if let cached = cachedGraphId { return cached }

        let url = URL(string: "\(baseURL)/users/me")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let graphIds = json["graph_ids"] as? [String],
            let first = graphIds.first
        else {
            throw URLError(.cannotParseResponse)
        }
        cachedGraphId = first
        return first
    }
}
