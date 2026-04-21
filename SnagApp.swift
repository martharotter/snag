import SwiftUI
import SwiftData
import UserNotifications
import WatchKit

@main
struct SnagApp: App {
    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        Task { @MainActor in SnagApp.scheduleDailyEmail() }
        WatchConnectivityManager.shared.configure(with: snagContainer)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(snagContainer)
        .backgroundTask(.appRefresh("daily-email")) {
            await SnagApp.runDailyEmail()
            SnagApp.scheduleDailyEmail()
        }
    }

    private static func scheduleDailyEmail() {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = 22
        components.minute = 0
        var target = Calendar.current.date(from: components)!
        if target <= Date() {
            target = Calendar.current.date(byAdding: .day, value: 1, to: target)!
        }
        WKApplication.shared().scheduleBackgroundRefresh(
            withPreferredDate: target,
            userInfo: nil
        ) { _ in }
    }

    private static func runDailyEmail() async {
        let context = ModelContext(snagContainer)
        let snags = (try? context.fetch(FetchDescriptor<SnagItem>())) ?? []
        try? await EmailService.sendDailySummary(snags: snags)
    }
}
