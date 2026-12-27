import SwiftUI
import WatchKit

@main
struct pinch_Watch_AppApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                print("App became active — possibly from Action Button")
            }
        }
    }
}
