import SwiftUI
import SwiftData

struct ListenDetailView: View {
    @Bindable var item: ListenItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var player = ListenAudioPlayer()
    @State private var showDeleteAudioConfirm = false
    @State private var audioLoadAttempted = false

    private let accent = Color.indigo

    var body: some View {
        Form {
            titleSection
            audioSection
            transcriptSection
        }
        .navigationTitle("Listen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadAudioIfNeeded() }
        .confirmationDialog(
            "Delete Audio Recording",
            isPresented: $showDeleteAudioConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Audio", role: .destructive) { deleteAudio() }
        } message: {
            Text("The transcript and item record will be kept. This cannot be undone.")
        }
    }

    // MARK: - Sections

    private var titleSection: some View {
        Section("Title") {
            TextField("Title", text: $item.title)
                .onChange(of: item.title) { item.updatedAt = Date() }
        }
    }

    @ViewBuilder
    private var audioSection: some View {
        if item.hasAudio {
            Section("Audio") {
                if item.audioFileName == nil {
                    // Audio was deleted
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Audio deleted")
                                .foregroundStyle(.secondary)
                            Text(formatDuration(item.duration))
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    } icon: {
                        Image(systemName: "waveform.slash")
                            .foregroundStyle(.secondary)
                    }
                } else if let loadError = player.loadError {
                    Label(loadError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                } else {
                    AudioPlayerView(player: player, duration: item.duration, accent: accent)
                }

                if item.audioFileName != nil {
                    Button("Delete Audio", role: .destructive) {
                        showDeleteAudioConfirm = true
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var transcriptSection: some View {
        Section("Transcript") {
            switch item.transcriptStatus {
            case .notStarted:
                Text("Transcript not started.")
                    .foregroundStyle(.secondary)

            case .processing:
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Transcribing…")
                        .foregroundStyle(.secondary)
                }

            case .completed:
                if item.transcript.isEmpty {
                    Text("Transcript is empty.")
                        .foregroundStyle(.secondary)
                } else {
                    TextEditor(text: $item.transcript)
                        .frame(minHeight: 120)
                        .onChange(of: item.transcript) { item.updatedAt = Date() }
                }

            case .failed:
                VStack(alignment: .leading, spacing: 8) {
                    Label("Transcript unavailable", systemImage: "waveform.badge.exclamationmark")
                        .foregroundStyle(.secondary)
                    if item.audioFileName != nil {
                        Button("Retry Transcription") {
                            retryTranscription()
                        }
                        .font(.subheadline)
                    }
                }
            }
        }

        Section {
            HStack {
                Text("Recorded")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            HStack {
                Text("Duration")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formatDuration(item.duration))
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
    }

    // MARK: - Actions

    private func loadAudioIfNeeded() {
        guard !audioLoadAttempted, let url = item.audioURL else { return }
        audioLoadAttempted = true
        // Verify file exists before attempting load
        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }
        player.load(url: url)
    }

    private func deleteAudio() {
        if let url = item.audioURL {
            try? FileManager.default.removeItem(at: url)
        }
        player.pause()
        item.audioFileName = nil
        item.updatedAt = Date()
        try? modelContext.save()
    }

    private func retryTranscription() {
        guard let url = item.audioURL,
              FileManager.default.fileExists(atPath: url.path) else { return }
        Task {
            await ListenTranscriber.transcribe(item: item, in: modelContext)
        }
    }
}

// MARK: - Audio player subview

private struct AudioPlayerView: View {
    @Bindable var player: ListenAudioPlayer
    let duration: TimeInterval
    let accent: Color

    var body: some View {
        VStack(spacing: 12) {
            // Scrubber
            Slider(
                value: Binding(
                    get: { player.currentTime },
                    set: { player.seek(to: $0) }
                ),
                in: 0...max(duration, 1)
            )
            .tint(accent)

            // Time labels
            HStack {
                Text(formatDuration(player.currentTime))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formatDuration(duration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            // Play / Pause
            HStack {
                Spacer()
                Button {
                    if player.isPlaying {
                        player.pause()
                    } else {
                        player.play()
                    }
                } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .padding(.vertical, 4)
    }
}
