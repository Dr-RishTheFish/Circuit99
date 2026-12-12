import XCTest

final class Floor09And10BossUITests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    func testFloor09AlternateRepairAndFloor10ThreeStageBossWithMidStage2Resume() {
        let storeName = "Floor09And10Boss"
        var app = launchApp(storeName: storeName, fresh: true, reduceMotion: true)

        // Advance cleanly through Floors 01–08 to unlock Floor 09.
        advanceCanonicalFloors01To08(in: app)

        // Floor 09: Circuit Repair (alternate equivalent repair S2 = 4 Ω, S3 = 2 Ω)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 09")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "CIRCUIT REPAIR")

        let vBusPill = app.descendants(matching: .any)["challenge.liveReadoutPill.V_bus"]
        let vOutPill = app.descendants(matching: .any)["challenge.liveReadoutPill.V_out"]
        let iLoadPill = app.descendants(matching: .any)["challenge.liveReadoutPill.I_load"]

        XCTAssertTrue(vBusPill.waitForExistence(timeout: 3))
        XCTAssertEqual(vBusPill.label, "V_bus = 12.00 V")
        XCTAssertEqual(vOutPill.label, "V_out = 0.00 V")
        XCTAssertEqual(iLoadPill.label, "I_load = 0.00 A")
        XCTAssertTrue(app.staticTexts["challenge.slotSelectionPrompt"].exists)

        app.buttons["schematic.slot.S2"].tap()
        let s2Option = app.buttons["tray.option.r-4"]
        XCTAssertTrue(s2Option.waitForExistence(timeout: 3))
        ensureVisible(s2Option, in: app)
        s2Option.tap()

        app.buttons["schematic.slot.S3"].tap()
        let s3Option = app.buttons["tray.option.r-2"]
        XCTAssertTrue(s3Option.waitForExistence(timeout: 3))
        ensureVisible(s3Option, in: app)
        s3Option.tap()

        XCTAssertEqual(iLoadPill.label, "I_load = 2.00 A")
        XCTAssertEqual(vBusPill.label, "V_bus = 12.00 V")

        submitAndAdvanceToNextFloor(in: app)

        // Floor 10 Stage 1: Repair Lighting Branch
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 10")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "RESTORE THE WORKSHOP")
        XCTAssertEqual(
            app.staticTexts["challenge.stageProgressLabel"].label,
            "STAGE 01 OF 03 · REPAIR LIGHTING"
        )

        let stage1LampPill = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        XCTAssertEqual(stage1LampPill.label, "I_lamp = 0.00 A")

        app.buttons["schematic.slot.R_ballast"].tap()
        let ballast2Ohm = app.buttons["tray.option.ballast-2"]
        XCTAssertTrue(ballast2Ohm.waitForExistence(timeout: 3))
        ensureVisible(ballast2Ohm, in: app)
        ballast2Ohm.tap()
        XCTAssertEqual(stage1LampPill.label, "I_lamp = 3.00 A")

        app.buttons["challenge.primaryActionButton"].tap()

        // Floor 10 Stage 2: Calibrate Control Branch
        let stageLabel = app.staticTexts["challenge.stageProgressLabel"]
        XCTAssertTrue(stageLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(stageLabel.label, "STAGE 02 OF 03 · CALIBRATE CONTROL")

        let stage2LampPill = app.descendants(matching: .any)["challenge.liveReadoutPill.I_lamp"]
        let stage2CtrlPill = app.descendants(matching: .any)["challenge.liveReadoutPill.V_ctrl"]
        XCTAssertEqual(stage2LampPill.label, "I_lamp = 3.00 A")
        XCTAssertEqual(stage2CtrlPill.label, "V_ctrl = 12.00 V")

        // Exit mid-Stage 2, terminate app, relaunch, and verify Stage 2 + Stage 1 lock persist.
        app.buttons["challenge.elevatorButton"].tap()
        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["elevator.floorIndicator"].label, "Floor 10")

        app.terminate()
        app = launchApp(storeName: storeName, fresh: false, reduceMotion: true)

        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(stageLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(stageLabel.label, "STAGE 02 OF 03 · CALIBRATE CONTROL")
        XCTAssertEqual(stage2LampPill.label, "I_lamp = 3.00 A")

        // Calibrate R_ctrl1 slider to 16 Ω -> V_ctrl = 8.00 V while I_lamp stays 3.00 A.
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 16, minOhms: 4, maxOhms: 24)
        XCTAssertEqual(stage2CtrlPill.label, "V_ctrl = 8.00 V")
        XCTAssertEqual(stage2LampPill.label, "I_lamp = 3.00 A")

        app.buttons["challenge.primaryActionButton"].tap()

        // Floor 10 Stage 3: System Verification
        XCTAssertEqual(stageLabel.label, "STAGE 03 OF 03 · SYSTEM VERIFICATION")
        tapKeypadSequence(["4"], in: app)
        app.buttons["challenge.primaryActionButton"].tap()

        // Workshop Complete finale
        XCTAssertTrue(app.staticTexts["Workshop Complete."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["workshop.floorsClearedLabel"].label, "10 / 10 FLOORS CLEARED")
        XCTAssertEqual(app.staticTexts["workshop.starsLabel"].label, "30 / 30 STARS")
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
    private func advanceCanonicalFloors01To08(in app: XCUIApplication) {
        // 01
        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 4, minOhms: 1, maxOhms: 24)
        submitAndAdvanceToNextFloor(in: app)

        // 02
        tapKeypadSequence(["1", "2"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // 03
        tapKeypadSequence(["2"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // 04
        let option6 = app.buttons["tray.option.r-6"]
        XCTAssertTrue(option6.waitForExistence(timeout: 3))
        ensureVisible(option6, in: app)
        option6.tap()
        submitAndAdvanceToNextFloor(in: app)

        // 05
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 8, minOhms: 2, maxOhms: 24)
        setSlider(identifier: "challenge.slider.R2", in: app, toOhms: 4, minOhms: 2, maxOhms: 24)
        submitAndAdvanceToNextFloor(in: app)

        // 06
        tapKeypadSequence(["3"], in: app)
        let sign = app.buttons["keypad.sign"]
        ensureVisible(sign, in: app)
        sign.tap()
        submitAndAdvanceToNextFloor(in: app)

        // 07
        tapKeypadSequence(["4"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // 08
        tapKeypadSequence(["6"], in: app)
        submitAndAdvanceToNextFloor(in: app)
    }

    @MainActor
    private func submitAndAdvanceToNextFloor(in app: XCUIApplication) {
        let submit = app.buttons["challenge.primaryActionButton"]
        XCTAssertTrue(submit.waitForExistence(timeout: 3))
        submit.tap()

        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        let nextButton = app.buttons["completion.nextFloorButton"]
        XCTAssertTrue(nextButton.waitForExistence(timeout: 3))
        nextButton.tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func tapKeypadSequence(_ tokens: [String], in app: XCUIApplication) {
        for token in tokens {
            let button = token == "." ? app.buttons["keypad.decimal"] : app.buttons["keypad.digit.\(token)"]
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            ensureVisible(button, in: app)
            button.tap()
        }
    }

    @MainActor
    private func ensureVisible(_ element: XCUIElement, in app: XCUIApplication) {
        if element.exists && element.isHittable {
            return
        }
        let scrollEdge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.6))
        let scrollUpTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.3))
        let scrollDownTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.85))
        for _ in 0..<4 where !element.isHittable {
            scrollEdge.press(forDuration: 0.02, thenDragTo: scrollUpTarget)
        }
        for _ in 0..<4 where !element.isHittable {
            scrollEdge.press(forDuration: 0.02, thenDragTo: scrollDownTarget)
        }
    }

    @MainActor
    private func setSlider(
        identifier: String,
        in app: XCUIApplication,
        toOhms targetOhms: Int,
        minOhms: Int,
        maxOhms: Int
    ) {
        let slider = app.descendants(matching: .any)[identifier]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        ensureVisible(slider, in: app)

        let span = Double(maxOhms - minOhms)
        let frame = slider.frame
        let thumbDiameter: Double = 22.0
        let usableWidth = max(1.0, Double(frame.width) - thumbDiameter)
        let trackNormalizedY = max(0.5, (Double(frame.height) - 22.0) / max(1.0, Double(frame.height)))

        var aimOhms = Double(targetOhms)
        for _ in 0..<6 {
            let currentValueString = (slider.value as? String) ?? ""
            if currentValueString == "\(targetOhms) ohms" {
                return
            }

            if let current = Int(currentValueString.prefix(while: { $0.isNumber })),
               current != targetOhms {
                aimOhms += Double(targetOhms - current) * 0.5
            }

            let fraction = min(1.0, max(0.0, (aimOhms - Double(minOhms)) / span))
            let xOffset = (thumbDiameter * 0.5) + fraction * usableWidth
            let normalizedX = min(0.98, max(0.02, xOffset / max(1.0, Double(frame.width))))

            slider.coordinate(
                withNormalizedOffset: CGVector(dx: normalizedX, dy: trackNormalizedY)
            ).tap()
        }

        XCTAssertEqual(slider.value as? String, "\(targetOhms) ohms")
    }
}
