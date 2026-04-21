import SwiftUI
import SwiftData
import UserNotifications
import WatchKit

struct ContentView: View {
    @Query(sort: \SnagItem.createdAt, order: .reverse) private var snags: [SnagItem]
    @Environment(\.modelContext) private var modelContext
    @State private var pendingText = ""
    @State private var showReview = false
    @State private var emailStatus: EmailStatus = .idle

    enum EmailStatus {
        case idle, sending, success, failure
        var label: String {
            switch self {
            case .idle: return "Send summary"
            case .sending: return "Sending…"
            case .success: return "Sent!"
            case .failure: return "Failed"
            }
        }
        var color: Color {
            switch self {
            case .idle, .sending: return .blue
            case .success: return .green
            case .failure: return .red
            }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(snags) { snag in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(snag.text)
                            .font(.body)
                            .lineLimit(2)
                        HStack {
                            Text(snag.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if snag.reminderAt != nil {
                                Image(systemName: "bell.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let snag = snags[index]
                        UNUserNotificationCenter.current().removePendingNotificationRequests(
                            withIdentifiers: [snag.id.uuidString]
                        )
                        WatchConnectivityManager.shared.sendDelete(snag.id)
                        modelContext.delete(snag)
                    }
                }
            }
            .overlay {
                if snags.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "mic.circle")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                        Text("Tap to snag a thought")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        startDictation()
                    } label: {
                        Image(systemName: "mic.fill")
                    }
                    .tint(.red)

                    Spacer()

                    Button {
                        Task { await sendEmail() }
                    } label: {
                        Image(systemName: emailStatus == .success ? "checkmark" : emailStatus == .failure ? "xmark" : "envelope.fill")
                            .tint(emailStatus.color)
                    }
                    .disabled(emailStatus == .sending || snags.isEmpty)
                }
            }
        }
        // Review sheet is shown only after dictation completes successfully.
        .fullScreenCover(isPresented: $showReview) {
            RecordingReviewView(text: pendingText) { text, reminderAt in
                let item = SnagItem(text: text, reminderAt: reminderAt)
                modelContext.insert(item)
                WatchConnectivityManager.shared.sendAdd(item)
                if let reminderAt {
                    scheduleNotification(id: item.id.uuidString, text: text, at: reminderAt)
                }
            }
        }
    }

    /// Presents the watchOS dictation/input sheet directly from the root interface
    /// controller, which is not currently presenting anything.
    /// The fullScreenCover is only opened *after* dictation completes to avoid the
    /// "already presenting" error that occurs when presenting Quickboard on top of
    /// an existing cover.
    private func startDictation() {
        WKApplication.shared().rootInterfaceController?.presentTextInputController(
            withSuggestions: nil,
            allowedInputMode: .plain
        ) { results in
            DispatchQueue.main.async {
                // results is nil if the user cancelled; it may contain multiple strings.
                let spoken = (results ?? [])
                    .compactMap { $0 as? String }
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespaces)
                guard !spoken.isEmpty else { return }
                pendingText = spoken
                showReview = true
            }
        }
    }

    private func sendEmail() async {
        emailStatus = .sending
        do {
            try await EmailService.sendDailySummary(snags: snags)
            emailStatus = .success
        } catch {
            emailStatus = .failure
        }
        try? await Task.sleep(for: .seconds(3))
        emailStatus = .idle
    }

    private func scheduleNotification(id: String, text: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Snag"
        content.body = text
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
