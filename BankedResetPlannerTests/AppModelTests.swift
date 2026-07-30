import XCTest
@testable import BankedResetPlanner

final class AppModelTests: XCTestCase {
    @MainActor func testPreviewHasSevenHistoryDaysAndParallelToday() {
        let now = Date(timeIntervalSince1970: 1_785_312_000), calendar = Calendar.current
        let ids = [AccountID(providerAccountID: "a"), AccountID(providerAccountID: "b")]
        let plan = ResetPlan(generatedAt: now, horizonEnd: LocalDay(date: now, calendar: calendar).adding(days: 27, calendar: calendar), history: [], allocations: ids.map { DayAllocation(day: LocalDay(date: now, calendar: calendar), accountID: $0, plannedPercent: 25, availablePercent: 100) }, events: [], warnings: [])
        let model = AppModel.preview(plan: plan, accounts: [], now: now, calendar: calendar)
        XCTAssertEqual(model.historyDays.count, 7)
        XCTAssertEqual(model.allocations(on: LocalDay(date: now, calendar: calendar)).count, 2)
    }

    @MainActor func testCustomNameReplacesSourceLabel() {
        let now = Date(), id = AccountID(providerAccountID: "a")
        let account = AccountSnapshot(id: id, sourceLabel: "Original", email: "a@example.test", usedPercent: 0, ordinaryResetsAt: now, windowMinutes: 10080, resetCredits: [], updatedAt: now, confidence: .exact)
        let model = AppModel(plan: nil, accounts: [account], now: now)
        model.rename(id, to: "Jobb")
        XCTAssertEqual(model.displayName(for: id), "Jobb")
    }

    @MainActor func testSaveOverrideStoresLockedPeriod() {
        let model = AppModel(plan: nil, accounts: [])
        let value = PlanOverride(id: UUID(), accountID: .init(providerAccountID: "a"), startDay: .init(year: 2026, month: 8, day: 1), endDay: .init(year: 2026, month: 8, day: 2), dailyPercent: 25, isLocked: true)
        model.saveOverride(value)
        XCTAssertEqual(model.overrides, [value])
    }

    @MainActor func testEventsAreAvailableByCalendarDay() {
        let now = Date(), day = LocalDay(date: now, calendar: .current), id = AccountID(providerAccountID: "a")
        let event = PlanEvent(id: "reset", day: day, instant: now, accountID: id, kind: .ordinaryReset, creditID: nil)
        let plan = ResetPlan(generatedAt: now, horizonEnd: day, history: [], allocations: [], events: [event], warnings: [])
        XCTAssertEqual(AppModel(plan: plan, accounts: [], now: now).events(on: day), [event])
    }
}
