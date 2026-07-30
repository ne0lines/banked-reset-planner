import XCTest
@testable import BankedResetPlanner

final class AppSmokeTests: XCTestCase {
    func testBundleIdentifier() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "se.davidhermansson.BankedResetPlanner")
    }
}
