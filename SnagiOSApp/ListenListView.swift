import SwiftUI
import SwiftData

struct ListenListView: View {
    @Query(sort: \ListenItem.createdAt, order: .reverse) private var items: [ListenItem]
    @Environment(\.modelContext) private var modelContext

    @State private var showRecording = false
    @State private var selectedItem: ListenItem? = nil

    private let accent = Color.indigo

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { item in
                    Button { selectedItem = item } label: {
                        ListenRowView(item: item)
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let item = items[index]
                        deleteItem(item)
                    }
                }
            }
            .navigationTitle("Listen")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showRecording = true
                    } label: {
                        Image(systemName: "ear")
                    }
                    .tint(accent)
                }
            }
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView(
                        "No Recordings Yet",
                        systemImage: "waveform",
                        description: Text("Tap the ear icon to start a new recording.")
                    )
                }
            }
        }
        .sheet(isPresented: $showRecording) {
            ListenRecordingView { fileName, duration in
                createItem(audioFileName: fileName, duration: duration)
            }
        }
        .sheet(item: $selectedItem) { item in
            NavigationStack {
                ListenDetailView(item: item)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { selectedItem = nil }
                        }
                    }
            }
        }
    }

    // MARK: - Actions

    private func createItem(audioFileName: String, duration: TimeInterval) {
        let title = Date().formatted(date: .abbreviated, time: .shortened)
        let item = ListenItem(title: title, audioFileName: audioFileName, duration: duration)
        item.transcriptStatus = .processing
        modelContext.insert(item)
        try? modelContext.save()

        // Fire transcription in the background — Task persists after sheet dismissal
        Task {
            await ListenTranscriber.transcribe(item: item, in: modelContext)
        }
    }

    private func deleteItem(_ item: ListenItem) {
        // Delete audio file from disk if present
        if let url = item.audioURL {
            try? FileManager.default.removeItem(at: url)
        }
        modelContext.delete(item)
    }
}

// MARK: - Row view

private struct ListenRowView: View {
    let item: ListenItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title)
                .font(.body)
                .lineLimit(1)

            HStack(spacing: 8) {
                Text(item.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("·")
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                Text(formatDuration(item.duration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                transcriptStatusBadge
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var transcriptStatusBadge: some View {
        switch item.transcriptStatus {
        case .notStarted:
            EmptyView()
        case .processing:
            HStack(spacing: 4) {
                ProgressView()
                    .scaleEffect(0.7)
                Text("Transcribing")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .completed:
            Image(systemName: "text.bubble.fill")
                .font(.caption)
                .foregroundStyle(.indigo.opacity(0.7))
        case .failed:
            Image(systemName: "waveform.badge.exclamationmark")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }
}
