import SwiftUI

@main
struct SnagApp_iOS: App {
    init() {
        iOSConnectivityManager.shared.configure(with: snagContainer)
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                iOSContentView()
                    .tabItem { Label("Snags", systemImage: "mic.fill") }

                ListenListView()
                    .tabItem { Label("Listen", systemImage: "ear") }
            }
        }
        .modelContainer(snagContainer)
    }
}
