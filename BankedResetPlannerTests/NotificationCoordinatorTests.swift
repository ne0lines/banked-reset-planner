import XCTest
@testable import BankedResetPlanner

final class NotificationCoordinatorTests: XCTestCase {
    func testUsesCustomNameWithoutEmail() {
        let id = AccountID(providerAccountID: "a"), now = Date()
        let event = PlanEvent(id: "e", day: LocalDay(date: now, calendar: .current), instant: now.addingTimeInterval(3600), accountID: id, kind: .redeemBankedReset, creditID: "c")
        let drafts = NotificationCoordinator().drafts(events: [event], aliases: [id: "Jobb"])
        XCTAssertTrue(drafts[0].title.contains("Jobb"))
        XCTAssertFalse(drafts[0].title.contains("@"))
    }
}
