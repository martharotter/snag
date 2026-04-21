import SwiftUI

struct iOSRecordingView: View {
    let onSave: (String, Date?) -> Void

    @State private var recognizer = iOSSpeechRecognizer()
    @State private var phase: Phase = .recording
    @State private var editedText = ""
    @State private var reminder: ReminderOption = .none
    @Environment(\.dismiss) private var dismiss

    enum Phase { case recording, review }

    enum ReminderOption: String, CaseIterable {
        case none = "None"
        case oneHour = "In 1 hour"
        case threeHours = "In 3 hours"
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
        NavigationStack {
            Group {
                if phase == .recording {
                    recordingView
                } else {
                    reviewView
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        recognizer.stopRecording()
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            Task { await recognizer.requestPermissionsAndStart() }
        }
    }

    private var recordingView: some View {
        VStack(spacing: 32) {
            Spacer()

            if recognizer.permissionDenied {
                Text("Microphone or speech access denied.\nPlease enable in Settings.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "mic.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, isActive: recognizer.isRecording)

                Text(recognizer.transcript.isEmpty ? "Listening…" : recognizer.transcript)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(recognizer.transcript.isEmpty ? .secondary : .primary)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity)
            }

            Spacer()

            Button {
                recognizer.stopRecording()
                editedText = recognizer.transcript
                phase = .review
            } label: {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!recognizer.isRecording)
            .padding()
        }
        .navigationTitle("Recording")
    }

    private var reviewView: some View {
        Form {
            Section("Note") {
                // Always show the field so the user can type even when no audio was captured.
                TextField("Note", text: $editedText, axis: .vertical)
                    .lineLimit(4...)
            }

            Section("Remind me") {
                Picker("Reminder", selection: $reminder) {
                    ForEach(ReminderOption.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.menu)
            }

            Section {
                Button("Save") {
                    guard !editedText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    onSave(editedText.trimmingCharacters(in: .whitespaces), reminder.date)
                    dismiss()
                }
                .disabled(editedText.trimmingCharacters(in: .whitespaces).isEmpty)

                Button("Discard", role: .destructive) {
                    dismiss()
                }
            }
        }
        .navigationTitle("Review")
        .onChange(of: recognizer.transcript) { _, newValue in
            // The speech recognizer may deliver its final result after stopRecording() returns.
            // Sync into editedText as long as the user hasn't typed anything yet.
            if editedText.trimmingCharacters(in: .whitespaces).isEmpty {
                editedText = newValue
            }
        }
    }
}
