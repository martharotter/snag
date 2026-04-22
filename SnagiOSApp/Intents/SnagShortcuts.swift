import AppIntents

struct SnagShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SnagItemIntent(),
            phrases: [
                "Snag in \(.applicationName)",
                "New snag in \(.applicationName)",
                "Add to \(.applicationName)",
            ],
            shortTitle: "Snag an Item",
            systemImageName: "mic.fill"
        )
    }
}
