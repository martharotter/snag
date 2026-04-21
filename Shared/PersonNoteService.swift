import Foundation

/// Abstraction over Apple Notes integration.
///
/// The concrete iOS implementation lives in AppleNotesPersonNoteService.
/// All platform-specific logic is isolated here so callers remain portable
/// and Notes API limitations stay contained in one place.
protocol PersonNoteService {
    /// Whether we believe a note exists for this person (based on stored metadata only).
    /// On iOS we cannot query Notes directly, so this reflects whether noteTitle is set.
    func noteExists(for person: PersonReference) -> Bool

    /// Opens the person's canonical note in the Notes app, or opens Notes as a fallback.
    func openNote(for person: PersonReference) async

    /// Routes the text to the appropriate note section and returns a formatted preview.
    /// The caller handles clipboard/share presentation after receiving this.
    func prepareAppend(text: String, to person: PersonReference) -> PersonNoteAppendPreview
}

struct PersonNoteAppendPreview {
    let section: PersonNoteSection
    /// Single bullet line ready to paste into the note section.
    let formattedText: String
}
