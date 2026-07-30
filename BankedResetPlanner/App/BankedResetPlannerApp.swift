import SwiftUI

@main
struct BankedResetPlannerApp: App {
    var body: some Scene {
        MenuBarExtra("Reset Planner", systemImage: "calendar.badge.clock") {
            Text("Reset Planner")
                .padding()
                .accessibilityIdentifier("planner-root")
        }
        .menuBarExtraStyle(.window)
    }
}
