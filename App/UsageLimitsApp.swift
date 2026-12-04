import SwiftUI

@main struct UsageLimitsApp: App {
    @StateObject private var model = UsageViewModel()

    var body: some Scene {
        WindowGroup(L10n.appName, id: "main") {
            MainView(model: model)
        }
        .windowResizability(.contentSize)

        MenuBarExtra(L10n.menuName, systemImage: "chart.bar.fill") {
            BackgroundMenu(model: model)
        }
    }
}
