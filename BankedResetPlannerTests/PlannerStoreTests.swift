import XCTest
@testable import BankedResetPlanner

final class PlannerStoreTests: XCTestCase {
    func testRoundTripAliases() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "state.json")
        let store = PlannerStore(url: url)
        let id = AccountID(providerAccountID: "a")
        try await store.save(.init(version: 1, aliases: [id: "Jobb"], overrides: [], cachedPlan: nil, deliveredNotificationIDs: []))
        let loaded = try await store.load()
        XCTAssertEqual(loaded.aliases[id], "Jobb")
    }
}
