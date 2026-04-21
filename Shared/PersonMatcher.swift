import Foundation

struct PersonMatcher {
    /// Normalizes a name: trim, collapse internal spaces, lowercase.
    static func normalize(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespaces)
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .lowercased()
    }

    /// Returns a single unambiguous match by displayName or alias.
    /// Returns nil if zero or multiple candidates match (avoids guessing).
    static func match(for name: String, in people: [PersonReference]) -> PersonReference? {
        let query = normalize(name)
        let candidates = people.filter { person in
            normalize(person.displayName) == query ||
            person.aliases.contains { normalize($0) == query }
        }
        return candidates.count == 1 ? candidates.first : nil
    }

    /// Scans free text for the first known person name or alias. Used for optional auto-linking on capture.
    /// Only returns a result if exactly one person's name appears in the text.
    static func detect(in text: String, from people: [PersonReference]) -> PersonReference? {
        var found: PersonReference? = nil
        for person in people {
            let names = [person.displayName] + person.aliases
            for name in names where !name.isEmpty {
                if text.range(of: name, options: [.caseInsensitive]) != nil {
                    if found != nil && found?.id != person.id {
                        return nil // ambiguous — two different people mentioned
                    }
                    found = person
                }
            }
        }
        return found
    }
}
