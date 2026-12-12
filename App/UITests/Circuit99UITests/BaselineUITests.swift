import XCTest

final class BaselineUITests: XCTestCase {
    func testBaselineLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    }
}
