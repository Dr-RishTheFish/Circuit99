# Circuit 99 — Testing & Quality Assurance Plan

> **Verified Toolchain Baseline**:
> - `Xcode 27.2 (27B52)` | `Apple Swift 6.4.2` | `XcodeGen 2.46.0`
> - **Simulators (`iOS 18.0`)**:
>   - `iPhone 16 Pro` (`C22BC42D-7EEA-4254-8E8E-BAA254C90909`)
>   - `iPhone SE (3rd generation)` (`4227A1A5-016D-4C36-9915-E35A4AE16E29`)

---

## 1. Exact Build & Verification Commands

```bash
# 0. Regenerate Xcode project from project.yml (never edit .xcodeproj manually)
xcodegen generate

# 1. Pure-Swift Engineering Engine Unit Tests (runs directly on macOS host)
swift test --package-path Packages/Circuit99Engine

# 2. App Build Verification (iOS 18.0 Simulator)
xcodebuild build \
  -project Circuit99.xcodeproj \
  -scheme Circuit99 \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.0'

# 3. Full App + UI Test Suite on iPhone 16 Pro (iOS 18.0)
xcodebuild test \
  -project Circuit99.xcodeproj \
  -scheme Circuit99 \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.0'

# 4. Full App + UI Test Suite on iPhone SE (3rd generation) (iOS 18.0)
xcodebuild test \
  -project Circuit99.xcodeproj \
  -scheme Circuit99 \
  -destination 'platform=iOS Simulator,name=iPhone SE (3rd generation),OS=18.0'

# 5. Simulator Boot & Visual Screenshot Capture
xcrun simctl boot "iPhone 16 Pro" || true
xcrun simctl boot "iPhone SE (3rd generation)" || true
xcrun simctl io "iPhone 16 Pro" screenshot /tmp/c99-iphone16pro.png
xcrun simctl io "iPhone SE (3rd generation)" screenshot /tmp/c99-iphonese.png
```

---

## 2. Pure-Swift Engine Test Suite (`Circuit99EngineTests`)

### 2.1 Independent Mathematical Reference Tests (`LinearSystemSolverTests`, `DCCircuitSolverTests`)
Every test compares MNA output against **independently derived closed-form hand equations** (never duplicating solver matrix code):
- **Single-loop Ohm's Law**: $V \in \{5, 12, 24\}\text{ V}, R \in \{2, 4, 8\}\ \Omega \implies I = V/R$, $P_R = V^2/R$.
- **Series & Parallel Networks**: analytical division & $R_{\text{eq}}$ across 2, 3, and 4 resistors.
- **Wheatstone Bridge (Unbalanced & Balanced)**: 5-resistor non-series-parallel bridge checked against closed-form nodal equations; verify zero bridge current when $R_1 R_4 = R_2 R_3$.
- **Multi-Source Superposition**: 2-loop circuit with two opposing/aiding DC voltage sources and mixed current + voltage sources.
- **Power Conservation (Tellegen's Theorem)**: Assert $|\sum P_{\text{supplied}} - \sum P_{\text{dissipated}}| \le 10^{-8}\text{ W}$ on every solved test circuit.
- **Equivalent Resistance (`EquivalentResistanceAnalyzer`)**: Compare passive test-source MNA results against closed-form formulas for series, parallel, ladder, and bridge networks.

### 2.2 Boundary & Fault-Condition Tests (`SolverEdgeCaseTests`)
- **Open Circuits & Open Switches**: Verify valid open paths report `I = 0 A`, non-NaN energized source-side voltages, and accurate `energizedComponents` flags without crashing.
- **Short Circuits**: Shorted resistor behaves as `0 V` node link; shorted ideal voltage source triggers `.conflictingVoltageSources` rather than returning garbage.
- **Conflicting & Redundant Ideal Sources**: Parallel `12 V` and `5 V` ideal sources return `.conflictingVoltageSources`; parallel identical `12 V` ideal sources return `.redundantIdealVoltageLoop`.
- **Floating / Disconnected Nodes & Cutsets**: Ungrounded isolated resistor pair returns `.floatingNode`; current source feeding an open branch returns `.openCurrentSourceCutset`.
- **Invalid Inputs**: `R <= 0`, `NaN`, `±Inf`, missing ground node, and unknown terminal IDs return explicit typed `SolverDiagnosticError` values.
- **Matrix Conditioning**: Extreme resistance ratios (`1 Ω` alongside `10^7 Ω`) verify relative pivot threshold (`1e-12`) without false singularity or overflow.

### 2.3 Randomized Generator & Determinism Tests (`SeededGeneratorTests`, `Floors/*Tests`)
- **Determinism**: Identical `(floorID, generatorVersion, seed)` across repeated calls produces equal `ChallengeInstance` graphs, targets, hints, and solutions.
- **Distinctness**: Different seeds on the same floor produce diverse valid challenges.
- **200-Seed Batch Validation per Floor (`01–10`)**:
  - Every generated circuit solves cleanly under MNA (`CircuitSolveResult.solved` or expected initial fault on `09`/`10`).
  - Expected solution lies **strictly on an available stepped slider tick / tray option** (Tuning/Repair) or parses cleanly as exact integer/terminating value (Analysis).
  - Canonical challenge (`preferCanonical: true`) matches exact hand-verified numbers in `FLOOR_SPECIFICATIONS.md`.
  - Floor 09 seeds cover all 4 fault types (`open`, `short`, `wrongResistor`, `misconfiguredSwitch`) and verify initial state fails target while repaired configs pass.
  - Floor 10 seeds verify Stage 2 tuning never invalidates Stage 1 lighting invariant and Stage 3 targets match true MNA `I_total` and `R_eq`.

### 2.4 Numerical Input Parser & Validation Policy Tests (`ValidationPolicyTests`)
- **`NumericalInputParser`**: `""`, `"-"`, `"."`, `"-."`, `"-0"`, `"004"`, `"12."`, `"3.50"`, `"-3.00"`, overflow digit caps, duplicate `.` rejection.
- **Unit-Specific Tolerances**:
  - Verify `0.00 A` target on Floor 06 accepts `0` / `-0` / `0.00` within `±0.005 A` and rejects `0.02 A`.
  - Verify high-magnitude values (`R = 45 Ω`) reject series/parallel confusion errors.
  - Verify physical equivalence acceptance on Floor 05 (`(4,2)`, `(8,4)`, `(12,6)`) and Floor 09 (`(S2=2, S3=4)` vs `(S2=4, S3=2)`).
  - Verify Analysis diagnostics NEVER contain the hidden expected value string!

### 2.5 Scoring, Progression & Session Reducer Tests (`ScoringAndProgressionTests`, `SessionReducerTests`)
- **Star Rubric Exhaustive Matrix**:
  - Standard floors (`01–09`): every combination of `attempts ∈ {1, 2, 3, 4, 5}`, `highestHintTier ∈ {0, 1, 2, 3}`, `isAssisted ∈ {false, true}`.
  - Floor 10 stage-aware rubric: every combination of `totalIncorrect ∈ {0, 1, 2, 3, 4}`, `highestHintTier ∈ {0..3}`, `isAssisted ∈ {false, true}`.
- **Non-Penalized Interactions**: Confirm slider sweeps, slot taps, reopening unlocked hint tiers, and empty/incomplete `VERIFY` presses do **not** increment `submittedAttempts`.
- **Progression Rules**: Floor 01 unlocked initially; clearing `N` unlocks `N + 1` (up to `10`); Floor 10 clears to `Workshop Complete.`; lower-star replay never downgrades `bestStars`; `floorsDiscoveredCount` matches unique completed floors.
- **Session Snapshot Fidelity**: Round-trip `Codable` encoding of `ChallengeSessionState` (including Floor 10 mid-Stage 2 state with Stage 1 locked) restores exact working state and timer seconds.

---

## 3. App Integration & UI Test Suite (`Circuit99AppTests` & `Circuit99UITests`)

### 3.1 `SwiftData` & Coordinator Integration Tests (`Circuit99AppTests`)
- **Mapper Round-Trip (`PersistenceMapperTests`)**: Lossless mapping between `Circuit99Engine` DTOs and `SchemaV1` SwiftData records.
- **Atomic Persistence & Restart Recovery (`SwiftDataIntegrationTests`)**:
  - Completing a floor saves `bestStars`, unlocks next floor, writes `ChallengeAttemptRecord`, and clears `ActiveSessionSnapshotRecord` in a single store commit.
  - Re-instantiating `ModelContainer` against an on-disk test store restores progress, attempt logs, settings, and unfinished `ActiveSessionSnapshotRecord` (including mid-Floor 10).
  - Corrupt store simulation verifies `PersistenceController` surfaces non-destructive recovery state rather than silently deleting files.
- **Navigation Debouncing (`NavigationCoordinatorTests`)**: Rapid duplicate `ascend()` or `selectFloor()` calls trigger only one transition while `isTransitioning == true`.

### 3.2 End-to-End UI & Accessibility Tests (`Circuit99UITests`)
Run on **both** `iPhone 16 Pro` and `iPhone SE (3rd generation)`:
1. **Elevator & Directory Flow**:
   - Verify `CIRCUIT`, `99`, `01 ↑`, `ASCEND`, `0 / 99 FLOORS DISCOVERED`.
   - Open Directory (`01–99`), verify tapping locked Floor `03` and future Floor `42` displays explanatory message without navigating; Settings reset clears progress only after confirmation.
2. **Floor 01 Vertical Slice End-to-End**:
   - Launch Floor 01 -> move slider -> verify live `I =` updates -> submit wrong value (`12 Ω`) -> verify amber diagnostic banner appears and input stays intact -> open `"Engineer's Notes"` and reveal Tier 1 -> slide to `4 Ω` -> verify `I = 3.00 A` -> tap `RESTORE POWER` -> verify `Cleared.` with 2 stars, `V = IR`, substitution, and `Floor 02` unlocked in Directory.
   - Exit mid-challenge to Elevator -> relaunch -> verify exact slider value, hint tier, and attempt count resumed.
3. **Analysis Keypad Flow (`Floors 02, 06, 07`)**:
   - Enter decimal and `±` negative numbers (`-3` on Floor 06), verify duplicate `.` blocked, wrong submit keeps input and hides answer, valid submit clears.
4. **Floor 09 Repair & Floor 10 Boss Flow**:
   - Floor 09: Tap `S2`, swap replacement part from tray, verify live meters update, complete via `RESTORE POWER`.
   - Floor 10: Complete Stage 1 -> verify Stage 2 activates with Stage 1 branch intact -> calibrate Stage 2 -> verify Stage 3 keypad -> complete into `Workshop Complete.` (`10 / 10 FLOORS CLEARED`).
5. **Rapid Interaction & Lifecycle**:
   - Rapid double-taps on `ASCEND`, `RESTORE POWER`, and Directory buttons cause zero duplicate pushes or crashes.
   - Background/foreground lifecycle pauses and resumes elapsed timer accurately.
6. **Accessibility & Layout Integrity**:
   - Verify `isAccessibilityElement` / `accessibilityLabel` / `accessibilityValue` on Elevator, Directory `01–99`, Schematic elements, Keypad keys, Sliders, and Hint drawer.
   - Verify touch target frames `>= 44×44 pt`.
   - Test with Reduce Motion enabled (cross-dissolve door transition) and Dynamic Type `AX2` on `iPhone SE` (zero clipped buttons or unreachable controls).

---

## 4. Visual QA Acceptance Process (Milestones 4 & 8)

At **Milestone 4** (Floor 01 gate) and **Milestone 8** (Final release):
1. Boot `iPhone 16 Pro` and `iPhone SE (3rd generation)` simulators (`iOS 18.0`).
2. Capture screenshots across key states and inspect directly alongside `Circuit99_UI_Kit/references/Circuit99-master.png` and `Circuit99_UI_Kit/screens/01`–`04.png`:
   - Elevator idle (`#181710`, serif `99`, amber `01 ↑`, brushed-brass doors, `ASCEND`)
   - Directory (`#111210`, `The Tower`, 4-column `01–99` circles, state distinction, `"THE UNKNOWN AWAITS"`)
   - Floor 01 Challenge (`#0D121C`, IEEE zigzag resistor, mint `#7CE0BA` schematic + readout, slider, `RESTORE POWER`, expanded `"Engineer's Notes"` & diagnostic state)
   - `Cleared.` (`#181710`, stars, non-mastery subtitle, formula card, `NEXT FLOOR ↑`, `REPLAY FLOOR`)
   - Milestone 8 additional captures: Floor 06 KCL (`±` keypad), Floor 09 Repair (slot tray), Floor 10 Stage 2/3, `Workshop Complete.`, and `Settings`.
3. Confirm zero text overlap, zero truncated primary buttons, crisp vector schematics, and faithful palette adherence.
