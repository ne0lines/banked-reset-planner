import XCTest
@testable import BankedResetPlanner

final class UsageHistoryAnalyzerTests: XCTestCase {
    func testPositiveDeltasAndParallelAccounts() throws {
        let day = Date(timeIntervalSince1970: 1_785_312_000)
        let reset = day.addingTimeInterval(604_800)
        let a = AccountID(providerAccountID: "a"), b = AccountID(providerAccountID: "b")
        let samples = [
            UsageSample(accountID: a, sampledAt: day, resetsAt: reset, usedPercent: 10, windowMinutes: 10080),
            UsageSample(accountID: a, sampledAt: day.addingTimeInterval(60), resetsAt: reset, usedPercent: 30, windowMinutes: 10080),
            UsageSample(accountID: b, sampledAt: day, resetsAt: reset, usedPercent: 5, windowMinutes: 10080),
            UsageSample(accountID: b, sampledAt: day.addingTimeInterval(60), resetsAt: reset, usedPercent: 30, windowMinutes: 10080)
        ]
        let result = UsageHistoryAnalyzer().analyze(samples: samples, now: day, calendar: .current)
        XCTAssertEqual(result.observations.reduce(0) { $0 + $1.consumedPercent }, 45)
        XCTAssertEqual(Set(result.observations.map(\.accountID)), Set([a, b]))
    }
}
