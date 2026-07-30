import XCTest

final class AppLaunchUITests: XCTestCase {
    func testApplicationLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 3) || app.state == .runningForeground)
    }
}
