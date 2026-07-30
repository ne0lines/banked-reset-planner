import XCTest
@testable import BankedResetPlanner

final class LiveCodexBarTests: XCTestCase {
    func testConfiguredAccountsProduceARealPlan() throws {
        guard FileManager.default.fileExists(atPath: "/Applications/CodexBar.app") else { throw XCTSkip("CodexBar is not installed") }
        let (accounts, samples) = try CodexBarLiveLoader().load()
        XCTAssertEqual(accounts.count, 3)
        XCTAssertGreaterThan(accounts.reduce(0) { $0 + $1.resetCredits.count }, 0)
        let analysis = UsageHistoryAnalyzer().analyze(samples: samples, now: .now, calendar: .current)
        let plan = PlanningEngine().makePlan(accounts: accounts, history: analysis.observations, forecast: analysis.forecast, overrides: [], now: .now, calendar: .current)
        XCTAssertFalse(plan.allocations.isEmpty)
        XCTAssertGreaterThanOrEqual(Set(plan.allocations.map(\.accountID)).count, 2)
    }
}
