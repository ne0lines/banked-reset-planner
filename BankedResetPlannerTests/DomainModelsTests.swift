import XCTest
@testable import BankedResetPlanner

final class DomainModelsTests: XCTestCase {
    func testLocalDayRoundTripsAcrossDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let day = LocalDay(year: 2026, month: 10, day: 25)
        XCTAssertEqual(LocalDay(date: day.start(in: calendar), calendar: calendar), day)
        XCTAssertEqual(day.adding(days: 1, calendar: calendar), LocalDay(year: 2026, month: 10, day: 26))
    }

    func testAccountIDUsesProviderAccountID() {
        XCTAssertEqual(AccountID(providerAccountID: "abc").rawValue, "abc")
    }
}
