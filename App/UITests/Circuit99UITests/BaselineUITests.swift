import XCTest

final class BaselineUITests: XCTestCase {
    @MainActor
    func testBaselineLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestStoreName", "BaselineUITests", "-UITestFreshStore"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    }
}
