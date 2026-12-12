# Circuit 99 — Technical Architecture

> **Scope**: Architecture, module boundaries, shared contracts, MNA mathematical engine, UI rendering architecture, and SwiftData persistence for Circuit 99 V0.1.

---

## 1. Architectural Principles

1. **Two-Layer Pure Separation**: All physics, topology, generation, validation, scoring, and session state transitions live inside the pure-Swift local package `Circuit99Engine` with **zero UI, database, audio, or external package dependencies**.
2. **Single Source of Truth (`CircuitGraph`)**: Electrical connectivity and schematic geometry are derived from the exact same `CircuitGraph` model, while visual coordinates live inside `CircuitPresentation` so UI layout edits can never alter electrical nodes.
3. **Strict Swift 6 Concurrency**: `Circuit99Engine` exposes immutable `Sendable` / `Equatable` / `Codable` value types. The iOS app target isolates UI state and SwiftData access cleanly on `@MainActor`.
4. **Domain-Agnostic Shell**: The app communicates through `ChallengeEngine`, `ChallengeInstance`, and `ChallengeSessionState` so future domains (`Floors 11–99`) plug in without forcing non-DC concepts into `CircuitGraph`.

---

## 2. Repository & Package Layout

```text
circuit99/
├── .gitignore                          # iOS / Xcode / SPM / macOS ignores (Milestone 0)
├── PROJECT_HANDOFF.md                  # Preserved unmodified original approved specification
├── project.yml                         # XcodeGen source of truth
├── Circuit99.xcodeproj/                # Generated via `xcodegen generate` (never hand-edited)
├── Circuit99_UI_Kit/                   # Approved visual reference kit (never shipped in app bundle)
├── docs/                               # Persistent planning & engineering specifications
│   ├── PRODUCT.md
│   ├── DECISIONS.md
│   ├── ARCHITECTURE.md
│   ├── IMPLEMENTATION_PLAN.md
│   ├── FLOOR_SPECIFICATIONS.md
│   ├── TESTING.md
│   └── SWARM_PLAN.md
├── Packages/
│   └── Circuit99Engine/
│       ├── Package.swift               # swift-tools-version: 6.0; platforms: [.iOS(.v18), .macOS(.v15)]
│       ├── Sources/Circuit99Engine/
│       │   ├── Contracts/
│       │   │   ├── ChallengeEngine.swift
│       │   │   ├── ChallengeModels.swift
│       │   │   ├── ChallengeSession.swift
│       │   │   ├── ProgressionModels.swift
│       │   │   ├── ScoringModels.swift
│       │   │   └── ValidationModels.swift
│       │   ├── Circuit/
│       │   │   ├── CircuitComponents.swift
│       │   │   ├── CircuitGraph.swift
│       │   │   └── CircuitPresentation.swift
│       │   ├── Solver/
│       │   │   ├── CircuitSolution.swift
│       │   │   ├── DCCircuitSolver.swift
│       │   │   ├── EquivalentResistanceAnalyzer.swift
│       │   │   ├── LinearSystemSolver.swift
│       │   │   ├── MNASystemBuilder.swift
│       │   │   └── SolverDiagnostics.swift
│       │   ├── Generation/
│       │   │   ├── FloorCatalog.swift
│       │   │   ├── FloorGenerator.swift
│       │   │   ├── Formatters.swift
│       │   │   ├── NumericalInputParser.swift
│       │   │   └── SeededGenerator.swift
│       │   └── Floors/
│       │       ├── Floor01OhmsLaw.swift
│       │       ├── Floor02SeriesCircuits.swift
│       │       ├── Floor03ParallelCircuits.swift
│       │       ├── Floor04ElectricalPower.swift
│       │       ├── Floor05VoltageDivider.swift
│       │       ├── Floor06KCL.swift
│       │       ├── Floor07KVL.swift
│       │       ├── Floor08MixedCircuits.swift
│       │       ├── Floor09CircuitRepair.swift
│       │       └── Floor10RestoreWorkshop.swift
│       └── Tests/Circuit99EngineTests/
│           ├── LinearSystemSolverTests.swift
│           ├── DCCircuitSolverTests.swift
│           ├── SolverEdgeCaseTests.swift
│           ├── SeededGeneratorTests.swift
│           ├── ValidationPolicyTests.swift
│           ├── ScoringAndProgressionTests.swift
│           ├── SessionReducerTests.swift
│           └── Floors/
│               ├── Floor01Tests.swift
│               ├── Floor02To08Tests.swift
│               ├── Floor09Tests.swift
│               └── Floor10Tests.swift
└── App/
    ├── Sources/
    │   ├── App/
    │   │   ├── Circuit99App.swift
    │   │   └── RootView.swift
    │   ├── DesignSystem/
    │   │   ├── BrassSurfaceStyle.swift
    │   │   ├── PrimaryActionButtonStyle.swift
    │   │   ├── ThemeTokens.swift
    │   │   └── Typography.swift
    │   ├── Navigation/
    │   │   ├── AppRoute.swift
    │   │   └── NavigationCoordinator.swift
    │   ├── Persistence/
    │   │   ├── PersistenceController.swift
    │   │   ├── PersistenceMapper.swift
    │   │   ├── ProgressionStore.swift
    │   │   └── SchemaV1.swift
    │   ├── Services/
    │   │   ├── FeedbackService.swift
    │   │   ├── HapticService.swift
    │   │   ├── MotionPreference.swift
    │   │   └── ProceduralAudioService.swift
    │   ├── Components/
    │   │   ├── ComponentTrayView.swift
    │   │   ├── DiagnosticBannerView.swift
    │   │   ├── ElevatorDoorsView.swift
    │   │   ├── EngineersNotesDrawer.swift
    │   │   ├── FloorIndicatorView.swift
    │   │   ├── InstrumentKeypadView.swift
    │   │   ├── PrecisionSliderView.swift
    │   │   └── Schematic/
    │   │       ├── SchematicAccessibilityOverlay.swift
    │   │       ├── SchematicCanvasView.swift
    │   │       ├── SchematicSymbolRenderer.swift
    │   │       └── SignalFlowAnimator.swift
    │   └── Screens/
    │       ├── ChallengeView.swift
    │       ├── CompletionView.swift
    │       ├── DirectorySheetView.swift
    │       ├── ElevatorView.swift
    │       ├── SettingsSheetView.swift
    │       └── WorkshopCompleteView.swift
    ├── Resources/
    │   └── Assets.xcassets/
    ├── Tests/Circuit99AppTests/
    │   ├── AppSessionIntegrationTests.swift
    │   ├── NavigationCoordinatorTests.swift
    │   ├── PersistenceMapperTests.swift
    │   ├── ProgressionStoreTests.swift
    │   └── SwiftDataIntegrationTests.swift
    └── UITests/Circuit99UITests/
        ├── AccessibilityAndLayoutUITests.swift
        ├── AnalysisKeypadUITests.swift
        ├── ElevatorAndDirectoryUITests.swift
        ├── Floor01VerticalSliceUITests.swift
        ├── Floor09RepairUITests.swift
        └── Floor10WorkshopUITests.swift
```

---

## 3. `project.yml` (XcodeGen Configuration)

- **`name`**: `Circuit99`
- **`deploymentTarget`**: `iOS: "18.0"`
- **Local Package**: `Circuit99Engine` at `Packages/Circuit99Engine`
- **Build Settings**:
  - `SWIFT_VERSION: "6.0"`
  - `SWIFT_STRICT_CONCURRENCY: complete`
  - `TARGETED_DEVICE_FAMILY: "1"` (iPhone only)
  - `GENERATE_INFOPLIST_FILE: YES`
  - `INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone: UIInterfaceOrientationPortrait`
  - `INFOPLIST_KEY_UILaunchScreen_Generation: YES` (with dark `#181710` background color asset)
  - `INFOPLIST_KEY_CFBundleDisplayName: "Circuit 99"`
- **Targets**:
  1. `Circuit99` (`application`, iOS 18.0, depends on `package: Circuit99Engine`).
  2. `Circuit99AppTests` (`bundle.unit-test`, iOS 18.0, depends on `target: Circuit99` and `package: Circuit99Engine`).
  3. `Circuit99UITests` (`bundle.ui-testing`, iOS 18.0, depends on `target: Circuit99`).
- **Forbidden Imports Enforcement** (`Circuit99Engine`): Must never import `SwiftUI`, `UIKit`, `SwiftData`, `AVFoundation`, or `CoreHaptics`.

---

## 4. Shared Technical Contracts (`Circuit99Engine`)

### 4.1 `ChallengeEngine` & Domain Boundary

```swift
public protocol ChallengeEngine: Sendable {
    func floorDescriptors() -> [FloorDescriptor]
    func makeChallenge(
        floorID: Int,
        seed: UInt64?,
        preferCanonical: Bool
    ) throws -> ChallengeInstance
    func apply(
        _ interaction: ChallengeInteraction,
        to state: ChallengeWorkingState,
        in instance: ChallengeInstance
    ) -> ChallengeWorkingState
    func evaluatePreview(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengePreview
    func submit(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> SubmissionOutcome
    func revealSolutionState(
        for instance: ChallengeInstance,
        workingState: ChallengeWorkingState,
        stageIndex: Int
    ) -> ChallengeWorkingState
}
```

- `FloorDescriptor`: `floorID (1...99)`, `title`, `topic`, `mode`, `isImplementedInPrototype` (`1...10` true, `11...99` false), `engineDomain` (`.dcCircuits` vs `.futureReserved`).
- `ChallengeInstance`: immutable generated challenge containing `floorID`, `generatorVersion`, `seed: UInt64`, `isCanonical: Bool`, `difficultyClassification`, `title`, `stages: [ChallengeStage]`, `baseGraph: CircuitGraph`, `workedSolution: WorkedSolution`.

### 4.2 `CircuitGraph`, Components & Presentation Separation

```swift
public struct NodeID: Hashable, Codable, Sendable {
    public let rawValue: String
    public static let ground = NodeID(rawValue: "gnd")
}

public struct ComponentID: Hashable, Codable, Sendable {
    public let rawValue: String
}

public enum ComponentKind: Equatable, Codable, Sendable {
    case resistor(ohms: Double)
    case dcVoltageSource(volts: Double)
    case dcCurrentSource(amperes: Double)
    case idealSwitch(isClosed: Bool)
    case idealWire
}

public enum ComponentFaultState: Equatable, Codable, Sendable {
    case nominal
    case openCircuit
    case shortCircuit
}

public enum ComponentInteractionRole: Equatable, Codable, Sendable {
    case fixed
    case slider(SliderParameterSpec)
    case replaceableSlot(SlotSpec)
}

public struct CircuitComponent: Identifiable, Equatable, Codable, Sendable {
    public let id: ComponentID
    public let label: String
    public let positiveTerminal: NodeID
    public let negativeTerminal: NodeID
    public let kind: ComponentKind
    public let faultState: ComponentFaultState
    public let interactionRole: ComponentInteractionRole
}
```

- **Presentation Metadata (`CircuitPresentation`)**:
  - `nodePositions: [NodeID: SchematicPoint]` (normalized `[0, 1] × [0, 1]`)
  - `wireSegments: [WireSegment]` (orthogonal routing segments referencing `NodeID`s visually only)
  - `componentLayouts: [ComponentID: ComponentLayout]` (orientation `.horizontal` / `.vertical`, label anchor, polarity display flags, arrow overlay flags, branch group ID for Floor 10)
  - `junctionPoints: [SchematicPoint]`
  - `annotations: [SchematicAnnotation]` (e.g., `V_out`, `?` unknown badges, `+`/`-` loop labels)
  - **Invariant**: Removing or rearranging `CircuitPresentation` never alters `DCCircuitSolver` output.

### 4.3 `DCCircuitSolver`, `CircuitSolution` & Diagnostics

```swift
public struct CircuitSolution: Equatable, Sendable {
    public let nodeVoltages: [NodeID: Double]
    public let branchCurrents: [ComponentID: Double]        // Passive sign convention: + -> -
    public let componentVoltageDrops: [ComponentID: Double] // V(pos) - V(neg)
    public let componentPowers: [ComponentID: Double]       // P = V_drop * I_branch (>0 dissipated, <0 supplied)
    public let totalSuppliedPower: Double
    public let totalDissipatedPower: Double
    public let powerBalanceResidual: Double
    public let energizedComponents: Set<ComponentID>
    public let conductingComponents: Set<ComponentID>
}

public enum CircuitSolveResult: Equatable, Sendable {
    case solved(CircuitSolution)
    case openCircuit(OpenCircuitDiagnostics)
    case invalid(SolverDiagnosticError)
}
```

- `OpenCircuitDiagnostics`: retains any energized source-side node voltages, lists `openComponentIDs` and `deEnergizedComponents`, allowing Floor 09/10 and switch scenarios to show real partial voltages (e.g., `V_bus = 12.0 V`, `V_out = 0.00 V`, `I_load = 0.00 A`) rather than failing with generic errors.
- `SolverDiagnosticError`: `.nonFiniteInput`, `.nonPositiveResistance(ComponentID)`, `.missingGroundNode`, `.unknownTerminalNode(ComponentID, NodeID)`, `.conflictingVoltageSources([ComponentID])`, `.redundantIdealVoltageLoop([ComponentID])`, `.floatingNode(NodeID)`, `.openCurrentSourceCutset(ComponentID)`, `.singularMatrix(row: Int)`, `.residualTooLarge(Double)`.

### 4.4 `SeededGenerator`, Validation Policies & Numerical Parser

- **`SeededGenerator`**: Pure-Swift `SplitMix64` PRNG implementing `RandomNumberGenerator` over explicit `UInt64` state (`init(seed: UInt64)`). Zero usage of `Swift.Hasher` or `SystemRandomNumberGenerator`.
- **`NumericalInputParser`**: Pure parser converting keypad string input (`""`, `"-"`, `"-0"`, `"."`, `".5"`, `"12.50"`, `"12."`) into explicit `ParsedNumericalInput` (`.empty`, `.incomplete`, `.valid(Double)`, `.overflow`, `.invalid`).
- **`AnswerValidationPolicy`**:
  - `.physicalCondition(PhysicalValidationSpec)`: validates MNA-solved `CircuitSolution` (and optional `equivalentResistance` / `branchRequirements`) against target electrical quantities using unit-specific `ToleranceSpec`.
  - `.numericalAnswer(NumericalValidationSpec)`: validates `Double` against `expectedValue`, `unit: EngineeringUnit`, `displayPrecision`, `roundingPolicy` (`.exact` vs `.roundToPlaces(Int)`), `absoluteTolerance`, and `relativeTolerance`.

### 4.5 Session State, Reducer & Multi-Stage Challenges

```swift
public struct ChallengeSessionState: Equatable, Codable, Sendable {
    public let instance: ChallengeInstance
    public var currentStageIndex: Int
    public var workingState: ChallengeWorkingState
    public var submittedAttempts: Int
    public var stageIncorrectAttempts: Int
    public var highestHintTierRevealed: Int     // 0...3
    public var isHintDrawerOpen: Bool
    public var isAssisted: Bool
    public var activeElapsedSeconds: Double
    public var isTimerRunning: Bool
    public var lastFeedback: DiagnosticFeedback?
    public var completedStageIndices: Set<Int>
    public var earnedStars: Int?
}
```

- **Pure `ChallengeSessionReducer`**:
  - Actions: `.updateSlider`, `.selectSlot`, `.assignPart`, `.keypadPress`, `.toggleHintDrawer`, `.revealNextHint`, `.submit`, `.applyAssistedSolution`, `.tick(TimeInterval)`, `.pauseTimer`, `.resumeTimer`, `.advanceStage`, `.restart(newSeed: UInt64)`.
  - Guarantees:
    - Slider drags, tray previews, keypad typing, and reopening already-revealed hints **never** increment `submittedAttempts`.
    - Empty/incomplete keypad input on `VERIFY` returns a helpful formatting prompt **without** incrementing `submittedAttempts`.
    - Submitting a valid stage on Floor 10 locks that stage's repaired/calibrated components into `workingState.lockedOverrides` before advancing to `currentStageIndex + 1`.

### 4.6 Scoring, Progression & Persistence Mapping

- **`StarScoringEngine`**:
  - Standard Floors (`01–09`):
    1. If `submittedAttempts >= 4 || highestHintTier >= 3 || isAssisted` -> **1 Star**
    2. Else if `submittedAttempts == 1 && highestHintTier == 0 && !isAssisted` -> **3 Stars**
    3. Else -> **2 Stars**
  - Multi-Stage Boss (`Floor 10`):
    1. If `totalIncorrectSubmissions >= 3 || highestHintTier >= 3 || isAssisted` -> **1 Star**
    2. Else if `totalIncorrectSubmissions == 0 && highestHintTier == 0 && !isAssisted` -> **3 Stars**
    3. Else -> **2 Stars**
- **`ProgressionState` & `ProgressionReducer`**:
  - Manages floors `01...99`: Floor 01 unlocked at start; clearing Floor `N` (`N < 10`) unlocks `N + 1`; clearing Floor 10 sets `isWorkshopCompleted = true`; `bestStars[floorID] = max(existing, earned)`.
  - `floorsDiscoveredCount`: count of distinct cleared floors (`0...10` in V0.1, displayed as `"X / 99 FLOORS DISCOVERED"`).
- **`NavigationCoordinator` (`@MainActor @Observable`)**:
  - `enum AppRoute: Equatable`: `.elevator`, `.challenge(floorID: Int)`, `.completion(CompletionSummary)`, `.workshopComplete(WorkshopSummary)`
  - `enum ActiveModal: Identifiable`: `.directory`, `.settings`
  - `enum ElevatorDoorState`: `.closed`, `.opening`, `.open`
  - Guarded by `isTransitioning: Bool` so rapid double-taps on `ASCEND`, Directory cells, or `NEXT FLOOR` cannot dispatch duplicate transitions.

---

## 5. Mathematical Implementation: DC Modified Nodal Analysis (MNA)

### 5.1 Node & Unknown Indexing
- Ground node `NodeID.ground` has fixed reference potential $v_{\text{gnd}} = 0\text{ V}$ and gets no matrix row/column.
- Non-ground nodes receive contiguous indices $0 \dots N-1$.
- Active voltage-defined elements (ideal DC voltage sources, nominal closed switches, ideal wires, and shorted resistors/switches — excluding open faults and open switches) receive auxiliary branch-current indices $0 \dots M-1$, occupying matrix indices $N \dots N+M-1$.
- Total linear system: $(N+M) \times (N+M)$ matrix $A x = z$.

### 5.2 Sign Conventions
Every component has ordered terminals (`positiveTerminal` $a$, `negativeTerminal` $b$):
- **Voltage drop**: $V_c = v_a - v_b$.
- **Passive sign convention for branch current $I_c$**: current is positive when flowing from $a \to b$ through the component.
  - Resistor: $I_R = (v_a - v_b)/R$.
  - Voltage source (`+` at $a$, `-` at $b$): enforces $v_a - v_b = V_s$; auxiliary current $j_k$ is current entering `+` ($a$) and leaving `-` ($b$). Thus a source *delivering* $3\text{ A}$ out of `+` has $j_k = -3\text{ A}$ (and helper `deliveredCurrent = -j_k = +3 A`).
  - Current source ($a \to b$): injects $+I_s$ out of $a$ into $b$ (so passive current entering $a$ leaving $b$ is $+I_s$).
- **Component Power**: $P_c = (v_a - v_b) \cdot I_c$.
  - $P_c > 0$: component dissipates/absorbs power (resistors).
  - $P_c < 0$: component supplies power (sources).
  - Exact Tellegen's theorem invariant: $\sum_c P_c = 0$, verified on every solved circuit!

### 5.3 Stamping Rules
- **Resistor** ($g = 1 / R$):
  - $A[a,a] \mathrel{+}= g$, $A[b,b] \mathrel{+}= g$, $A[a,b] \mathrel{-}= g$, $A[b,a] \mathrel{-}= g$ (omitting indices for `ground`).
- **Voltage Source / Closed Switch ($V_s = 0$)** at index $m = N+k$:
  - $A[a,m] \mathrel{+}= 1$, $A[m,a] \mathrel{+}= 1$; $A[b,m] \mathrel{-}= 1$, $A[m,b] \mathrel{-}= 1$; $z[m] = V_s$.
- **Current Source ($I_s$ from $a \to b$)**:
  - $z[a] \mathrel{-}= I_s$; $z[b] \mathrel{+}= I_s$.

### 5.4 Pre-Checks, Gaussian Elimination & Edge Cases
1. **Input Sanity**: Reject non-finite values (`NaN`, `±Inf`), non-positive resistance (`R <= 0` unless faulted open/short), missing ground node, or unknown terminal references.
2. **Ideal Voltage Source / Short Loop Detection**: Traverse the subgraph of voltage-defined branches (`voltageSource`, closed switch, wire, shorted element). If a cycle exists:
   - If loop voltage sum $|\sum \pm V_s| > 10^{-9}\text{ V}$ -> `.invalid(.conflictingVoltageSources)`.
   - Otherwise (parallel identical voltage sources / redundant closed loop) -> `.invalid(.redundantIdealVoltageLoop)`.
3. **Connectivity & Open-Circuit Differentiation**:
   - Traverse conducting components (all nominal non-open resistors, voltage sources, closed switches, shorted parts) starting from `ground`.
   - Any node unreachable from `ground` that has **active** conducting elements or non-zero current sources connected to it is `.invalid(.floatingNode)` or `.invalid(.openCurrentSourceCutset)`.
   - Any active current source whose positive or negative node has zero conducting path to `ground` (current pushed into an open cutset) is `.invalid(.openCurrentSourceCutset)`.
   - Nodes isolated strictly behind open switches / open-circuit faults with zero ungrounded current sources are cleanly tracked as **de-energized**; if the main circuit solves cleanly (`nodeVoltages` finite), open branches report `I = 0 A` and `energized = false`, or return `.openCircuit(OpenCircuitDiagnostics)` when the entire load path is interrupted!
4. **Gaussian Elimination with Partial Pivoting**:
   - Dense row-major `Double` buffer for $(N+M) \le 64$.
   - Partial pivoting selects row $p \ge k$ maximizing $|A[p, k]|$.
   - Relative singularity check: $|A[p, k]| \le 10^{-12} \cdot \max(1.0, \|A\|_\infty)$ -> `.invalid(.singularMatrix(row: k))`.
   - Back-substitution + residual validation $\|Ax - z\|_\infty \le 10^{-8} \cdot (\|A\|_\infty \|x\|_\infty + \|z\|_\infty + 1)$.

### 5.5 Equivalent Resistance ($R_{\text{eq}}$) Algorithm
1. Clone graph; replace independent voltage sources with `0 V` shorts and remove independent current sources.
2. Check if `nodeA` and `nodeB` are shorted together (`0 V` path) -> return `0.0 Ω`.
3. Find conducting connected component of `{nodeA, nodeB}`; if disconnected -> return `.openCircuit` ($R_{\text{eq}} = \infty$).
4. Set `nodeB` as temporary reference ground, attach $+1.0\text{ A}$ test current source from `nodeB` into `nodeA`, solve MNA on that connected component -> $R_{\text{eq}} = v(\text{nodeA}) / 1.0\text{ A}$.

---

## 6. Visual System & Native SwiftUI Rendering

### 6.1 Design Tokens (`ThemeTokens.swift`)
Exact hex tokens from `Circuit99_UI_Kit/design-tokens.json`:
- `elevatorBackground`: `#181710`
- `gameplayBackground`: `#0D121C`
- `directoryBackground`: `#111210`
- `brass`: `#D2B477`
- `mutedBrass`: `#A28C61`
- `cream`: `#F1E3C3`
- `secondaryText`: `#9B9D98`
- `signal`: `#7CE0BA`
- `displayAmber`: `#FFB454`
- `inactiveComponent`: `#303630`

### 6.2 Typography (`Typography.swift`)
- **Display Serif**: `Font.system(size: ..., design: .serif)` (`99`, `The Tower`, `Cleared.`, `Workshop Complete.`, equations) scaled via `@ScaledMetric`.
- **Tracked Sans-Serif**: `Font.system(size: ..., weight: .semibold, design: .default)` + `.tracking(2.0...4.0)` (`CIRCUIT`, `FLOOR DIRECTORY`, `ASCEND`, topic titles, action buttons).
- **Monospaced Readouts**: `Font.system(size: ..., design: .monospaced).monospacedDigit()` (`01 ↑`, `00:24`, `I = 3.00 A`, floor grid numerals `01`–`99`, keypad display).

### 6.3 Vector Schematic Rendering (`SchematicCanvasView`)
- Uses `Canvas` + `Path` projected into a centered aspect-locked layout box derived from `CircuitPresentation` normalized `[0, 1]` coordinates.
- Draws:
  - Orthogonal bus/wire paths (`2.25 pt`, rounded joins/caps), energized in `#7CE0BA` (with subtle `TimelineView` current pulse dashes when active and Reduce Motion is off) and de-energized in `#303630` (or clean `#9B9D98`/`#D2B477`-accented crisp slate on hidden-unknown Analysis challenges before submit).
  - **IEEE 6-peak zigzag resistors**, **DC source plates** (long `+` plate, shorter thicker `-` plate), **current-source circle + vector arrow**, **hinged switches**, **solder junction dots**, **polarity `+ / -` markers**, and **`?` target badges**.
- Interactive tap-to-select slots (Floors 09 & 10) overlay `>= 44×44 pt` transparent `Button` hit targets aligned to `componentLayouts` coordinates, rendering a `#D2B477` brass selection frame + VoiceOver description.

### 6.4 Adaptive Layout Strategy (`iPhone SE` vs. `iPhone 16 Pro`)
- Compact `375×667 pt` viewports (`iPhone SE 3rd gen`) vs. standard `402×874 pt` (`iPhone 16 Pro`):
  - **Elevator**: Uses flexible `Spacer(minLength: 8)` and proportional door frame (`aspectRatio(0.95, contentMode: .fit)` with `maxWidth` cap) so `CIRCUIT / 99 / 01 ↑ / Doors / ASCEND / Counter` never clips on `667 pt` height.
  - **Challenge**: Top utility bar and primary submit button (`RESTORE POWER` / `VERIFY` / `ENERGIZE`, `52–56 pt` height) remain cleanly anchored; central content (`Title + Instruction + Schematic + Readout + Diagnostic/Hint Drawer + Control Dock`) scales compactly and switches cleanly into a restrained vertical `ScrollView` whenever Dynamic Type or an expanded `"Engineer's Notes"` drawer would compress the schematic below `155 pt`.

---

## 7. Persistence Architecture (`SwiftData`)

- **Versioned Schema (`SchemaV1`)**:
  1. `FloorProgressRecord`: `floorID` (unique), `isUnlocked`, `isCompleted`, `bestStars`, `attemptCount`, `firstCompletedAt`, `lastPlayedAt`.
  2. `ChallengeAttemptRecord`: `id`, `floorID`, `seed`, `generatorVersion`, `submittedAttempts`, `highestHintTier`, `isAssisted`, `activeElapsedSeconds`, `earnedStars`, `completedAt`.
  3. `ActiveSessionSnapshotRecord`: `floorID` (unique), `seed`, `generatorVersion`, `isCanonical`, `currentStageIndex`, `numericalInput`, `encodedComponentOverrides`, `submittedAttempts`, `stageIncorrectAttempts`, `highestHintTier`, `isAssisted`, `activeElapsedSeconds`, `stageCompletionFlagsData`, `updatedAt`.
  4. `PlayerSettingsRecord`: `id` (unique `"default"`), `soundEnabled`, `hapticsEnabled`, `showTimer`, `reduceMotionOverride`, `updatedAt`.
- **Consistency Guarantees**:
  - Floor completion saves `FloorProgressRecord`, unlocks `floorID + 1` (up to 10), inserts `ChallengeAttemptRecord`, and deletes `ActiveSessionSnapshotRecord` in **one atomic `context.save()`** before presenting `Cleared.` or `Workshop Complete.`.
  - If `ModelContainer` fails to open, **never delete the store automatically**; present a non-destructive recovery modal offering Retry, Temporary Read-Only Session, or Explicit User Reset.
