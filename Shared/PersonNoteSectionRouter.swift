import Foundation

/// Routes a text snippet to the most appropriate section of a person's canonical note.
/// Uses simple keyword rules. Falls back to .freeNotes when confidence is low.
struct PersonNoteSectionRouter {
    static func route(_ text: String) -> PersonNoteSection {
        let lower = text.lowercased()

        if matches(lower, ["birthday", "anniversary", "born", "age", "loves", "likes",
                           "hates", "favourite", "favorite", "daughter", "son", "wife",
                           "husband", "partner", "dog", "cat", "lives in", "works at",
                           "grew up", "is from", "used to"]) {
            return .facts
        }
        if matches(lower, ["recommend", "suggested", "told me about", "hotel", "restaurant",
                           "café", "cafe", "bar", "book", "podcast", "film", "movie", "show",
                           "series", "article", "place", "tried", "worth checking"]) {
            return .recommendations
        }
        if matches(lower, ["ask", "tell", "call", "text", "email", "follow up", "check in",
                           "reach out", "remind", "owe", "needs to", "discuss", "catch up",
                           "get back to", "chase"]) {
            return .followUp
        }
        if matches(lower, ["gift", "present", "buy for", "get for", "idea for"]) {
            return .giftIdeas
        }
        return .freeNotes
    }

    private static func matches(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
