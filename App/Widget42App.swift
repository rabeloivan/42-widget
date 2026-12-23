import SwiftUI

@main
struct Widget42App: App {
    var body: some Scene {
        #if os(macOS)
        Window("42 Pace", id: "main") { SettingsView().frame(minWidth: 420, minHeight: 560) }
            .windowResizability(.contentMinSize)
        #else
        WindowGroup { SettingsView() }
        #endif
    }
}
