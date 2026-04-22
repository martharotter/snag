import AppIntents
import SwiftData

struct SnagItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Snag an Item"
    static var description = IntentDescription("Saves a new item to your Snag list.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Item", requestValueDialog: IntentDialog("What would you like to snag?"))
    var item: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .result(dialog: "I didn't catch what you'd like to snag. Try again.")
        }

        let context = ModelContext(snagContainer)
        let snagItem = SnagItem(text: trimmed)
        context.insert(snagItem)
        try context.save()

        return .result(dialog: "Got it, I've snagged that!")
    }
}
