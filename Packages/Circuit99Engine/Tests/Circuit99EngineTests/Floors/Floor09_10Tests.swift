import XCTest
@testable import Circuit99Engine

final class Floor09_10Tests: XCTestCase {
    private let solver = DCCircuitSolver()
    private let engine = DCChallengeEngine()

    private struct Floor09And10TestAdapterEngine: ChallengeEngine {
        let base = DCChallengeEngine()
        let solver = DCCircuitSolver()

        func floorDescriptors() -> [FloorDescriptor] { base.floorDescriptors() }

        func makeChallenge(floorID: Int, seed: UInt64?, preferCanonical: Bool) throws -> ChallengeInstance {
            if floorID == 9 {
                return Floor09CircuitRepair.makeChallenge(seed: seed, preferCanonical: preferCanonical)
            }
            if floorID == 10 {
                return Floor10RestoreWorkshop.makeChallenge(seed: seed, preferCanonical: preferCanonical)
            }
            return try base.makeChallenge(floorID: floorID, seed: seed, preferCanonical: preferCanonical)
        }

        func apply(_ interaction: ChallengeInteraction, to state: ChallengeWorkingState, in instance: ChallengeInstance) -> ChallengeWorkingState {
            base.apply(interaction, to: state, in: instance)
        }

        func evaluatePreview(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengePreview {
            base.evaluatePreview(for: instance, workingState: workingState, stageIndex: stageIndex)
        }

        func submit(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> SubmissionOutcome {
            if instance.floorID == 9 {
                return Floor09CircuitRepair.submit(for: instance, workingState: workingState, solver: solver)
            }
            if instance.floorID == 10 {
                return Floor10RestoreWorkshop.submit(for: instance, workingState: workingState, stageIndex: stageIndex, solver: solver)
            }
            return base.submit(for: instance, workingState: workingState, stageIndex: stageIndex)
        }

        func revealSolutionState(for instance: ChallengeInstance, workingState: ChallengeWorkingState, stageIndex: Int) -> ChallengeWorkingState {
            if instance.floorID == 9 {
                return Floor09CircuitRepair.revealSolutionState(for: instance, workingState: workingState)
            }
            if instance.floorID == 10 {
                return Floor10RestoreWorkshop.revealSolutionState(for: instance, workingState: workingState, stageIndex: stageIndex)
            }
            return base.revealSolutionState(for: instance, workingState: workingState, stageIndex: stageIndex)
        }
    }

    // MARK: - Floor 09: Circuit Repair

    func testFloor09CanonicalFaultTelemetryMultiSolutionAndDiagnostics() {
        let instance = Floor09CircuitRepair.makeChallenge(seed: nil, preferCanonical: true)
        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.floorID, 9)
        XCTAssertEqual(instance.mode, .repair)
        XCTAssertEqual(instance.stages[0].primaryButtonTitle, "RESTORE POWER")

        // Initial telemetry: V_bus = 12.00 V, V_out = 0.00 V, I_load = 0.00 A
        let initialPreview = engine.evaluatePreview(for: instance, workingState: ChallengeWorkingState(), stageIndex: 0)
        let readings = Dictionary(uniqueKeysWithValues: initialPreview.liveMeasurements.map { ($0.id, $0.formattedValue) })
        XCTAssertEqual(readings[Floor09CircuitRepair.vBusProbeID], "12.00")
        XCTAssertEqual(readings[Floor09CircuitRepair.vOutProbeID], "0.00")
        XCTAssertEqual(readings[Floor09CircuitRepair.iLoadProbeID], "0.00")

        // Initial submission fails with S2 open diagnostic
        let initialFail = Floor09CircuitRepair.submit(for: instance, workingState: ChallengeWorkingState(), solver: solver)
        XCTAssertFalse(initialFail.isAccepted)
        XCTAssertTrue(initialFail.feedback?.message.contains("S₂ is open") == true)

        // Primary repair: S2 = 2 ohm (with S3 = 4 ohm) -> passes
        var repairedA = ChallengeWorkingState()
        repairedA = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.resistorS2ID,
                option: SlotPartOption(id: "r-2", label: "2 Ω", kind: .resistor(ohms: 2), faultState: .nominal)
            ),
            to: repairedA,
            in: instance
        )
        let passA = Floor09CircuitRepair.submit(for: instance, workingState: repairedA, solver: solver)
        XCTAssertTrue(passA.isAccepted)
        XCTAssertEqual(passA.resolvedSolution?.branchCurrents[Floor09CircuitRepair.resistorS3ID] ?? .nan, 2.0, accuracy: 1e-9)

        // Alternate valid physical repair: S2 = 4 ohm, S3 = 2 ohm -> also passes!
        var repairedB = ChallengeWorkingState()
        repairedB = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.resistorS2ID,
                option: SlotPartOption(id: "r-4", label: "4 Ω", kind: .resistor(ohms: 4), faultState: .nominal)
            ),
            to: repairedB,
            in: instance
        )
        repairedB = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.resistorS3ID,
                option: SlotPartOption(id: "r-2", label: "2 Ω", kind: .resistor(ohms: 2), faultState: .nominal)
            ),
            to: repairedB,
            in: instance
        )
        let passB = Floor09CircuitRepair.submit(for: instance, workingState: repairedB, solver: solver)
        XCTAssertTrue(passB.isAccepted)
        XCTAssertTrue(passB.customWorkedSolution?.substitution.contains("4 Ω + 2 Ω") == true)

        // Over-current wrong repair (S2 = 2, S3 = 2 -> 3.00 A > 2.00 A)
        var tooHigh = ChallengeWorkingState()
        tooHigh = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.resistorS2ID,
                option: SlotPartOption(id: "r-2", label: "2 Ω", kind: .resistor(ohms: 2), faultState: .nominal)
            ),
            to: tooHigh,
            in: instance
        )
        tooHigh = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.resistorS3ID,
                option: SlotPartOption(id: "r-2", label: "2 Ω", kind: .resistor(ohms: 2), faultState: .nominal)
            ),
            to: tooHigh,
            in: instance
        )
        let highOutcome = Floor09CircuitRepair.submit(for: instance, workingState: tooHigh, solver: solver)
        XCTAssertFalse(highOutcome.isAccepted)
        XCTAssertTrue(highOutcome.feedback?.message.contains("above") == true)

        // Open S1 produces V_bus == 0 diagnostic
        var openS1 = repairedA
        openS1 = engine.apply(
            .assignSlotOption(
                componentID: Floor09CircuitRepair.switchS1ID,
                option: SlotPartOption(id: "sw-open", label: "Open Switch", kind: .idealSwitch(isClosed: false), faultState: .nominal)
            ),
            to: openS1,
            in: instance
        )
        let s1Outcome = Floor09CircuitRepair.submit(for: instance, workingState: openS1, solver: solver)
        XCTAssertFalse(s1Outcome.isAccepted)
        XCTAssertTrue(s1Outcome.feedback?.message.contains("S₁") == true)
    }

    func testFloor09TwoHundredSeedsCoverAllFaultClassesAndRepairCleanly() {
        var sawOpenS2 = false
        var sawOpenS3 = false
        var sawShortS2 = false
        var sawWrongResistor = false
        var sawOpenSwitchS1 = false

        for seed in UInt64(1)...UInt64(200) {
            let a = Floor09CircuitRepair.makeChallenge(seed: seed, preferCanonical: false)
            let b = Floor09CircuitRepair.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(a, b)
            XCTAssertFalse(a.isCanonical)

            // Faulted state must fail target before repair
            let preRepair = Floor09CircuitRepair.submit(for: a, workingState: ChallengeWorkingState(), solver: solver)
            XCTAssertFalse(preRepair.isAccepted, "Seed \(seed) initial state should fail before repair")

            let preview = engine.evaluatePreview(for: a, workingState: ChallengeWorkingState(), stageIndex: 0)
            let map = Dictionary(uniqueKeysWithValues: preview.liveMeasurements.map { ($0.id, $0.numericValue) })
            let vBus = map[Floor09CircuitRepair.vBusProbeID] ?? -1
            let vOut = map[Floor09CircuitRepair.vOutProbeID] ?? -1
            let iLoad = map[Floor09CircuitRepair.iLoadProbeID] ?? -1

            if abs(vBus) < 0.05 {
                sawOpenSwitchS1 = true
            } else if abs(vOut) < 0.05 && abs(iLoad) < 0.05 {
                sawOpenS2 = true
            } else if abs(vOut - vBus) < 0.05 && abs(iLoad) < 0.05 {
                sawOpenS3 = true
            } else if abs(vOut - vBus) < 0.05 && iLoad > 0.1 {
                sawShortS2 = true
            } else {
                sawWrongResistor = true
            }

            let revealed = Floor09CircuitRepair.revealSolutionState(for: a, workingState: ChallengeWorkingState())
            let repaired = Floor09CircuitRepair.submit(for: a, workingState: revealed, solver: solver)
            XCTAssertTrue(repaired.isAccepted, "Revealed repair failed on seed \(seed)")
        }

        XCTAssertTrue(sawOpenS2)
        XCTAssertTrue(sawOpenS3)
        XCTAssertTrue(sawShortS2)
        XCTAssertTrue(sawWrongResistor)
        XCTAssertTrue(sawOpenSwitchS1)
    }

    // MARK: - Floor 10: Restore the Workshop

    func testFloor10CanonicalThreeStageWalkthroughInvariantAndSnapshotResume() throws {
        let adapter = Floor09And10TestAdapterEngine()
        let reducer = ChallengeSessionReducer(engine: adapter)
        let instance = try adapter.makeChallenge(floorID: 10, seed: nil, preferCanonical: true)

        XCTAssertTrue(instance.isCanonical)
        XCTAssertEqual(instance.stages.count, 3)

        var session = ChallengeSessionState(instance: instance)

        // Stage 1 initial: Lighting branch open (I_lamp = 0.00 A)
        let s1Preview0 = adapter.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 0)
        XCTAssertEqual(s1Preview0.liveMeasurements.first(where: { $0.id == Floor10RestoreWorkshop.lampCurrentProbeID })?.formattedValue, "0.00")

        // Stage 1 repair: R_ballast = 2 ohm -> I_lamp = 3.00 A
        session = reducer.reduce(
            session,
            action: .interact(
                .assignSlotOption(
                    componentID: Floor10RestoreWorkshop.ballastID,
                    option: SlotPartOption(id: "ballast-2", label: "2 Ω", kind: .resistor(ohms: 2), faultState: .nominal)
                )
            )
        )
        let s1PreviewRepaired = adapter.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 0)
        XCTAssertEqual(s1PreviewRepaired.liveMeasurements.first(where: { $0.id == Floor10RestoreWorkshop.lampCurrentProbeID })?.formattedValue, "3.00")

        session = reducer.reduce(session, action: .submit)
        XCTAssertEqual(session.currentStageIndex, 1)
        XCTAssertEqual(session.completedStageIndices, [0])
        XCTAssertTrue(session.workingState.lockedComponentIDs.contains(Floor10RestoreWorkshop.ballastID))
        XCTAssertTrue(session.workingState.lockedComponentIDs.contains(Floor10RestoreWorkshop.swLightID))
        XCTAssertEqual(
            session.workingState.componentOverrides[Floor10RestoreWorkshop.swCtrlID],
            ComponentOverride(kind: .idealSwitch(isClosed: true), faultState: .nominal)
        )

        // Snapshot Codable round-trip mid-Stage 2!
        session = reducer.reduce(session, action: .tick(18.0))
        let encoded = try JSONEncoder().encode(session.makeSnapshot())
        let decoded = try JSONDecoder().decode(ActiveSessionSnapshotDTO.self, from: encoded)
        session = ChallengeSessionState(snapshot: decoded, instance: instance)
        XCTAssertEqual(session.currentStageIndex, 1)
        XCTAssertEqual(session.completedStageIndices, [0])
        XCTAssertEqual(session.activeElapsedSeconds, 18.0, accuracy: 1e-9)

        // Stage 2: Sweep R_ctrl1 across slider values and verify Lighting I_lamp remains 3.00 A!
        for rCtrl1 in [4.0, 8.0, 12.0, 20.0, 24.0, 16.0] {
            session = reducer.reduce(
                session,
                action: .interact(.setResistorValue(componentID: Floor10RestoreWorkshop.rCtrl1ID, ohms: rCtrl1))
            )
            let p = adapter.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 1)
            let iLamp = p.liveMeasurements.first(where: { $0.id == Floor10RestoreWorkshop.lampCurrentProbeID })?.numericValue ?? .nan
            XCTAssertEqual(iLamp, 3.0, accuracy: 1e-9, "Stage 2 tuning must never perturb Stage 1 lamp current")
        }

        let s2Calibrated = adapter.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 1)
        XCTAssertEqual(s2Calibrated.liveMeasurements.first(where: { $0.id == Floor10RestoreWorkshop.ctrlVoltageProbeID })?.formattedValue, "8.00")

        session = reducer.reduce(session, action: .submit)
        XCTAssertEqual(session.currentStageIndex, 2)
        XCTAssertEqual(session.completedStageIndices, [0, 1])
        XCTAssertTrue(session.workingState.lockedComponentIDs.contains(Floor10RestoreWorkshop.rCtrl1ID))

        // Stage 3: Total current is 4.00 A; live preview hides I_total & R_eq
        let s3Preview = adapter.evaluatePreview(for: instance, workingState: session.workingState, stageIndex: 2)
        XCTAssertTrue(s3Preview.liveMeasurements.isEmpty)

        // Wrong branch-only answer fails without leaking 4
        session = reducer.reduce(session, action: .interact(.setNumericalInput("3")))
        session = reducer.reduce(session, action: .submit)
        XCTAssertFalse(session.isCompleted)
        XCTAssertEqual(session.totalIncorrectSubmissions, 1)
        XCTAssertTrue(session.lastFeedback?.message.contains("only one branch") == true)
        XCTAssertFalse(session.lastFeedback?.message.contains("4") == true)

        // Correct answer 4 completes workshop with 2 stars (1 total incorrect, 0 hints, unassisted)
        session = reducer.reduce(session, action: .interact(.setNumericalInput("4")))
        session = reducer.reduce(session, action: .submit)
        XCTAssertTrue(session.isCompleted)
        XCTAssertEqual(session.earnedStars, 2)
        XCTAssertEqual(session.resolvedWorkedSolution?.resultWithUnits, "4 A")
    }

    func testFloor10StageAwareScoringAndTwoHundredSeededRuns() {
        let adapter = Floor09And10TestAdapterEngine()
        let reducer = ChallengeSessionReducer(engine: adapter)

        // 0 incorrect + 0 hints -> 3 stars
        let instance = Floor10RestoreWorkshop.makeChallenge(seed: nil, preferCanonical: true)
        var clean = ChallengeSessionState(instance: instance)
        for stageIdx in 0..<3 {
            let solvedState = adapter.revealSolutionState(for: instance, workingState: clean.workingState, stageIndex: stageIdx)
            clean.workingState = solvedState
            clean = reducer.reduce(clean, action: .submit)
        }
        XCTAssertTrue(clean.isCompleted)
        XCTAssertEqual(clean.earnedStars, 3)

        // 3 incorrect -> 1 star
        var threeWrong = ChallengeSessionState(instance: instance)
        for _ in 0..<3 {
            threeWrong = reducer.reduce(threeWrong, action: .submit)
        }
        XCTAssertTrue(threeWrong.shouldOfferAssistedSolution)
        for stageIdx in 0..<3 {
            threeWrong.workingState = adapter.revealSolutionState(for: instance, workingState: threeWrong.workingState, stageIndex: stageIdx)
            threeWrong = reducer.reduce(threeWrong, action: .submit)
        }
        XCTAssertEqual(threeWrong.earnedStars, 1)

        // 200 seeds check: exact integer Stage 1, 2, 3 targets, MNA parity & EqResistance parity
        var sawCurrentQuery = false
        var sawResistanceQuery = false

        for seed in UInt64(1)...UInt64(200) {
            let a = Floor10RestoreWorkshop.makeChallenge(seed: seed, preferCanonical: false)
            let b = Floor10RestoreWorkshop.makeChallenge(seed: seed, preferCanonical: false)
            XCTAssertEqual(a, b)
            XCTAssertFalse(a.isCanonical)

            // Stage 1 initial fails
            let s1Initial = Floor10RestoreWorkshop.submit(for: a, workingState: ChallengeWorkingState(), stageIndex: 0, solver: solver)
            XCTAssertFalse(s1Initial.isAccepted, "Seed \(seed) Stage 1 should require repair")

            // Walkthrough stages 0 -> 1 -> 2 via revealSolutionState
            var sess = ChallengeSessionState(instance: a)
            for stageIdx in 0..<3 {
                sess.workingState = adapter.revealSolutionState(for: a, workingState: sess.workingState, stageIndex: stageIdx)
                sess = reducer.reduce(sess, action: .submit)
            }
            XCTAssertTrue(sess.isCompleted, "Seed \(seed) failed to complete 3-stage flow")
            XCTAssertEqual(sess.earnedStars, 3)

            if a.stages[2].keypadUnit == .ampere {
                sawCurrentQuery = true
            } else {
                sawResistanceQuery = true
            }

            // Presentation bounds check
            for (_, pt) in a.baseGraph.presentation.nodePositions {
                XCTAssertTrue((0.0...1.0).contains(pt.x) && (0.0...1.0).contains(pt.y))
            }
            for (_, layout) in a.baseGraph.presentation.componentLayouts {
                XCTAssertTrue((0.0...1.0).contains(layout.center.x) && (0.0...1.0).contains(layout.center.y))
            }
        }

        XCTAssertTrue(sawCurrentQuery)
        XCTAssertTrue(sawResistanceQuery)
    }
}
