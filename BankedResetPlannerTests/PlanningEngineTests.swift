import XCTest
@testable import BankedResetPlanner

final class PlanningEngineTests: XCTestCase {
    func testDemandCanUseSeveralAccountsAndExtendsFourWeeks() {
        let now = Date(timeIntervalSince1970: 1_785_312_000)
        let accounts = ["a", "b", "c"].map { AccountSnapshot(id: .init(providerAccountID: $0), sourceLabel: $0, email: nil, usedPercent: 50, ordinaryResetsAt: now.addingTimeInterval(604_800), windowMinutes: 10080, resetCredits: [], updatedAt: now, confidence: .exact) }
        let plan = PlanningEngine().makePlan(accounts: accounts, history: [], forecast: .init(dailyPercent: 120, confidence: .normal), overrides: [], now: now, calendar: .current)
        let today = LocalDay(date: now, calendar: .current)
        XCTAssertGreaterThan(Set(plan.allocations.filter { $0.day == today }.map(\.accountID)).count, 1)
        XCTAssertGreaterThanOrEqual(plan.horizonEnd, today.adding(days: 27, calendar: .current))
    }
}
