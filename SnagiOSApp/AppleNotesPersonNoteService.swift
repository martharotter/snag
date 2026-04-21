import UIKit
import Foundation

// iOS implementation of PersonNoteService.
//
// Platform limitation: iOS has no public API to read, write, or search Apple Notes.
// All operations work around this boundary:
//
//   noteExists   → checks stored noteTitle metadata only; cannot query Notes
//   openNote     → opens the Notes app via URL scheme; cannot deep-link to a specific note
//   prepareAppend → routes text to a section and formats it for manual paste by the user
//
// Creating a note is handled in the UI layer via SwiftUI's ShareLink, which presents
// the system share sheet so the user can save the canonical template to Notes directly.
//
// If Apple exposes a Notes API in a future iOS version, replace only this file.
struct AppleNotesPersonNoteService: PersonNoteService {
    func noteExists(for person: PersonReference) -> Bool {
        !person.noteTitle.isEmpty
    }

    func openNote(for person: PersonReference) async {
        // "apple-notes://" opens Notes. There is no documented scheme to open a specific
        // note by title without a stored NSUserActivity reference from Notes itself.
        //
        // canOpenURL is intentionally skipped: it requires LSApplicationQueriesSchemes
        // and returns false without it. open(_:options:completionHandler:) works regardless.
        guard let url = URL(string: "apple-notes://") else { return }
        await MainActor.run {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    func prepareAppend(text: String, to person: PersonReference) -> PersonNoteAppendPreview {
        let section = PersonNoteSectionRouter.route(text)
        return PersonNoteAppendPreview(
            section: section,
            formattedText: "- \(text)"
        )
    }
}
