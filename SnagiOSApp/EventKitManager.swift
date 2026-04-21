import EventKit

@Observable
class EventKitManager {
    private let store = EKEventStore()
    var reminderLists: [EKCalendar] = []
    var writableCalendars: [EKCalendar] = []

    func requestAccess() async {
        do {
            try await store.requestFullAccessToReminders()
            reminderLists = store.calendars(for: .reminder)
                .filter { $0.allowsContentModifications }
        } catch {}

        do {
            try await store.requestFullAccessToEvents()
            writableCalendars = store.calendars(for: .event)
                .filter { $0.allowsContentModifications }
        } catch {}
    }

    func addReminder(text: String, to list: EKCalendar) throws {
        let reminder = EKReminder(eventStore: store)
        reminder.title = text
        reminder.calendar = list
        try store.save(reminder, commit: true)
    }

    func addEvent(title: String, start: Date, to calendar: EKCalendar) throws {
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = start.addingTimeInterval(3600)
        event.calendar = calendar
        try store.save(event, span: .thisEvent, commit: true)
    }
}
