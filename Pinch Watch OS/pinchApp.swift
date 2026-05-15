import SwiftUI
import WatchKit

@main
struct pinch_Watch_AppApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // Detect when the Action Button is pressed
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                // App just opened (could be from Action Button)
                print("App became active — possibly from Action Button")
            }
        }
        // Action Button is configured to open the app via system settings in Xcode → Capabilities → Action Button.
    }
}
