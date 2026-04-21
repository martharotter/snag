import SwiftUI
import SwiftData

struct PeopleListView: View {
    @Query(sort: \PersonReference.displayName) private var people: [PersonReference]
    @Environment(\.modelContext) private var modelContext
    @State private var showCreate = false
    @State private var selectedPerson: PersonReference? = nil

    private let noteService: any PersonNoteService = AppleNotesPersonNoteService()

    var body: some View {
        List {
            ForEach(people) { person in
                Button {
                    selectedPerson = person
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(person.displayName)
                            .foregroundStyle(.primary)
                        if !person.aliases.isEmpty {
                            Text(person.aliases.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .onDelete { indexSet in
                for index in indexSet {
                    modelContext.delete(people[index])
                }
            }
        }
        .navigationTitle("People")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showCreate = true
                } label: {
                    Image(systemName: "person.badge.plus")
                }
            }
        }
        .overlay {
            if people.isEmpty {
                ContentUnavailableView(
                    "No People Yet",
                    systemImage: "person.circle",
                    description: Text("Tap + to add someone.")
                )
            }
        }
        .sheet(isPresented: $showCreate) {
            CreatePersonView()
        }
        .navigationDestination(item: $selectedPerson) { person in
            PersonDetailView(person: person, noteService: noteService)
        }
    }
}

struct CreatePersonView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var aliasInput = ""
    @State private var showDuplicateAlert = false

    private var trimmedName: String { displayName.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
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
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { attemptCreate() }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .alert("Already Exists", isPresented: $showDuplicateAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Create Anyway") { create() }
            } message: {
                Text("\"\(trimmedName)\" already exists. Create a duplicate?")
            }
        }
    }

    private func attemptCreate() {
        let normalized = PersonMatcher.normalize(trimmedName)
        if let existing = try? modelContext.fetch(FetchDescriptor<PersonReference>()),
           existing.contains(where: { PersonMatcher.normalize($0.displayName) == normalized }) {
            showDuplicateAlert = true
            return
        }
        create()
    }

    private func create() {
        let aliases = aliasInput
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        modelContext.insert(PersonReference(displayName: trimmedName, aliases: aliases))
        dismiss()
    }
}
