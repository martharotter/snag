import SwiftData
import Foundation

@Model
final class ListenItem {
    var id: UUID = UUID()
    var title: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    /// Total recorded audio duration in seconds.
    var duration: TimeInterval = 0
    /// Filename within the app's ListenAudio documents subdirectory (e.g. "uuid.m4a").
    /// Nil means audio has been deleted but the item record is preserved.
    var audioFileName: String? = nil
    /// True if this item ever had audio, even if since deleted.
    var hasAudio: Bool = false
    var transcript: String = ""
    /// Raw value of TranscriptStatus. Stored as String for SwiftData compatibility.
    var transcriptStatusRaw: String = TranscriptStatus.notStarted.rawValue

    var transcriptStatus: TranscriptStatus {
        get { TranscriptStatus(rawValue: transcriptStatusRaw) ?? .notStarted }
        set { transcriptStatusRaw = newValue.rawValue }
    }

    enum TranscriptStatus: String {
        case notStarted
        case processing
        case completed
        case failed
    }

    init(title: String, audioFileName: String, duration: TimeInterval) {
        self.id = UUID()
        self.title = title
        self.createdAt = Date()
        self.updatedAt = Date()
        self.audioFileName = audioFileName
        self.duration = duration
        self.hasAudio = true
        self.transcriptStatusRaw = TranscriptStatus.notStarted.rawValue
    }

    var audioURL: URL? {
        guard let name = audioFileName else { return nil }
        return ListenItem.audioDirectory.appendingPathComponent(name)
    }

    static var audioDirectory: URL {
        let dir = URL.documentsDirectory.appendingPathComponent("ListenAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

/// Formats a duration in seconds as "M:SS".
func formatDuration(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds))
    return String(format: "%d:%02d", total / 60, total % 60)
}
