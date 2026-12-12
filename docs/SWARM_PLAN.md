# Circuit 99 — Dependency-Aware Swarm Execution Plan

> **Purpose**: Defines the structured `/swarm` execution workflow for implementing Circuit 99 V0.1 after `/plan` approval, preventing competing architectures, maintaining file ownership isolation, and enforcing the Milestone 4 Floor 01 Vertical Slice Gate.

---

## 1. Swarm Governance Rules

1. **Single Integration Owner**: One designated integration owner (the **Coordinator** or dedicated `integrator` role) owns `project.yml`, `Circuit99.xcodeproj` regeneration, `FloorCatalog.swift` registration, `RootView.swift` wiring, final merges, and gating `xcodebuild` / `swift test` runs.
2. **Contract-First Sequential Start**: Parallel workers **must not** spawn before Milestone 0's shared contracts (`Circuit99Engine/Sources/Circuit99Engine/Contracts/` and `Circuit/`) compile cleanly. Workers implement against the frozen contracts—never invent alternative solver types, DTOs, or UI routers.
3. **Mandatory Milestone 4 Gate**: Floors 02–10 workers (`Wave 3`) **must not** be spawned until `qa-verifier` signs off on Milestone 4 (Floor 01 Vertical Slice passing tests & visual QA on `iPhone 16 Pro` and `iPhone SE`).
4. **Workspace Isolation**:
   - Concurrent code-editing workers use `workspace: "share"` with strictly disjoint file ownership.
   - Read-only QA / verification workers use `workspace: "inherit"` after the Integration Owner merges branch outputs.

---

## 2. Execution Waves & Dependency Graph

```text
[Coordinator: Milestone 0 — Repo, project.yml, Contracts]
                         |
         +---------------+---------------+
         v                               v
   (Wave 1A: M1)                   (Wave 1B: M2)
  solver-engineer                 design-system-ui
         |                               |
         +---------------+---------------+
                         |
                         v
           (Wave 2: M3 — Integration)
             persistence-nav + floor01-slice
                         |
                         v
        [MILESTONE 4 GATE: qa-verifier on 16 Pro & SE]
                         |  (Hard Gate)
       +-----------------+-----------------+-----------------+
       v                 v                 v                 v
  (Wave 3A: M5)     (Wave 3B: M5)     (Wave 3C: M5)     (Wave 3D: M5)
 floors-analysis-a  floors-tuning    floors-kirchhoff  gameplay-controls-ui
       |                 |                 |                 |
       +-----------------+-----------------+-----------------+
                         |
                         v
             (Wave 4: M6 — Boss Floors)
           boss-floors-engineer + boss-ui-integrator
                         |
                         v
          (Wave 5: M7 — Polish & Audio/A11y)
                 audio-a11y-polish
                         |
                         v
       [MILESTONE 8 GATE: qa-verifier + Coordinator Delivery]
```

---

## 3. Agent Specifications

### Agent 0 — `coordinator` (Integration Owner — Main Session)
- **Responsibility**: Owns Milestone 0 (`project.yml`, `.gitignore`, `Package.swift`, shared contracts), merges worker branches in dependency order, updates `FloorCatalog` and navigation routes, resolves any cross-module conflicts, runs `xcodegen generate`, and gates Milestone transitions.
- **Owned Files**: `project.yml`, `.gitignore`, `Packages/Circuit99Engine/Package.swift`, `Packages/Circuit99Engine/Sources/Circuit99Engine/Contracts/*`, `Packages/Circuit99Engine/Sources/Circuit99Engine/Circuit/*`, `Packages/Circuit99Engine/Sources/Circuit99Engine/Generation/FloorCatalog.swift`, `App/Sources/App/*`.
- **Gate Checks**: `swift build --package-path Packages/Circuit99Engine`, `xcodegen generate`, `xcodebuild build`.

### Agent 1 — `solver-engineer` (Wave 1A — Milestone 1)
- **Responsibility**: Implement the pure-Swift DC MNA solver, Gaussian elimination with partial pivoting, equivalent resistance analyzer, `SeededGenerator`, `NumericalInputParser`, formatters, `StarScoringEngine`, `ProgressionReducer`, `ChallengeSessionReducer`, and `Floor01OhmsLaw`.
- **Inputs**: `docs/ARCHITECTURE.md`, `docs/FLOOR_SPECIFICATIONS.md`, Milestone 0 contracts.
- **Expected Outputs**: Complete working solver + Floor 01 engine + passing `Circuit99EngineTests`.
- **Owned Files & Directories**:
  - `Packages/Circuit99Engine/Sources/Circuit99Engine/Solver/*`
  - `Packages/Circuit99Engine/Sources/Circuit99Engine/Generation/SeededGenerator.swift`, `NumericalInputParser.swift`, `Formatters.swift`, `FloorGenerator.swift`
  - `Packages/Circuit99Engine/Sources/Circuit99Engine/Floors/Floor01OhmsLaw.swift`
  - `Packages/Circuit99Engine/Tests/Circuit99EngineTests/*` (except Floors 02–10 tests)
- **Shared Interfaces**: `DCCircuitSolving`, `ChallengeEngine`, `CircuitGraph`, `ChallengeSessionReducer`, `StarScoringEngine`.
- **Dependencies**: Milestone 0 contracts.
- **Tests to Run**: `swift test --package-path Packages/Circuit99Engine`.
- **Acceptance Criteria**: Zero forbidden imports; 100% pass on analytical circuits, power balance ($\sum P = 0$), singular/floating/shorted/conflicting/open edge cases, `SeededGenerator` determinism, scoring boundaries, and Floor 01 (canonical + 200 seeds).

### Agent 2 — `design-system-ui` (Wave 1B — Milestone 2, parallel with `solver-engineer`)
- **Responsibility**: Build native SwiftUI design tokens, typography, brass elevator doors & animations, floor indicator, Directory (`01–99`), Settings sheet, `PrecisionSliderView`, `EngineersNotesDrawer`, `DiagnosticBannerView`, and `SchematicCanvasView` (single-loop + Floor 01 primitives).
- **Inputs**: `Circuit99_UI_Kit/` (`DESIGN.md`, `design-tokens.json`, `references/Circuit99-master.png`, `screens/01`–`04.png`), `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`.
- **Expected Outputs**: Compilable SwiftUI design system and core views matching `Circuit99-master.png`.
- **Owned Files & Directories**:
  - `App/Sources/DesignSystem/*`
  - `App/Sources/Components/ElevatorDoorsView.swift`, `FloorIndicatorView.swift`, `PrecisionSliderView.swift`, `EngineersNotesDrawer.swift`, `DiagnosticBannerView.swift`
  - `App/Sources/Components/Schematic/*`
  - `App/Sources/Screens/ElevatorView.swift`, `DirectorySheetView.swift`, `SettingsSheetView.swift`, `CompletionView.swift`
  - `App/Resources/Assets.xcassets/*`
- **Shared Interfaces**: `CircuitGraph`, `CircuitPresentation`, `CircuitSolution`, `FloorDescriptor`, `ProgressionState`.
- **Dependencies**: Milestone 0 contracts.
- **Tests to Run**: `xcodebuild build` against `Circuit99` scheme on iOS 18.0 Simulator.
- **Acceptance Criteria**: Exact token palette & typography; `>= 44 pt` hit targets; Reduce Motion door cross-dissolve; non-mastery `Cleared.` layout.

### Agent 3 — `persistence-nav` (Wave 2 — Milestone 2–3)
- **Responsibility**: Implement `SchemaV1` SwiftData models, `PersistenceController` (with safe recovery), `PersistenceMapper`, `ProgressionStore`, `NavigationCoordinator` (debounced transitions), `HapticService`, and wire `ChallengeView` + `RootView` with `Floor01OhmsLaw` for the vertical slice.
- **Inputs**: `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`, outputs of Waves 1A & 1B.
- **Expected Outputs**: End-to-end persistent Floor 01 vertical slice + `Circuit99AppTests` + `Floor01VerticalSliceUITests`.
- **Owned Files & Directories**:
  - `App/Sources/Navigation/*`
  - `App/Sources/Persistence/*`
  - `App/Sources/Services/HapticService.swift`, `MotionPreference.swift`, `FeedbackService.swift`
  - `App/Sources/Screens/ChallengeView.swift`
  - `App/Tests/Circuit99AppTests/*`
  - `App/UITests/Circuit99UITests/ElevatorAndDirectoryUITests.swift`, `Floor01VerticalSliceUITests.swift`
- **Shared Interfaces**: `ChallengeEngine`, `ChallengeSessionState`, `ProgressionReducer`, `ElevatorView`, `CompletionView`, `SchematicCanvasView`.
- **Dependencies**: Wave 1A (`solver-engineer`) & Wave 1B (`design-system-ui`) merged by Coordinator.
- **Tests to Run**: `xcodebuild test` on `Circuit99AppTests` and `Floor01VerticalSliceUITests`.
- **Acceptance Criteria**: Full Floor 01 flow works end-to-end; restart persistence & unfinished session resume verified; Floor 02 unlock recorded without entering unimplemented Floor 02.

### Agent 4 — `qa-verifier` (Milestone 4 Gate & Milestone 8 Gate — `workspace: "inherit"`)
- **Responsibility**: Independent verification gatekeeper. Executes full `swift test` and `xcodebuild test` suites on both `iPhone 16 Pro` and `iPhone SE (3rd generation)`, captures simulator screenshots, compares directly against `Circuit99_UI_Kit/`, and reports pass/fail with concrete evidence.
- **Inputs**: Merged workspace + `docs/TESTING.md` + `Circuit99_UI_Kit/`.
- **Expected Outputs**: Verification report + simulator screenshots confirming visual fidelity, layout safety, accessibility, and zero test skips.
- **Owned Files & Directories**: Read-only verification across repo (no production code edits).
- **Dependencies**: Merged Milestone 3 (for M4 gate) and merged Milestone 7 (for M8 gate).
- **Tests to Run**: All commands in `docs/TESTING.md` §1.
- **Acceptance Criteria**: 100% test pass on both simulators + visual inspection sign-off before Milestone 5 begins and before final delivery.

### Wave 3 Agents (Milestone 5 — Parallel ONLY after Milestone 4 Gate Passes)

#### Agent 5 — `floors-analysis-a`
- **Responsibility**: Implement `Floor02SeriesCircuits.swift`, `Floor03ParallelCircuits.swift`, `Floor08MixedCircuits.swift` (canonical + 200-seed constructive generation, `EquivalentResistanceAnalyzer` parity, hints, non-leaking diagnostics, worked solutions) + `Floor02To08Tests` (Series/Parallel/Mixed subset).
- **Owned Files**: `Floors/Floor02SeriesCircuits.swift`, `Floors/Floor03ParallelCircuits.swift`, `Floors/Floor08MixedCircuits.swift`, `Tests/.../Floors/Floor02_03_08Tests.swift`.
- **Shared Interfaces**: `ChallengeEngine`, `DCCircuitSolver`, `EquivalentResistanceAnalyzer`, `AnswerValidationPolicy`.
- **Dependencies**: Milestone 4 Gate.
- **Tests**: `swift test --filter Floor02_03_08Tests`.

#### Agent 6 — `floors-tuning`
- **Responsibility**: Implement `Floor04ElectricalPower.swift` and `Floor05VoltageDivider.swift` (canonical + constructive seeded generation, discrete load tray & dual-slider divider with physical equivalence acceptance, hints, diagnostics, worked solutions) + tests.
- **Owned Files**: `Floors/Floor04ElectricalPower.swift`, `Floors/Floor05VoltageDivider.swift`, `Tests/.../Floors/Floor04_05Tests.swift`.
- **Shared Interfaces**: `ChallengeEngine`, `DCCircuitSolver`, `ComponentInteractionRole`.
- **Dependencies**: Milestone 4 Gate.
- **Tests**: `swift test --filter Floor04_05Tests`.

#### Agent 7 — `floors-kirchhoff`
- **Responsibility**: Implement `Floor06KCL.swift` and `Floor07KVL.swift` (MNA-backed junction & closed-loop topologies, signed arrow/polarity conventions exercising `±`, non-leaking diagnostics, hints, worked solutions) + tests.
- **Owned Files**: `Floors/Floor06KCL.swift`, `Floors/Floor07KVL.swift`, `Tests/.../Floors/Floor06_07Tests.swift`.
- **Shared Interfaces**: `ChallengeEngine`, `DCCircuitSolver`, `CircuitPresentation`.
- **Dependencies**: Milestone 4 Gate.
- **Tests**: `swift test --filter Floor06_07Tests`.

#### Agent 8 — `gameplay-controls-ui`
- **Responsibility**: Build `InstrumentKeypadView.swift` (`0–9`, `.`, `±`, `⌫`, `CLR`, amber readout + unit), `ComponentTrayView.swift`, and extend `SchematicSymbolRenderer.swift` for multi-branch parallel/mixed buses, current arrows, `+ / −` drop markers, and `?` unknown badges + UI tests for Floors 02–08.
- **Owned Files**: `App/Sources/Components/InstrumentKeypadView.swift`, `App/Sources/Components/ComponentTrayView.swift`, `App/Sources/Components/Schematic/SchematicSymbolRenderer.swift`, `App/UITests/Circuit99UITests/AnalysisKeypadUITests.swift`.
- **Shared Interfaces**: `NumericalInputParser`, `ChallengeWorkingState`, `CircuitPresentation`.
- **Dependencies**: Milestone 4 Gate.
- **Tests**: `xcodebuild test` (`AnalysisKeypadUITests`) after Coordinator integrates Wave 3 into `FloorCatalog` and `ChallengeView`.

### Wave 4 Agents (Milestone 6 — Boss Floors 09 & 10)

#### Agent 9 — `boss-floors-engineer`
- **Responsibility**: Implement `Floor09CircuitRepair.swift` (all 4 fault types, multi-solution validation, non-spoiling telemetry diagnostics) and `Floor10RestoreWorkshop.swift` (persistent 2-branch bus, 3 sequential stages, stage locking, exact seeded `(m, c)` integers, stage-aware scoring) + unit tests.
- **Owned Files**: `Floors/Floor09CircuitRepair.swift`, `Floors/Floor10RestoreWorkshop.swift`, `Tests/.../Floors/Floor09Tests.swift`, `Tests/.../Floors/Floor10Tests.swift`.
- **Dependencies**: Merged Wave 3 (`FloorCatalog` updated by Coordinator).
- **Tests**: `swift test --filter "Floor09|Floor10"`.

#### Agent 10 — `boss-ui-integrator`
- **Responsibility**: Implement tap-to-select schematic slot overlay (`>= 44 pt` hit targets, `#D2B477` selection highlight), discreet 3-stage Floor 10 progress bar, `WorkshopCompleteView.swift`, and `Floor09RepairUITests` / `Floor10WorkshopUITests`.
- **Owned Files**: `App/Sources/Components/Schematic/SchematicSlotOverlay.swift`, `App/Sources/Screens/WorkshopCompleteView.swift`, `App/Sources/Components/StageProgressHeaderView.swift`, `App/UITests/Circuit99UITests/Floor09RepairUITests.swift`, `Floor10WorkshopUITests.swift`.
- **Dependencies**: Merged Wave 3 + `boss-floors-engineer` interfaces.
- **Tests**: `xcodebuild test` (`Floor09RepairUITests`, `Floor10WorkshopUITests`).

### Wave 5 Agent (Milestone 7 — Audio & Accessibility Polish)

#### Agent 11 — `audio-a11y-polish`
- **Responsibility**: Implement non-blocking `ProceduralAudioService.swift` (`AVAudioEngine` synthesized relay clicks, door glide, dial detents, part snaps, energization/fault/completion tones honoring audio interruptions & Settings), complete `SchematicAccessibilityOverlay.swift`, and run `AccessibilityAndLayoutUITests.swift` across `AX2` Dynamic Type & Reduce Motion on `iPhone SE`.
- **Owned Files**: `App/Sources/Services/ProceduralAudioService.swift`, `App/Sources/Components/Schematic/SchematicAccessibilityOverlay.swift`, `App/UITests/Circuit99UITests/AccessibilityAndLayoutUITests.swift`.
- **Dependencies**: Merged Milestone 6.
- **Tests**: `xcodebuild test` (`AccessibilityAndLayoutUITests`).

---

## 4. Integration & Conflict Prevention Protocol

1. **Strict Ownership Boundaries**: No two concurrent workers ever edit `FloorCatalog.swift`, `ChallengeView.swift`, `RootView.swift`, or `project.yml`. Only the Coordinator updates registration/wiring files after worker branches finish.
2. **Contract Amendments**: If a worker discovers a missing field on a shared contract (`ChallengeInstance`, `CircuitPresentation`, etc.), it notifies the Coordinator before modifying `Contracts/`, allowing the Coordinator to issue a single coordinated interface update.
3. **Branch Landing Check**: Before merging any worker's `share` workspace, the Coordinator runs `swift test --package-path Packages/Circuit99Engine` and `xcodebuild build` to ensure the repository remains continuously green.
