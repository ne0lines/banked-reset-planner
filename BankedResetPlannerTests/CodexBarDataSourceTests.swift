import XCTest
@testable import BankedResetPlanner

final class CodexBarDataSourceTests: XCTestCase {
    func testNormalizerJoinsStableIdentityAndSortsCredits() throws {
        let cli = Data(#"[{"account":"Reserv","provider":"codex","source":"oauth","usage":{"accountEmail":"b@example.test","updatedAt":"2026-07-31T08:00:00Z","dataConfidence":"exact","secondary":{"resetsAt":"2026-08-05T12:37:17Z","usedPercent":25,"windowMinutes":10080},"codexResetCredits":{"availableCount":2,"credits":[{"id":"late","expires_at":"2026-08-12T17:34:12Z","status":"available"},{"id":"early","expires_at":"2026-08-11T21:08:33Z","status":"available"}]}}}]"#.utf8)
        let managed = Data(#"{"accounts":[{"email":"b@example.test","providerAccountID":"account-b","workspaceLabel":"Reserv"}],"version":1}"#.utf8)

        let accounts = try CodexBarNormalizer().normalize(cli: cli, managed: managed)

        XCTAssertEqual(accounts.map(\.id.rawValue), ["account-b"])
        XCTAssertEqual(accounts[0].resetCredits.map(\.id), ["early", "late"])
        XCTAssertEqual(accounts[0].sourceLabel, "Reserv")
    }
}
