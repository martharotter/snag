import Foundation
import WatchConnectivity
import SwiftData

/// Manages WatchConnectivity on the watchOS side.
///
/// Responsibilities:
///   - Send newly created snags to the iOS app (`syncAdd`)
///   - Send locally deleted snags to the iOS app (`syncDelete`)
///   - Receive `syncDelete` from iOS and remove the matching snag from the local store
final class WatchConnectivityManager: NSObject, WCSessionDelegate {
    static let shared = WatchConnectivityManager()
    private var modelContainer: ModelContainer?
    /// Payloads queued before the session finishes activating.
    private var pendingPayloads: [[String: Any]] = []

    func configure(with container: ModelContainer) {
        modelContainer = container
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: - Outgoing

    func sendAdd(_ item: SnagItem) {
        var payload: [String: Any] = [
            "action": "syncAdd",
            "id": item.id.uuidString,
            "text": item.text,
            "createdAt": item.createdAt.timeIntervalSince1970
        ]
        if let r = item.reminderAt {
            payload["reminderAt"] = r.timeIntervalSince1970
        }
        enqueue(payload)
    }

    func sendDelete(_ id: UUID) {
        enqueue(["action": "syncDelete", "id": id.uuidString])
    }

    private func enqueue(_ payload: [String: Any]) {
        if WCSession.default.activationState == .activated {
            WCSession.default.transferUserInfo(payload)
        } else {
            pendingPayloads.append(payload)
        }
    }

    // MARK: - Incoming

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard userInfo["action"] as? String == "syncDelete",
              let idString = userInfo["id"] as? String,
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

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        for payload in pendingPayloads {
            WCSession.default.transferUserInfo(payload)
        }
        pendingPayloads.removeAll()
    }
}
