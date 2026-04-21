import Foundation
import SwiftData

struct EmailService {
    static let apiKey = Secrets.resendApiKey
    static let recipient = Secrets.recipientEmail
    static let sender = "onboarding@resend.dev"

    static func sendDailySummary(snags: [SnagItem]) async throws {
        guard !snags.isEmpty else { return }

        let url = URL(string: "https://api.resend.com/emails")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "from": sender,
            "to": [recipient],
            "subject": "Your Snag summary for \(formattedDate())",
            "html": buildHTML(snags: snags)
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (_, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw URLError(.badServerResponse)
        }
    }

    private static func buildHTML(snags: [SnagItem]) -> String {
        let rows = snags.map { snag in
            """
            <tr>
              <td style="padding:8px 0; border-bottom:1px solid #eee;">\(snag.text)</td>
              <td style="padding:8px 0; border-bottom:1px solid #eee; color:#888; font-size:12px; white-space:nowrap;">
                \(snag.createdAt.formatted(date: .omitted, time: .shortened))
              </td>
            </tr>
            """
        }.joined(separator: "\n")

        return """
        <div style="font-family:sans-serif;max-width:500px;margin:0 auto;">
          <h2 style="color:#333;">Your Snag Summary</h2>
          <p style="color:#666;">\(snags.count) note\(snags.count == 1 ? "" : "s") recorded on \(formattedDate())</p>
          <table style="width:100%;border-collapse:collapse;">
            \(rows)
          </table>
        </div>
        """
    }

    private static func formattedDate() -> String {
        Date().formatted(date: .long, time: .omitted)
    }
}
