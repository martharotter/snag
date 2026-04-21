import SwiftData
import Foundation

/// Sections in the canonical person note, used for routing appended snippets.
enum PersonNoteSection: String, CaseIterable {
    case facts           = "Facts"
    case recommendations = "Recommendations"
    case followUp        = "Follow up"
    case giftIdeas       = "Gift Ideas"
    case freeNotes       = "Free Notes"
}

/// Lightweight local reference to a person. Not a contact record — rich context lives in Apple Notes.
@Model
final class PersonReference {
    var id: UUID = UUID()
    var displayName: String = ""
    var aliases: [String] = []
    /// Opaque Notes reference. Not yet populatable via public API; reserved for when Apple exposes one.
    var noteIdentifier: String? = nil
    /// Expected title of the canonical note: "Person: {displayName}".
    var noteTitle: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(displayName: String, aliases: [String] = []) {
        self.id = UUID()
        self.displayName = displayName
        self.aliases = aliases
        self.noteTitle = "Person: \(displayName)"
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    var canonicalNoteTitle: String {
        "Person: \(displayName)"
    }

    /// Full note template used when creating the person's canonical Apple Note for the first time.
    /// The first line becomes the Notes title — keep it as the canonical title exactly.
    /// Pass pre-routed snag items to pre-populate sections; omit for a blank template.
    func canonicalNoteBody(initialItems: [(section: PersonNoteSection, text: String)] = []) -> String {
        let aliasLine = aliases.isEmpty ? "" : aliases.joined(separator: ", ")

        func lines(for section: PersonNoteSection) -> String {
            let matching = initialItems.filter { $0.section == section }
            guard !matching.isEmpty else { return "-\u{0020}" }
            return matching.map { "- \($0.text)" }.joined(separator: "\n")
        }

        return """
        Person: \(displayName)

        Name: \(displayName)
        Aliases: \(aliasLine)

        ## Facts
        \(lines(for: .facts))

        ## Recommendations
        \(lines(for: .recommendations))

        ## Follow up
        \(lines(for: .followUp))

        ## Gift Ideas
        \(lines(for: .giftIdeas))

        ## Free Notes
        \(lines(for: .freeNotes))

        snag-person-id: \(id.uuidString)
        Created by: Snag
        #people
        """
    }
}
