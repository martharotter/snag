import SwiftUI
import SwiftData
import UIKit

// AppStorage key shared across the file. Stores comma-separated UUID strings of
// PersonReferences for which a health log has been set up.
private let kHealthLogPersonIDs = "healthLogPersonIDs"

// MARK: - Helpers

private func registeredIDs(from raw: String) -> Set<String> {
    Set(raw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
}

private func registerPerson(_ id: UUID, in raw: inout String) {
    var ids = registeredIDs(from: raw)
    guard !ids.contains(id.uuidString) else { return }
    ids.insert(id.uuidString)
    raw = ids.joined(separator: ",")
}

// MARK: - Sheet root

/// Full health log workflow in a single sheet.
///
/// When `preselected` is non-nil the destination picker is skipped and the entry
/// view is pushed immediately.  When nil the user picks "Me" or a registered person first.
struct HealthLogSheet: View {
    @Bindable var snag: SnagItem
    let preselected: HealthLogDestination?

    @State private var selectedDest: HealthLogDestination?
    @State private var showEntry: Bool
    @Environment(\.dismiss) private var dismiss

    init(snag: SnagItem, preselected: HealthLogDestination? = nil) {
        self.snag = snag
        self.preselected = preselected
        self._selectedDest = State(initialValue: preselected)
        self._showEntry = State(initialValue: preselected != nil)
    }

    var body: some View {
        NavigationStack {
            HealthLogDestinationPicker(snag: snag) { dest in
                selectedDest = dest
                showEntry = true
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showEntry) {
                if let dest = selectedDest {
                    HealthLogEntryView(snag: snag, destination: dest)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { dismiss() }
                            }
                        }
                }
            }
        }
    }
}

// MARK: - Destination picker

private struct HealthLogDestinationPicker: View {
    let snag: SnagItem
    let onSelect: (HealthLogDestination) -> Void

    @Query(sort: \PersonReference.displayName) private var allPeople: [PersonReference]
    @AppStorage(kHealthLogPersonIDs) private var registeredRaw = ""
    @State private var showingOtherPeople = false

    /// People who already have a health log set up.
    private var registeredPeople: [PersonReference] {
        let ids = registeredIDs(from: registeredRaw)
        return allPeople.filter { ids.contains($0.id.uuidString) }
    }

    /// People who do not yet have a health log — shown under "Set up for someone new".
    private var unregisteredPeople: [PersonReference] {
        let ids = registeredIDs(from: registeredRaw)
        return allPeople.filter { !ids.contains($0.id.uuidString) }
    }

    var body: some View {
        List {
            // "Me" is always available.
            Section {
                row(for: .me)
            }

            // Registered health log contacts.
            if !registeredPeople.isEmpty {
                Section("Health log contacts") {
                    ForEach(registeredPeople) { person in
                        row(for: .person(person))
                    }
                }
            }

            // Offer to set up a health log for someone not yet registered.
            if !unregisteredPeople.isEmpty {
                Section {
                    Button {
                        showingOtherPeople.toggle()
                    } label: {
                        Label(
                            "Set up for someone new\u{2026}",
                            systemImage: "person.badge.plus"
                        )
                    }

                    if showingOtherPeople {
                        ForEach(unregisteredPeople) { person in
                            Button {
                                // Register the person, then proceed to the entry view.
                                registerPerson(person.id, in: &registeredRaw)
                                onSelect(.person(person))
                            } label: {
                                Text(person.displayName)
                                    .foregroundStyle(.primary)
                                    .padding(.leading, 8)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Choose Health Log")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.default, value: showingOtherPeople)
    }

    @ViewBuilder
    private func row(for dest: HealthLogDestination) -> some View {
        let logged = snag.healthLogDestinations.contains(dest.identifier)
        Button {
            onSelect(dest)
        } label: {
            HStack {
                Label(
                    dest.displayName,
                    systemImage: dest == .me ? "person.fill" : "person"
                )
                .foregroundStyle(logged ? .secondary : .primary)
                Spacer()
                if logged {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
    }
}

// MARK: - Entry view

private struct HealthLogEntryView: View {
    @Bindable var snag: SnagItem
    let destination: HealthLogDestination

    @State private var didCopy = false

    // Fetch people so we can strip the linked person's name even on the "Me" path.
    @Query private var allPeople: [PersonReference]
    // Keep the registry in sync when confirming a paste for a person destination.
    @AppStorage(kHealthLogPersonIDs) private var registeredRaw = ""

    private var alreadyLogged: Bool {
        snag.healthLogDestinations.contains(destination.identifier)
    }

    /// Name to strip from the front of the snag text.
    /// Priority: destination person > snag's linked person.
    private var stripName: String? {
        if let name = destination.personName { return name }
        guard let id = snag.linkedPersonID else { return nil }
        return allPeople.first { $0.id == id }?.displayName
    }

    private var entryPreview: String {
        let cleaned = HealthLogService.cleanedText(snag.text, personName: stripName)
        return HealthLogService.entryBlock(text: cleaned)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {

            VStack(alignment: .leading, spacing: 4) {
                Label("Health log note", systemImage: "note.text")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(destination.noteTitle)
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 4) {
                Label("Entry to add", systemImage: "doc.on.clipboard")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(entryPreview)
                    .font(.system(.body, design: .monospaced))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            if alreadyLogged {
                Label("Already added to this log.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.subheadline)
            } else if didCopy {
                // User has copied and Notes is open — wait for them to paste and confirm.
                VStack(alignment: .leading, spacing: 12) {
                    Label("Entry copied to clipboard.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.subheadline)

                    Text("Open \u{201C}\(destination.noteTitle)\u{201D} in Notes and paste under the divider line (---).")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        confirmPasted()
                    } label: {
                        Label("Done \u{2014} I pasted it", systemImage: "checkmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Copy again") {
                        UIPasteboard.general.string = entryPreview
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else {
                // Primary: copy entry + open Notes (for an existing note).
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        copyEntryAndOpen()
                    } label: {
                        Label("Copy entry & Open Notes", systemImage: "arrow.up.forward.app")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Text("Paste under the divider line (---) in \u{201C}\(destination.noteTitle)\u{201D}.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                // Secondary: ShareLink for first-time note creation.
                VStack(alignment: .leading, spacing: 6) {
                    ShareLink(
                        item: HealthLogService.shareText(snagText: snag.text, destination: destination,
                                                         stripName: stripName),
                        subject: Text(destination.noteTitle)
                    ) {
                        Label("Set up note with first entry", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Text("First time only. Creates \u{201C}\(destination.noteTitle)\u{201D} with this entry already included.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Add to Health Log")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Actions

    private func copyEntryAndOpen() {
        UIPasteboard.general.string = entryPreview
        didCopy = true
        guard let url = URL(string: "apple-notes://") else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    /// Called when the user confirms they pasted the entry.
    /// Marks the snag as logged and ensures the person is in the health log registry.
    private func confirmPasted() {
        if !snag.healthLogDestinations.contains(destination.identifier) {
            snag.healthLogDestinations.append(destination.identifier)
        }
        // Safety net: if this person wasn't registered via the picker, register them now.
        if case .person(let p) = destination {
            registerPerson(p.id, in: &registeredRaw)
        }
    }
}
