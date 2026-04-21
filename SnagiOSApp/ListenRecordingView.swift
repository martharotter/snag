import SwiftUI

/// Full-screen recording flow for Listen items.
/// Calls onStop(audioFileName, duration) when the user stops or auto-stop fires.
struct ListenRecordingView: View {
    let onStop: (String, TimeInterval) -> Void

    @State private var recorder = ListenRecorder()
    @State private var didHandleStop = false
    @Environment(\.dismiss) private var dismiss

    private let accent = Color.indigo

    var body: some View {
        NavigationStack {
            Group {
                switch recorder.state {
                case .idle, .requestingPermission:
                    startingView
                case .recording, .paused:
                    recordingView
                case .stopped:
                    // Handled via onChange — show nothing during the brief transition
                    Color.clear
                }
            }
            .navigationTitle("Listen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        didHandleStop = true
                        // Clean up any partial audio file
                        if let fileName = recorder.audioFileName {
                            let url = ListenItem.audioDirectory.appendingPathComponent(fileName)
                            try? FileManager.default.removeItem(at: url)
                        }
                        recorder.stop()
                        dismiss()
                    }
                    .disabled(recorder.state == .idle || recorder.state == .requestingPermission)
                }
            }
        }
        .onAppear {
            Task { await recorder.requestPermissionAndStart() }
        }
        .onChange(of: recorder.state) { _, newState in
            if newState == .stopped && !didHandleStop {
                // Auto-stop: save whatever was recorded
                handleStop()
            }
        }
    }

    // MARK: - Sub-views

    private var startingView: some View {
        VStack(spacing: 16) {
            Spacer()
            if recorder.permissionDenied {
                permissionDeniedView
            } else if let err = recorder.recordingError {
                errorView(message: err)
            } else {
                ProgressView()
                    .scaleEffect(1.5)
                Text("Setting up…")
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 12) {
            Image(systemName: "mic.slash")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Microphone access is required to record.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    private var recordingView: some View {
        VStack(spacing: 0) {
            Spacer()

            // State indicator
            ZStack {
                Circle()
                    .fill(accent.opacity(0.12))
                    .frame(width: 100, height: 100)
                Image(systemName: recorder.state == .paused ? "pause.fill" : "waveform")
                    .font(.system(size: 40))
                    .foregroundStyle(accent)
                    .symbolEffect(.pulse, isActive: recorder.state == .recording)
            }
            .padding(.bottom, 32)

            // Elapsed time — large and prominent
            Text(formatDuration(recorder.elapsedTime))
                .font(.system(size: 64, weight: .thin, design: .monospaced))
                .foregroundStyle(.primary)
                .contentTransition(.numericText())

            // State label
            Text(stateLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 6)

            Spacer()

            // Remaining time
            HStack {
                Image(systemName: "timer")
                    .font(.caption)
                Text("\(formatDuration(recorder.remainingTime)) remaining")
                    .font(.caption)
            }
            .foregroundStyle(recorder.remainingTime < 60 ? .orange : .secondary)
            .padding(.bottom, 24)

            // Controls
            HStack(spacing: 32) {
                // Pause / Resume
                Button {
                    if recorder.state == .recording {
                        recorder.pause()
                    } else {
                        recorder.resume()
                    }
                } label: {
                    Image(systemName: recorder.state == .paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 24))
                        .frame(width: 56, height: 56)
                        .background(Color(.systemGray5), in: Circle())
                }
                .foregroundStyle(.primary)

                // Stop
                Button {
                    didHandleStop = true
                    handleStop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 24))
                        .frame(width: 72, height: 72)
                        .background(accent, in: Circle())
                        .foregroundStyle(.white)
                }
            }
            .padding(.bottom, 48)
        }
        .animation(.easeInOut(duration: 0.2), value: recorder.state)
    }

    // MARK: - Helpers

    private var stateLabel: String {
        switch recorder.state {
        case .recording: return "Recording"
        case .paused:    return "Paused"
        default:         return ""
        }
    }

    private func handleStop() {
        guard let fileName = recorder.audioFileName else {
            dismiss()
            return
        }
        let duration = recorder.stop()
        onStop(fileName, duration)
        dismiss()
    }
}
