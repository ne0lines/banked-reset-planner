import SwiftUI

@main
struct BankedResetPlannerApp: App {
    @State private var model = AppModel.live()
    var body: some Scene {
        MenuBarExtra(model.menuBarTitle, systemImage: model.menuBarSymbol) {
            PlannerPopoverView(model: model)
                .accessibilityIdentifier("planner-root")
        }
        .menuBarExtraStyle(.window)
        Settings { SettingsView(model: model) }
    }
}
