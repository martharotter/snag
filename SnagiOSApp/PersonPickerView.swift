import SwiftUI
import SwiftData

/// A sheet that lets the user link a snag to an existing person, or create a new one.
struct PersonPickerView: View {
    @Binding var selectedPersonID: UUID?
    var snagText: String = ""
    @Query(sort: \PersonReference.displayName) private var people: [PersonReference]
    @Environment(\.dismiss) private var dismiss
    @State private var showCreate = false

    var body: some View {
        NavigationStack {
            List {
                Button {
                    selectedPersonID = nil
                    dismiss()
                } label: {
                    HStack {
                        Text("None")
                            .foregroundStyle(.secondary)
                        Spacer()
                        if selectedPersonID == nil {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }

                Button {
                    showCreate = true
                } label: {
                    Label("New Person…", systemImage: "person.badge.plus")
                        .foregroundStyle(.blue)
                }

                ForEach(people) { person in
                    Button {
                        selectedPersonID = person.id
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.displayName)
                                    .foregroundStyle(.primary)
                                if !person.aliases.isEmpty {
                                    Text(person.aliases.joined(separator: ", "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if selectedPersonID == person.id {
                                Image(systemName: "checkmark").foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Link Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showCreate) {
                NewPersonInPickerView(selectedPersonID: $selectedPersonID, snagText: snagText, onComplete: { dismiss() })
            }
        }
    }
}

/// Two-step sub-view: (1) enter name, (2) set up the canonical Apple Note.
private struct NewPersonInPickerView: View {
    @Binding var selectedPersonID: UUID?
    var snagText: String = ""
    let onComplete: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var displayName = ""
    @State private var aliasInput = ""
    @State private var createdPerson: PersonReference? = nil

    private var trimmedName: String { displayName.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        if let person = createdPerson {
            noteSetupView(for: person)
        } else {
            nameInputView
        }
    }

    // MARK: Step 1 — name entry

    private var nameInputView: some View {
        Form {
            Section {
                TextField("Name", text: $displayName)
                    .autocorrectionDisabled()
            }
            Section {
                TextField("e.g. Jo, JoJo", text: $aliasInput)
                    .autocorrectionDisabled()
            } header: {
                Text("Aliases")
            } footer: {
                Text("Optional. Comma-separated alternate names or nicknames.")
            }
        }
        .navigationTitle("New Person")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create") { create() }
                    .disabled(trimmedName.isEmpty)
            }
        }
    }

    private func create() {
        let normalized = PersonMatcher.normalize(trimmedName)
        // If a person with the same normalized name already exists, link to them rather than
        // creating an accidental duplicate.
        if let existing = try? modelContext.fetch(FetchDescriptor<PersonReference>()),
           let duplicate = existing.first(where: { PersonMatcher.normalize($0.displayName) == normalized }) {
            selectedPersonID = duplicate.id
            createdPerson = duplicate
            return
        }
        let aliases = aliasInput
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let person = PersonReference(displayName: trimmedName, aliases: aliases)
        modelContext.insert(person)
        selectedPersonID = person.id
        createdPerson = person
    }

    // MARK: Step 2 — note setup

    private func noteSetupView(for person: PersonReference) -> some View {
        VStack(spacing: 28) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.green)

            VStack(spacing: 8) {
                Text(person.displayName)
                    .font(.title2).bold()
                Text("Linked. Now set up their Apple Note to store context like facts, recommendations, and gift ideas.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(spacing: 12) {
                // ShareLink opens the system share sheet; user picks Notes to save the template.
                ShareLink(
                    item: person.canonicalNoteBody(initialItems: snagText.isEmpty ? [] : [(PersonNoteSectionRouter.route(snagText), snagText)]),
                    subject: Text(person.canonicalNoteTitle)
                ) {
                    Label("Save Note to Apple Notes", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal)

                Text("In Notes, save it to the \u{201C}People\u{201D} folder — create that folder first if it doesn\u{2019}t exist yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Button("Skip for now") { onComplete() }
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }

            Spacer()
        }
        .navigationTitle("Set Up Note")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { onComplete() }
            }
        }
        // Dismiss after the share sheet is used so the user lands back in context.
        .interactiveDismissDisabled(false)
    }
}
