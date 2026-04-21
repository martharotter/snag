import SwiftData
import Foundation

@Model
final class SnagItem {
    var id: UUID = UUID()
    var text: String = ""
    var createdAt: Date = Date()
    var reminderAt: Date? = nil
    /// ID of the linked PersonReference, if any. Stored as UUID to avoid a SwiftData relationship.
    var linkedPersonID: UUID? = nil
    /// True when this snag was created on Apple Watch and synced to iOS via WatchConnectivity.
    /// Always false on watchOS (the watch only holds its own snags).
    var isFromWatch: Bool = false
    /// Identifiers of health log destinations this snag has been copied to.
    /// "me" = user's own log; a UUID string = a person-specific log.
    /// Used to prevent duplicate entries to the same destination.
    var healthLogDestinations: [String] = []

    init(text: String, reminderAt: Date? = nil) {
        self.id = UUID()
        self.text = text
        self.createdAt = Date()
        self.reminderAt = reminderAt
    }
}
