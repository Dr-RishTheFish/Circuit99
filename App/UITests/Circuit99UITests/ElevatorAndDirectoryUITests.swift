import XCTest

final class ElevatorAndDirectoryUITests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp(storeName: String, fresh: Bool, reduceMotion: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITestStoreName", storeName]
        if fresh {
            args.append("-UITestFreshStore")
        }
        if reduceMotion {
            args.append("-UITestReduceMotion")
        }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        return app
    }

    @MainActor
    func testElevatorIdleCompositionAndMinimumTouchTargets() {
        let app = launchApp(storeName: "ElevatorIdle", fresh: true)

        let directoryButton = app.buttons["elevator.directoryButton"]
        let settingsButton = app.buttons["elevator.settingsButton"]
        let ascendButton = app.buttons["elevator.ascendButton"]
        let floorIndicator = app.otherElements["elevator.floorIndicator"]
        let progressLabel = app.staticTexts["elevator.progressLabel"]

        XCTAssertTrue(directoryButton.waitForExistence(timeout: 5))
        XCTAssertTrue(settingsButton.exists)
        XCTAssertTrue(ascendButton.exists)
        XCTAssertTrue(floorIndicator.exists)
        XCTAssertTrue(progressLabel.exists)

        XCTAssertTrue(app.staticTexts["CIRCUIT"].exists)
        XCTAssertTrue(app.staticTexts["99"].exists)
        XCTAssertEqual(floorIndicator.label, "Floor 01")
        XCTAssertEqual(progressLabel.label, "0 / 99 FLOORS DISCOVERED")

        XCTAssertGreaterThanOrEqual(directoryButton.frame.width, 44)
        XCTAssertGreaterThanOrEqual(directoryButton.frame.height, 44)
        XCTAssertGreaterThanOrEqual(settingsButton.frame.width, 44)
        XCTAssertGreaterThanOrEqual(settingsButton.frame.height, 44)
        XCTAssertGreaterThanOrEqual(ascendButton.frame.height, 44)
    }

    @MainActor
    func testDirectoryBlocksLockedAndFutureFloorsWithInlineNotice() {
        let app = launchApp(storeName: "DirectoryGuards", fresh: true)

        let directoryButton = app.buttons["elevator.directoryButton"]
        XCTAssertTrue(directoryButton.waitForExistence(timeout: 5))
        directoryButton.tap()

        let closeButton = app.buttons["directory.closeButton"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["FLOOR DIRECTORY"].exists)
        XCTAssertTrue(app.staticTexts["The Tower"].exists)

        let floor03 = app.buttons["directory.floor.03"]
        XCTAssertTrue(floor03.waitForExistence(timeout: 5))
        floor03.tap()

        // Locked floor remains in Directory and presents an inline explanation.
        XCTAssertTrue(closeButton.exists)
        let lockedNotice = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS[c] %@", "Diagnostic:", "Floor 03")
        ).firstMatch
        XCTAssertTrue(lockedNotice.waitForExistence(timeout: 3))

        // Scroll to Floor 42 in 11–99 section and verify future sector notice.
        let floor42 = app.buttons["directory.floor.42"]
        for _ in 0..<8 where !floor42.exists || !floor42.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(floor42.waitForExistence(timeout: 3))
        floor42.tap()

        XCTAssertTrue(closeButton.exists)
        let futureNotice = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS[c] %@", "Diagnostic:", "01–10")
        ).firstMatch
        XCTAssertTrue(futureNotice.waitForExistence(timeout: 3))

        closeButton.tap()
        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSettingsTogglesPersistAcrossRestartAndConfirmedReset() {
        let storeName = "SettingsPersistence"
        var app = launchApp(storeName: storeName, fresh: true)

        let settingsButton = app.buttons["elevator.settingsButton"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 5))
        settingsButton.tap()

        let closeButton = app.buttons["settings.closeButton"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["settings.versionLabel"].label, "0.1")

        let timerToggle = app.switches["settings.timerToggle"]
        XCTAssertTrue(timerToggle.waitForExistence(timeout: 3))
        let initialTimerValue = (timerToggle.value as? String) ?? "1"
        XCTAssertEqual(initialTimerValue, "1")
        timerToggle.tap()

        closeButton.tap()
        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))

        // Terminate and relaunch against the same named store without -UITestFreshStore.
        app.terminate()
        app = launchApp(storeName: storeName, fresh: false)

        app.buttons["elevator.settingsButton"].tap()
        XCTAssertTrue(app.buttons["settings.closeButton"].waitForExistence(timeout: 5))
        let reloadedTimerToggle = app.switches["settings.timerToggle"]
        XCTAssertEqual(reloadedTimerToggle.value as? String, "0")

        // Reset progress asks for explicit confirmation; Cancel leaves sheet open.
        let resetButton = app.buttons["settings.resetProgressButton"]
        XCTAssertTrue(resetButton.waitForExistence(timeout: 3))
        resetButton.tap()

        let cancelAlertButton = app.alerts.buttons["Cancel"]
        XCTAssertTrue(cancelAlertButton.waitForExistence(timeout: 3))
        cancelAlertButton.tap()
        XCTAssertTrue(app.buttons["settings.closeButton"].exists)

        // Confirmed reset dismisses Settings and keeps tower clean at 0 / 99.
        resetButton.tap()
        let confirmResetButton = app.alerts.buttons["Reset Progress"]
        XCTAssertTrue(confirmResetButton.waitForExistence(timeout: 3))
        confirmResetButton.tap()

        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["elevator.progressLabel"].label, "0 / 99 FLOORS DISCOVERED")
    }
}
