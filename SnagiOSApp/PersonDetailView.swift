import SwiftUI
import SwiftData
import UIKit

struct PersonDetailView: View {
    let person: PersonReference
    let noteService: any PersonNoteService

    @Query private var allSnags: [SnagItem]
    @State private var appendTarget: SnagItem? = nil

    private var linkedSnags: [SnagItem] {
        allSnags.filter { $0.linkedPersonID == person.id }
    }

    private var shareNoteBody: String {
        let items = linkedSnags.map { snag in
            (section: PersonNoteSectionRouter.route(snag.text), text: snag.text)
        }
        return person.canonicalNoteBody(initialItems: items)
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Name", value: person.displayName)
                if !person.aliases.isEmpty {
                    LabeledContent("Also known as", value: person.aliases.joined(separator: ", "))
                }
            }

            Section {
                // Share the canonical template so the user can save it to Notes directly.
                ShareLink(
                    item: shareNoteBody,
                    subject: Text(person.canonicalNoteTitle)
                ) {
                    Label("Create Person Note", systemImage: "square.and.arrow.up")
                }

                Button {
                    Task { await noteService.openNote(for: person) }
                } label: {
                    Label("Open Notes App", systemImage: "note.text")
                }
            } header: {
                Text("Apple Notes")
            } footer: {
                Text("Save to the \u{201C}People\u{201D} folder in Notes (create it first if needed). Title will be \u{201C}\(person.canonicalNoteTitle)\u{201D}.")
                    .font(.caption)
            }

            if linkedSnags.isEmpty {
                Section("Linked Snags") {
                    Text("No snags linked yet.")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
            } else {
                Section("Linked Snags") {
                    ForEach(linkedSnags) { snag in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(snag.text)
                                .font(.body)
                            Text(snag.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                        .swipeActions(edge: .leading) {
                            Button {
                                appendTarget = snag
                            } label: {
                                Label("Add to Note", systemImage: "note.text.badge.plus")
                            }
                            .tint(.indigo)
                        }
                    }
                }
            }
        }
        .navigationTitle(person.displayName)
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $appendTarget) { snag in
            AppendToNoteSheet(
                person: person,
                preview: noteService.prepareAppend(text: snag.text, to: person),
                noteService: noteService
            )
            .presentationDetents([.medium])
        }
    }
}

/// Confirms and executes the "add to person note" action.
/// Copies formatted text to clipboard and opens Notes for manual paste.
struct AppendToNoteSheet: View {
    let person: PersonReference
    let preview: PersonNoteAppendPreview
    let noteService: any PersonNoteService

    @State private var didCopy = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Destination section", systemImage: "list.bullet.indent")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(preview.section.rawValue)
                        .font(.headline)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Label("Text to paste", systemImage: "doc.on.clipboard")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(preview.formattedText)
                        .font(.body)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                }

                Text("Find \u{201C}\(person.canonicalNoteTitle)\u{201D} in Notes and paste under \u{201C}\(preview.section.rawValue)\u{201D}.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    UIPasteboard.general.string = preview.formattedText
                    didCopy = true
                    Task { await noteService.openNote(for: person) }
                } label: {
                    Label(
                        didCopy ? "Copied — Notes is opening…" : "Copy & Open Notes",
                        systemImage: didCopy ? "checkmark.circle.fill" : "arrow.up.forward.app"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(didCopy)
            }
            .padding()
            .navigationTitle("Add to Person Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
