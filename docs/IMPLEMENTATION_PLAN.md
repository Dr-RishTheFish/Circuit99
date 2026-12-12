# Circuit 99 — Phased Implementation Plan

> **Rule**: Do **not** expand into Floors 02–10 until Milestone 4 (Floor 01 Vertical Slice Gate) passes completely on both `iPhone 16 Pro` and `iPhone SE (3rd generation)`.

---

## 1. Pre-Implementation Workspace Hygiene (Milestone 0)

Verified during Phase 0:
- Workspace path resolves to `/Users/rishthefish/Downloads/circuit99` (case-insensitive equivalent of `Circuit99`).
- Available tools: `Xcode 27.2 (27B52)`, `Swift 6.4.2`, `XcodeGen 2.46.0`, `iOS 18.0` Simulator runtime (`iPhone 16 Pro`, `iPhone SE (3rd generation)`).
- **Cleanup items for Milestone 0**:
  1. Replace the leftover web-template `.gitignore` with an iOS / Xcode / SPM / macOS `.gitignore` (ignoring `.DS_Store`, `.build/`, `DerivedData/`, `xcuserdata/`, `*.xcworkspace/xcuserdata`, and generated `Circuit99.xcodeproj/`—regenerated deterministically via `xcodegen generate`—or keeping `.xcodeproj` gitignored with a single `xcodegen generate` pre-build step).
  2. Remove stale leftover template files `.env.example` and `.env.local` (from an unrelated web template) after confirming with the user, while keeping `PROJECT_HANDOFF.md` and `Circuit99_UI_Kit/` intact.

---

## 2. Dependency-Aware Milestones (0–8)

### Milestone 0 — Repository Scaffolding & Shared Contracts
- **Dependencies**: Approved implementation plan.
- **Scope**:
  - Update `.gitignore` for Xcode/Swift/SPM.
  - Create `project.yml` (XcodeGen) defining `Circuit99` (iOS 18.0, Swift 6, iPhone portrait-only), `Circuit99AppTests`, `Circuit99UITests`, and local package link to `Packages/Circuit99Engine`.
  - Scaffold `Packages/Circuit99Engine/Package.swift` (`.iOS(.v18)`, `.macOS(.v15)`).
  - Implement core value-type contracts: `ChallengeEngine`, `CircuitGraph`, `CircuitComponent`, `CircuitPresentation`, `CircuitSolution`, `SolverDiagnostics`, `SeededGenerator`, `AnswerValidationPolicy`, `ChallengeSessionState` + `ChallengeSessionReducer`, `StarScoringEngine`, `ProgressionModels`.
  - Generate `Circuit99.xcodeproj` via `xcodegen generate`.
- **Completion Criteria**:
  - `swift build --package-path Packages/Circuit99Engine` succeeds with zero warnings under Swift 6 strict concurrency.
  - `xcodegen generate` produces `Circuit99.xcodeproj` cleanly and `xcodebuild build` compiles a minimal `Circuit99App` shell.
  - Zero forbidden imports (`SwiftUI`, `UIKit`, `SwiftData`, `AVFoundation`, `CoreHaptics`) inside `Circuit99Engine`.

### Milestone 1 — Pure-Swift Engineering Engine & Validated MNA Solver
- **Dependencies**: Milestone 0.
- **Scope**:
  - Implement `LinearSystemSolver` (Gaussian elimination with partial pivoting, relative singularity check, residual verification).
  - Implement `MNASystemBuilder`, `DCCircuitSolver`, and `EquivalentResistanceAnalyzer`.
  - Implement `NumericalInputParser`, engineering `Formatters`, `StarScoringEngine`, `ProgressionReducer`, `ChallengeSessionReducer`, and `Floor01OhmsLaw` (canonical `12 V`, `3 A` target, `4 Ω` + seeded variants, hints, diagnostics, worked solution).
  - Write unit tests covering analytical textbook circuits, power conservation ($\sum P = 0$), singular/floating/shorted/conflicting/open edge cases, `SeededGenerator` determinism, scoring boundaries, and Floor 01 validation.
- **Completion Criteria**:
  - `swift test --package-path Packages/Circuit99Engine` passes 100% of mathematical, edge-case, scoring, session, and Floor 01 tests.

### Milestone 2 — Native Design System, Navigation & SwiftData Persistence
- **Dependencies**: Milestone 0 (runs in parallel with late Milestone 1 once contracts stabilize).
- **Scope**:
  - Implement `ThemeTokens`, `Typography`, `BrassSurfaceStyle`, `PrimaryActionButtonStyle` matching `Circuit99_UI_Kit/design-tokens.json` & `DESIGN.md`.
  - Implement `NavigationCoordinator` with transition debouncing (`isTransitioning`) and explicit route/modal states.
  - Implement `SchemaV1` (`FloorProgressRecord`, `ChallengeAttemptRecord`, `ActiveSessionSnapshotRecord`, `PlayerSettingsRecord`), `PersistenceController` (with non-destructive init failure recovery), `PersistenceMapper`, and `ProgressionStore`.
  - Implement `ElevatorView`, `ElevatorDoorsView` (brushed brass + Reduce Motion support), `FloorIndicatorView`, `DirectorySheetView` (`01–99` 4-column circular grid, 4 distinct accessible states), and `SettingsSheetView`.
- **Completion Criteria**:
  - `Circuit99AppTests` pass persistence mapping, SwiftData restart recovery, atomic unlock rules, and navigation debounce tests.

### Milestone 3 — Complete Floor 01 Vertical Slice
- **Dependencies**: Milestones 1 & 2.
- **Scope**:
  - Implement `SchematicCanvasView` & `SchematicSymbolRenderer` (normalized `[0, 1]` vector rendering: IEEE zigzag resistor, DC cell, wire routing, live `#7CE0BA` signal flow animation).
  - Implement `PrecisionSliderView`, live `I = X.XX A` readout pill, `ChallengeView` adaptive layout (including compact `iPhone SE`), `EngineersNotesDrawer` (`HINT` + 3 tiers + assisted option), `DiagnosticBannerView`, and `CompletionView` (`Cleared.`, stars, non-mastery label, `V = IR` + substitution + explanation, `NEXT FLOOR ↑` / `REPLAY FLOOR`).
  - Wire essential `sensoryFeedback` / `CoreHaptics` for slider detents, submit feedback, and elevator motion.
  - Wire `ActiveSessionSnapshot` auto-save on background/exit to Elevator + exact session resume.
  - Record Floor 02 unlock state cleanly upon clearing Floor 01 while safely blocking entry into unimplemented Floor 02 until Milestone 5 (e.g., restrained placeholder guard only during the vertical-slice test or Directory unlock verification).
- **Completion Criteria**:
  - End-to-end Floor 01 loop works from Elevator -> Doors -> Floor 01 -> Hints/Diagnostics -> `RESTORE POWER` -> `Cleared.` -> Directory shows `01` Completed (stars) and `02` Current/Unlocked.

### Milestone 4 — Mandatory Vertical-Slice Acceptance Gate
- **Dependencies**: Milestone 3.
- **Gate Rule**: **Hard stop** before Floors 02–10.
- **Verification**:
  1. `swift test --package-path Packages/Circuit99Engine` passes cleanly.
  2. `xcodebuild test` (`Circuit99AppTests` + `Floor01VerticalSliceUITests`) passes on **both** `iPhone 16 Pro (OS=18.0)` and `iPhone SE (3rd generation) (OS=18.0)`.
  3. Capture simulator screenshots of Elevator, Directory, Floor 01 Challenge (idle, hint expanded, diagnostic state), and Completion on **both** devices and visually compare side-by-side against `Circuit99_UI_Kit/references/Circuit99-master.png` and `screens/01`–`04.png`.
  4. Verify touch targets `>= 44 pt`, Dynamic Type scaling, and VoiceOver labels.

### Milestone 5 — Parallel Implementation of Floors 02–08
- **Dependencies**: Milestone 4 gate passed.
- **Scope**:
  - **Engine Floors**: Implement `Floor02SeriesCircuits`, `Floor03ParallelCircuits`, `Floor04ElectricalPower`, `Floor05VoltageDivider`, `Floor06KCL`, `Floor07KVL`, `Floor08MixedCircuits` with canonical problems, constructive `SeededGenerator` replay, hints, diagnostics, worked solutions, and 200-seed batch tests.
  - **Shared UI Controls**: Implement `InstrumentKeypadView` (`0–9`, `.`, `±`, `⌫`, `CLR`, monospaced amber readout, fixed unit), `ComponentTrayView` (for Floor 04 discrete loads), and schematic support for multi-branch parallel/mixed topologies, signed current arrows (Floor 06), `+ / −` drop polarities (Floor 07), and `?` unknown badges.
  - **Integration**: Register Floors 02–08 in `FloorCatalog`, unlock `NEXT FLOOR ↑` transitions through Floor 08, and keep Floor 09 gracefully gated until Milestone 6.
- **Completion Criteria**:
  - Every floor `01–08` passes engine unit tests (canonical + 200 seeds) and simulator UI flow tests without layout overflow on `iPhone SE`.

### Milestone 6 — Floor 09 Repair & Floor 10 Persistent 3-Stage Boss
- **Dependencies**: Milestone 5 (shared keypad, tray, and multi-branch schematic primitives ready).
- **Scope**:
  - Implement `Floor09CircuitRepair` (4 fault classes without auto-highlighting, multi-solution MNA validation, dynamic fault diagnostics).
  - Implement `Floor10RestoreWorkshop` (persistent 2-branch DC bus across 3 stages, stage locking, exact seeded math, stage-aware 1–3 star scoring).
  - Implement schematic tap-to-select slot overlay (`>= 44 pt` hit targets with `#D2B477` selection frame), discreet 3-stage progress indicator, and `WorkshopCompleteView` (`10 / 10 FLOORS CLEARED`, `XX / 30 STARS`, concept summary, Elevator/Directory actions, zero mastery claims, no Floor 11 route).
- **Completion Criteria**:
  - `Floor09Tests` (all 4 fault types + multi-solution repair) and `Floor10Tests` (full 3-stage progression + snapshot resume mid-stage + scoring) pass; UI tests complete Floors 09 & 10 cleanly.

### Milestone 7 — Full Integration, Procedural Replay, Audio & Accessibility Polish
- **Dependencies**: Milestone 6.
- **Scope**:
  - Implement procedural `AVAudioEngine` soundscape (`ProceduralAudioService`: relay click, door glide, dial detents, part snap, energization hum, gentle amber fault tone, completion chime) with graceful interruption/Simulator fallback and Settings toggle integration.
  - Complete accessibility audit across all 10 floors: VoiceOver labels for schematic components/readouts/keypad/slots, Dynamic Type at accessibility sizes (`AX1–AX3`), Reduce Motion transitions (`Elevator`, schematic flow, hint drawer), and non-color state redundancy checks.
  - Run full 200-seed procedural stress tests across all 10 floors verifying zero unsolvable graphs, zero unreachable slider/tray answers, and deterministic seed parity.
- **Completion Criteria**:
  - All `Circuit99EngineTests`, `Circuit99AppTests`, and `Circuit99UITests` pass with zero skipped assertions.

### Milestone 8 — Final Simulator QA & Prototype Delivery
- **Dependencies**: Milestone 7.
- **Scope**:
  - Clean `xcodegen generate` + full build & test sweep on `iPhone 16 Pro (iOS 18.0)` and `iPhone SE (3rd generation) (iOS 18.0)`.
  - Visual screenshot inspection of Elevator, Directory (`01–99`), representative Tuning (`01, 05`), Analysis (`02, 06, 08`), Repair (`09`), Boss (`10` Stages 1–3), `Cleared.`, `Workshop Complete.`, and `Settings`.
  - Verify `PROJECT_HANDOFF.md` and `Circuit99_UI_Kit/` remain untouched and zero out-of-scope features exist.
- **Completion Criteria**:
  - Deliverable ready for handoff/approval with verified build, test logs, and simulator screenshots.

---

## 3. Key Trade-Offs & Risk Mitigations

1. **Direct Ideal Bus vs. Series Main Feed on Floor 10**: Using an ideal `24 V` bus `nBus` cleanly decouples Lighting (Stage 1) and Control (Stage 2) branches so tuning Stage 2 never breaks Stage 1's `3.00 A` lamp current, while still yielding rich parallel Stage 3 verification (`I_total` and `R_eq`).
2. **MacOS + iOS Platform Support in `Circuit99Engine/Package.swift`**: Adding `.macOS(.v15)` alongside `.iOS(.v18)` allows `swift test` to verify 100+ mathematical and generator tests in ~1–2 seconds directly on the host without waiting on Simulator boot, while Xcode compiles the exact same source for `iOS 18.0`.
3. **Pure SwiftUI + `AVAudioEngine` Synthesis vs. Bundled Audio Clips**: Synthesizing subtle mechanical/electrical clicks & chimes procedurally in memory eliminates binary audio asset bloat and matches the precision-instrument aesthetic, guarded cleanly against headless/audio-session errors.
4. **Compact Screen Scroll Fallback (`iPhone SE`)**: Keeping schematic + primary controls un-scrolled on `iPhone SE` under default text sizes while automatically enabling a restrained scroll container when `"Engineer's Notes"` or large Dynamic Type expands protects `>= 44 pt` touch targets without sacrificing the `03-ohms-law.png` silhouette.
