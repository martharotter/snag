import SwiftUI
import SwiftData
import UserNotifications

struct iOSContentView: View {
    @Query(sort: \SnagItem.createdAt, order: .reverse) private var snags: [SnagItem]
    @Environment(\.modelContext) private var modelContext
    @State private var ekManager = EventKitManager()
    @State private var selectedSnag: SnagItem? = nil
    @State private var showRecording = false
    @State private var showPeople = false
    @AppStorage("hasSeededDefaults") private var hasSeededDefaults = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(snags) { snag in
                    Button {
                        selectedSnag = snag
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(snag.text)
                                .font(.body)
                                .foregroundStyle(.primary)
                            HStack {
                                Text(snag.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if snag.isFromWatch {
                                    Image(systemName: "applewatch")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if snag.linkedPersonID != nil {
                                    Image(systemName: "person.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if let reminder = snag.reminderAt {
                                    Spacer()
                                    Label(reminder.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let snag = snags[index]
                        if snag.isFromWatch {
                            iOSConnectivityManager.shared.sendDelete(snag.id)
                        }
                        modelContext.delete(snag)
                    }
                }
            }
            .navigationTitle("Snags")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showRecording = true
                    } label: {
                        Image(systemName: "mic.fill")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showPeople = true
                    } label: {
                        Image(systemName: "person.2")
                    }
                }
            }
            .overlay {
                if snags.isEmpty {
                    ContentUnavailableView(
                        "No Snags Yet",
                        systemImage: "mic.circle",
                        description: Text("Tap the mic to record a note.")
                    )
                }
            }
        }
        .sheet(isPresented: $showRecording) {
            iOSRecordingView { text, reminderAt in
                let item = SnagItem(text: text, reminderAt: reminderAt)
                // Auto-link if exactly one known person is unambiguously mentioned in the text.
                if let people = try? modelContext.fetch(FetchDescriptor<PersonReference>()) {
                    item.linkedPersonID = PersonMatcher.detect(in: text, from: people)?.id
                }
                modelContext.insert(item)
                if let reminderAt {
                    scheduleNotification(id: item.id.uuidString, text: text, at: reminderAt)
                }
            }
        }
        .sheet(isPresented: $showPeople) {
            NavigationStack {
                PeopleListView()
            }
        }
        .sheet(item: $selectedSnag) { snag in
            SnagActionSheet(snag: snag, ekManager: ekManager) {
                if snag.isFromWatch {
                    iOSConnectivityManager.shared.sendDelete(snag.id)
                }
                modelContext.delete(snag)
            }
        }
        .task {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
            await ekManager.requestAccess()
            if !hasSeededDefaults {
                for text in ["Add bananas to grocery list", "Listen to new podcast", "Return item at post office"] {
                    modelContext.insert(SnagItem(text: text))
                }
                hasSeededDefaults = true
            }
        }
    }

    private func scheduleNotification(id: String, text: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Snag"
        content.body = text
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
