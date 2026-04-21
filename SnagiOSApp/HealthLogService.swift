import Foundation

/// Where a health log entry should be stored.
/// Kept separate from the existing Person notes system — health logs are their own note type.
enum HealthLogDestination {
    case me
    case person(PersonReference)

    /// Stable string used to track whether a snag has already been logged here.
    var identifier: String {
        switch self {
        case .me: return "me"
        case .person(let p): return p.id.uuidString
        }
    }

    /// Title of the Apple Note that stores this log.
    var noteTitle: String {
        switch self {
        case .me: return "Health Log: Me"
        case .person(let p): return "Health Log: \(p.displayName)"
        }
    }

    /// Display label shown in picker and buttons.
    var displayName: String {
        switch self {
        case .me: return "My health log"
        case .person(let p): return "\(p.displayName)'s health log"
        }
    }

    /// Person name used for prefix stripping, nil for "me".
    var personName: String? {
        switch self {
        case .me: return nil
        case .person(let p): return p.displayName
        }
    }
}

extension HealthLogDestination: Equatable {
    static func == (lhs: HealthLogDestination, rhs: HealthLogDestination) -> Bool {
        lhs.identifier == rhs.identifier
    }
}

/// Formats health log notes and entries. Stateless — all methods are static.
enum HealthLogService {

    // MARK: - Note template

    /// Header-only template for creating the note the first time.
    static func noteTemplate(for destination: HealthLogDestination) -> String {
        "\(destination.noteTitle)\n#health\n---------------"
    }

    // MARK: - Entry formatting

    /// A single formatted log entry block.
    /// The trailing blank line keeps consecutive entries visually separated.
    static func entryBlock(text: String) -> String {
        let ts = Date().formatted(date: .abbreviated, time: .shortened)
        return "## Date/time: \(ts)\n## Symptom/medication/experience: \(text)\n"
    }

    // MARK: - Full texts for UI actions

    /// Text to share via ShareLink when creating the note for the first time.
    /// Inserts the first entry directly below the divider so the note is immediately useful.
    /// Pass `stripName` explicitly so the caller can supply a fallback (e.g. snag's linked person).
    static func shareText(snagText: String, destination: HealthLogDestination, stripName: String? = nil) -> String {
        let name = stripName ?? destination.personName
        let cleaned = cleanedText(snagText, personName: name)
        return noteTemplate(for: destination) + "\n\n" + entryBlock(text: cleaned)
    }

    // MARK: - Text cleanup

    /// Trims whitespace and strips a person's name from the front of the text if it
    /// appears as a clear word-boundary prefix.
    /// from the front of the text if it appears as a clear word-boundary prefix.
    ///
    /// "Alex temperature 38.5"  → "temperature 38.5"   (space after name)
    /// "Alex, temp 38.5"        → "temp 38.5"           (punctuation after name)
    /// "Alexandra feels fine"   → "Alexandra feels fine" (mid-word match, not stripped)
    static func cleanedText(_ text: String, personName: String?) -> String {
        var s = text.trimmingCharacters(in: .whitespaces)
        guard let name = personName, !name.isEmpty else { return s }

        let sLower = s.lowercased()
        let nameLower = name.lowercased()
        guard sLower.hasPrefix(nameLower) else { return s }

        let afterName = s.index(s.startIndex, offsetBy: name.count)
        let remainder = s[afterName...]

        // Only strip when the name ends at a word boundary (whitespace or punctuation).
        guard let first = remainder.first, first.isWhitespace || first.isPunctuation else { return s }

        s = String(remainder).trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        return s.trimmingCharacters(in: .whitespaces)
    }
}
