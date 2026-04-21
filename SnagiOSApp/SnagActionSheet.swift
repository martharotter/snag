import SwiftUI
import SwiftData
import EventKit

struct SnagActionSheet: View {
    @Bindable var snag: SnagItem
    let ekManager: EventKitManager
    let onMoved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PersonReference.displayName) private var allPeople: [PersonReference]
    @State private var destination: Destination? = nil
    @State private var selectedList: EKCalendar? = nil
    @State private var selectedCalendar: EKCalendar? = nil
    @State private var eventDate: Date = .now
    @State private var isMoving = false
    @State private var errorMessage: String? = nil
    @State private var showPersonPicker = false
    @State private var appendPreview: PersonNoteAppendPreview? = nil
    @State private var showAppendSheet = false
    @State private var showHealthLogSheet = false
    @State private var healthLogPreselect: HealthLogDestination? = nil

    private let noteService: any PersonNoteService = AppleNotesPersonNoteService()
    private var linkedPerson: PersonReference? { allPeople.first { $0.id == snag.linkedPersonID } }

    enum Destination { case reminders, calendar, reflect }

    var body: some View {
        NavigationStack {
            List {
                Section("Note") {
                    TextField("Note", text: $snag.text, axis: .vertical)
                        .lineLimit(4...)
                }

                Section("Health Log") {
                    let trimmed = snag.text.trimmingCharacters(in: .whitespaces)
                    let myId = HealthLogDestination.me.identifier
                    let myLogged = snag.healthLogDestinations.contains(myId)

                    Button {
                        healthLogPreselect = .me
                        showHealthLogSheet = true
                    } label: {
                        HStack {
                            Label("Add to My health log", systemImage: "heart.text.clipboard")
                                .foregroundStyle(myLogged ? .secondary : .primary)
                            Spacer()
                            if myLogged {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    .disabled(trimmed.isEmpty)

                    Button {
                        healthLogPreselect = nil   // show picker inside sheet
                        showHealthLogSheet = true
                    } label: {
                        Label("Add to someone's health log\u{2026}", systemImage: "person.text.rectangle")
                    }
                    .disabled(trimmed.isEmpty)
                }

                Section("Person") {
                    Button {
                        showPersonPicker = true
                    } label: {
                        HStack {
                            Label(
                                linkedPerson?.displayName ?? "Link to person",
                                systemImage: linkedPerson != nil ? "person.fill" : "person.badge.plus"
                            )
                            .foregroundStyle(linkedPerson != nil ? .primary : .secondary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                                .font(.caption)
                        }
                    }

                    if let person = linkedPerson {
                        Button {
                            appendPreview = noteService.prepareAppend(text: snag.text, to: person)
                            showAppendSheet = true
                        } label: {
                            Label("Add to Person Note", systemImage: "note.text.badge.plus")
                        }
                    }
                }

                Section("Move to") {
                    Button {
                        destination = .reminders
                    } label: {
                        Label("Reminders", systemImage: "checklist")
                            .foregroundStyle(destination == .reminders ? .blue : .primary)
                    }

                    Button {
                        destination = .calendar
                    } label: {
                        Label("Calendar", systemImage: "calendar")
                            .foregroundStyle(destination == .calendar ? .blue : .primary)
                    }

                    Button {
                        destination = .reflect
                    } label: {
                        Label("Reflect", systemImage: "note.text")
                            .foregroundStyle(destination == .reflect ? .blue : .primary)
                    }
                }

                if destination == .reminders, !ekManager.reminderLists.isEmpty {
                    Section("Choose list") {
                        ForEach(ekManager.reminderLists, id: \.calendarIdentifier) { list in
                            Button {
                                selectedList = list
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(Color(cgColor: list.cgColor))
                                        .frame(width: 12, height: 12)
                                    Text(list.title)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if selectedList?.calendarIdentifier == list.calendarIdentifier {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.blue)
                                    }
                                }
                            }
                        }
                    }
                }

                if destination == .calendar {
                    Section("Date & time") {
                        DatePicker("When", selection: $eventDate, displayedComponents: [.date, .hourAndMinute])
                    }

                    if !ekManager.writableCalendars.isEmpty {
                        Section("Choose calendar") {
                            ForEach(ekManager.writableCalendars, id: \.calendarIdentifier) { cal in
                                Button {
                                    selectedCalendar = cal
                                } label: {
                                    HStack {
                                        Circle()
                                            .fill(Color(cgColor: cal.cgColor))
                                            .frame(width: 12, height: 12)
                                        Text(cal.title)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        if selectedCalendar?.calendarIdentifier == cal.calendarIdentifier {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(.blue)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if destination == .reflect {
                    Section {
                        Text("Will append to today's daily note in Reflect.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Edit Snag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Changes are persisted via @Bindable as the user edits; Done just closes the sheet.
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await move() }
                    } label: {
                        if isMoving {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Move")
                        }
                    }
                    .disabled(!canMove || isMoving)
                }
            }
            .onAppear {
                selectedCalendar = ekManager.writableCalendars.first
                selectedList = ekManager.reminderLists.first
            }
            .sheet(isPresented: $showPersonPicker) {
                PersonPickerView(selectedPersonID: $snag.linkedPersonID, snagText: snag.text)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showAppendSheet) {
                if let person = linkedPerson, let preview = appendPreview {
                    AppendToNoteSheet(person: person, preview: preview, noteService: noteService)
                        .presentationDetents([.medium])
                }
            }
            .sheet(isPresented: $showHealthLogSheet) {
                HealthLogSheet(snag: snag, preselected: healthLogPreselect)
            }
        }
    }

    private var canMove: Bool {
        switch destination {
        case .reminders: return selectedList != nil
        case .calendar: return selectedCalendar != nil
        case .reflect: return true
        case nil: return false
        }
    }

    private func move() async {
        isMoving = true
        errorMessage = nil
        do {
            switch destination {
            case .reminders:
                guard let list = selectedList else { return }
                try ekManager.addReminder(text: snag.text, to: list)
            case .calendar:
                guard let cal = selectedCalendar else { return }
                try ekManager.addEvent(title: snag.text, start: eventDate, to: cal)
            case .reflect:
                try await ReflectService.appendToDailyNote(text: snag.text)
            case nil:
                return
            }
            onMoved()
            dismiss()
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
        }
        isMoving = false
    }
}
