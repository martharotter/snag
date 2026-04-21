import SwiftUI

/// Review screen shown after dictation completes. Lets the user set a reminder
/// and confirm or discard the captured text.
struct RecordingReviewView: View {
    let text: String
    let onSave: (String, Date?) -> Void

    @State private var reminder: ReminderOption = .none
    @Environment(\.dismiss) private var dismiss

    enum ReminderOption: String, CaseIterable {
        case none = "None"
        case oneHour = "1 hour"
        case threeHours = "3 hours"
        case tomorrow = "Tomorrow 9am"

        var date: Date? {
            switch self {
            case .none: return nil
            case .oneHour: return Date().addingTimeInterval(3600)
            case .threeHours: return Date().addingTimeInterval(10800)
            case .tomorrow:
                var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                c.day! += 1
                c.hour = 9
                c.minute = 0
                return Calendar.current.date(from: c)
            }
        }
    }

    var body: some View {
        List {
            Section {
                Text(text)
                    .font(.body)
            }

            Section("Remind me") {
                Picker("Reminder", selection: $reminder) {
                    ForEach(ReminderOption.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            }

            Section {
                Button("Save") {
                    onSave(text.trimmingCharacters(in: .whitespaces), reminder.date)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)

                Button("Discard", role: .destructive) {
                    dismiss()
                }
            }
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
    }
}
