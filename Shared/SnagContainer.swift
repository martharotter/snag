import Foundation
import SwiftData

let snagContainer: ModelContainer = {
    do {
        #if os(iOS)
        let schema = Schema([SnagItem.self, PersonReference.self, ListenItem.self])
        guard let storeURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: "group.com.martharotter.snag")?
            .appendingPathComponent("snag.store") else {
            fatalError("App Group container unavailable — ensure group.com.martharotter.snag is enabled in entitlements.")
        }
        let config = ModelConfiguration(schema: schema, url: storeURL)
        #else
        // watchOS: PersonReference is iOS-only, and CloudKit sync is disabled —
        // the watch has no cross-device sync and CloudKit's push setup causes a
        // freeze on save when it can't complete initialisation.
        let schema = Schema([SnagItem.self])
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        #endif
        return try ModelContainer(for: schema, configurations: [config])
    } catch {
        fatalError("SwiftData failed to load: \(error)")
    }
}()
