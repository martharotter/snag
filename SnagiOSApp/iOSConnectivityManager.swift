import Foundation
import WatchConnectivity
import SwiftData

/// Manages WatchConnectivity on the iOS side.
///
/// Responsibilities:
///   - Receive `syncAdd` from watch and insert the snag into the main context (with `isFromWatch = true`)
///   - Receive `syncDelete` from watch and remove the matching snag
///   - Send `syncDelete` to the watch when the user deletes a watch-originated snag from iOS
final class iOSConnectivityManager: NSObject, WCSessionDelegate {
    static let shared = iOSConnectivityManager()
    private var modelContainer: ModelContainer?

    func configure(with container: ModelContainer) {
        modelContainer = container
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: - Outgoing

    /// Call when deleting a watch-originated snag from iOS so the watch removes it too.
    func sendDelete(_ id: UUID) {
        let payload: [String: Any] = ["action": "syncDelete", "id": id.uuidString]
        if WCSession.default.activationState == .activated {
            WCSession.default.transferUserInfo(payload)
        }
        // iOS-side deletions triggered by user action happen after the session is long
        // activated, so no buffering needed here (unlike watch-side sends at launch).
    }

    // MARK: - Incoming

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        switch userInfo["action"] as? String {
        case "syncAdd":    handleAdd(userInfo)
        case "syncDelete": handleDelete(userInfo)
        default:           break
        }
    }

    private func handleAdd(_ userInfo: [String: Any]) {
        guard let idString = userInfo["id"] as? String,
              let id = UUID(uuidString: idString),
              let text = userInfo["text"] as? String,
              let createdAtInterval = userInfo["createdAt"] as? Double,
              let container = modelContainer else { return }
        Task { @MainActor in
            let context = container.mainContext
            // Deduplicate in case transferUserInfo delivers the same payload twice.
            let existing = FetchDescriptor<SnagItem>(predicate: #Predicate { $0.id == id })
            guard (try? context.fetch(existing))?.isEmpty == true else { return }
            let item = SnagItem(text: text)
            item.id = id
            item.createdAt = Date(timeIntervalSince1970: createdAtInterval)
            item.reminderAt = (userInfo["reminderAt"] as? Double).map { Date(timeIntervalSince1970: $0) }
            item.isFromWatch = true
            context.insert(item)
            try? context.save()
        }
    }

    private func handleDelete(_ userInfo: [String: Any]) {
        guard let idString = userInfo["id"] as? String,
              let id = UUID(uuidString: idString),
              let container = modelContainer else { return }
        Task { @MainActor in
            let context = container.mainContext
            let descriptor = FetchDescriptor<SnagItem>(predicate: #Predicate { $0.id == id })
            guard let item = try? context.fetch(descriptor).first else { return }
            context.delete(item)
            try? context.save()
        }
    }

    // MARK: - iOS-required delegate methods

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
}
