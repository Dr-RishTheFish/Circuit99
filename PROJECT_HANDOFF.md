# CIRCUIT 99 — Portable Project Handoff (Post-`/grill-me`)

> **Instructions for the receiving agent session**
> 1. **Do NOT begin implementation immediately.**
> 2. **Run Mandatory Workspace Verification first** (Section 15) inside `/Users/rishthefish/Downloads/Circuit99` and confirm every file in `Circuit99_UI_Kit/` (including `references/`) is accessible and inspected.
> 3. After workspace verification passes, enter **`/plan`** using this handoff as the authoritative specification.

---

## 1. Product Vision & Core Philosophy

**Circuit 99** is a minimalist, portrait-first native iPhone engineering puzzle game set inside a mysterious 99-floor tower. Players enter a brushed-brass Art Deco elevator and ascend by solving short, interactive engineering challenges that progress from electrical fundamentals to undergraduate/introductory graduate electrical and computer engineering concepts.

- **Central Philosophy**: *"The problems get more complicated as you ascend. The UI never does."*
- **Positioning**: Must feel like operating a luxury Art Deco / scientific precision instrument—never an academic homework portal, multiple-choice quiz app, or generic dashboard.
- **Learning Ethos**: Understanding matters more than speed. Experimentation is encouraged, never penalized. Timers never cause failure.

---

## 2. Approved Prototype Scope (Version 0.1)

- **Playable Content**: **Floors 01–10** fully playable, with canonical first-clear experiences and deterministic seeded parameter variations on replay.
- **Directory Scope**: **Floors 01–99** visible in the 4-column Floor Directory (`01–10` playable/unlockable; `11–99` clearly marked locked/future expansion).
- **Target Duration**: Early challenges take ~30 seconds to 2 minutes.
- **Core Screens**:
  1. **The Elevator** (Root screen)
  2. **The Tower / Floor Directory** (Modal sheet)
  3. **Engineering Challenge** (Shared reusable gameplay screen)
  4. **Floor Completion (`Cleared.`)** & **Floor 10 Finale (`Workshop Complete.`)**
  5. **Settings** (Restrained modal sheet)
- **Explicitly Out of Scope in V0.1** (must not be implemented, mocked, or exposed as empty tabs/placeholders):
  - Authentication, accounts, user profiles, engineering ranks, achievements.
  - Cloud databases, sync, subscriptions, payments, multiplayer.
  - Daily Circuit live feature, global/weekly/friends/university leaderboards.
  - AI/LLM runtime hints, explanations, or answer validation.
  - Arbitrary drag-and-drop wiring or unrestricted circuit-builder sandbox.
  - AC phasor, transient ODE, op-amp, digital logic, or CPU simulation engines.
  - Google Stitch (confirmed unused; supplied UI kit is the sole visual authority).

---

## 3. UI Kit Paths, Reference Precedence & Approved Design System

- **Target Workspace**: `/Users/rishthefish/Downloads/Circuit99`
- **Approved UI Kit**: `/Users/rishthefish/Downloads/Circuit99/Circuit99_UI_Kit`
  *(Note: ignore any duplicate `Circuit99_UI_Kit` copy outside `/Users/rishthefish/Downloads/Circuit99`.)*
- **Verified Kit Files**:
  - `Circuit99_UI_Kit/START_HERE.md`
  - `Circuit99_UI_Kit/DESIGN.md`
  - `Circuit99_UI_Kit/design-tokens.json`
  - `Circuit99_UI_Kit/references/Circuit99-master.png` *(plus 4 cropped screen PNGs and 2 secondary legacy style references inside `references/` — inspect full `references/` listing during workspace verification).*
- **Precedence Rules**:
  1. `Circuit99-master.png` + `DESIGN.md` + `design-tokens.json` are the approved visual source of truth.
  2. `DESIGN.md` overrides specific sample text in `Circuit99-master.png`:
     - **Never claim mastery** from completing a single challenge or even all 10 floors (do **not** use `"OHM'S LAW MASTERED"`).
     - **Floor 10** transitions to a **`Workshop Complete.`** finale rather than unavailable Floor 11.
     - **Challenge screen** supports progressive hints, numeric keypad entry (not only sliders), and unlimited retries.
  3. Build pure native SwiftUI + vector `Canvas`/`Path` schematics — **never** embed screenshot backgrounds or rasterized UI text.

### Color Palette (`design-tokens.json`)
- **Elevator background**: `#181710`
- **Gameplay background**: `#0D121C`
- **Directory background**: `#111210`
- **Primary brass gold**: `#D2B477`
- **Muted brass**: `#A28C61`
- **Primary cream text**: `#F1E3C3`
- **Secondary text**: `#9B9D98`
- **Active electrical signal (mint green)**: `#7CE0BA`
- **Digital display amber**: `#FFB454`
- **Inactive components**: `#303630`

### Typography & Layout Tokens
- **Display headings** (`99`, `The Tower`, `Cleared.`, equations): System **Serif** (`Font.Design.serif`).
- **Uppercase labels & section titles** (`CIRCUIT`, `FLOOR DIRECTORY`, `ASCEND`, floor topics): System **Sans-Serif** with generous letter tracking.
- **Numerical values, floor numbers (`01`–`99`), timers, readouts**: System **Monospaced** (`monospacedDigit()` to prevent jitter).
- **Spacing scale**: `8 / 12 / 16 / 24 / 32 pt`
- **Suggested outer padding**: `24 pt`
- **Suggested primary button height**: `56 pt`
- **Suggested corner radius**: `12 pt` (`Circle` for Directory floor buttons)
- **Minimum touch target**: `44 × 44 pt`
- **Schematic symbols**: **IEEE-style zigzag resistors**, ideal DC source symbols, accurate junctions, consistent current-direction arrows and voltage polarity markers.
- **Aesthetic guardrails**: Portrait-first iPhone, native safe areas, generous negative space, thin hairline borders, subtle metallic brush shading on elevator doors only, restrained warning states (amber), zero cartoon mascots, zero glassmorphism, zero excessive neon glow, zero generic card-dashboard clutter.

---

## 4. Finalized `/grill-me` Decisions (1–9)

### Decision 1 — Core Gameplay Loop (Hybrid Per-Floor Mode)
- **Tuning & Repair Floors (`01`, `04`, `05`, `09`, `10`)**:
  - Show live voltage, current, resistance, and power readouts where appropriate.
  - Animate mint-green `#7CE0BA` electrical signals immediately when components/sliders change.
  - Provide subtle haptic feedback on adjustments.
  - Require explicit **`ENERGIZE`** or **`RESTORE POWER`** submission to validate and complete.
  - Never penalize experimentation or slider exploration.
- **Analysis Floors (`02`, `03`, `06`, `07`, `08`)**:
  - Hide the specific unknown quantity being asked even though the solver computes the full circuit internally.
  - Present all required circuit parameters clearly on the schematic.
  - Accept numerical answer entry via the custom instrument keypad.
  - Reveal actual simulated/calculated circuit behavior upon submission with constructive feedback and unlimited retries.
- **Future Mode Readiness**: Architecture must support future independent calculation variants (hidden live readouts) for tuning floors without adding multi-mode UI complexity in V0.1.

### Decision 2 — Input Mechanics, Controls & Adaptive Layout
- **Custom Native SwiftUI Instrument Keypad** (for numerical entry):
  - Digits `0–9`, decimal point `.`, `±` sign toggle, backspace, clear.
  - Prominent monospaced amber numerical readout with fixed engineering unit displayed beside the value (no unit-conversion selector clutter in V0.1).
  - Safe edge-case handling: empty input, duplicate decimal points, `-0`, invalid characters, precision limits.
  - Extensible internally for future SI prefixes and scientific notation (do not expose a complex scientific calculator in V0.1).
  - Subtle tactile haptics, accessible touch targets (`>= 44 pt`), VoiceOver labels.
- **Two Reusable Schematic Control Primitives**:
  1. **Stepped precision sliders** with discrete increments guaranteed to reach generated solutions.
  2. **Tap-to-select schematic component slots** paired with a **minimal component selection tray**. Selecting a slot highlights it in brass (`#D2B477`); adjusting immediately updates both schematic and simulation.
  - No arbitrary drag-and-drop wiring in V0.1.
- **Adaptive Compact Layout (including `iPhone SE`)**:
  - Schematic remains the unobstructed visual hero.
  - Never shrink text or interactive controls below accessible sizes (`>= 44 pt` targets, Dynamic Type respected).
  - Use an expandable control dock or restrained vertical scrolling on compact heights if needed; keep primary action accessible.
  - Never communicate state by color alone — pair with explicit icons/text and full VoiceOver/Dynamic Type/Reduce Motion support.

### Decision 3 — Unified DC Circuit Engine & Domain-Agnostic Boundary
- **Single Pure-Swift DC MNA Solver** inside `Circuit99Engine`:
  - Modified Nodal Analysis using **Gaussian elimination with partial pivoting** and explicit numerical tolerances.
  - Supports: nodes and electrical connections, ideal DC voltage & current sources, resistors, switches, open-circuit and short-circuit fault states, voltage/current probes, component IDs, normalized schematic coordinates, and explicit current directions & voltage polarity conventions.
  - Computes: node voltages, branch currents, component voltage drops, component power, equivalent resistance (via terminal/test-source analysis), circuit validity, and fault states.
- **Single Source of Truth (`CircuitGraph`)**:
  - `CircuitGraph` drives both MNA simulation and the normalized-coordinate `Canvas`/`Path` schematic renderer. Never maintain independent electrical constants in UI views.
  - Separate presentation metadata from electrical topology so layout coordinates cannot accidentally alter electrical connectivity.
- **Numerical Reliability & Fault Detection**:
  - Explicitly detect and handle: singular matrices, floating nodes, disconnected branches, open switches, shorted components, conflicting ideal voltage sources, invalid component values (`<= 0` where invalid), and non-finite (`NaN`/`Inf`) results.
  - Distinguish **valid open-circuit conditions** (e.g., Floor 09 fault or open switch) from **mathematically unsolvable/inconsistent configurations**; never silently return garbage values.
- **Domain-Agnostic `ChallengeEngine` Interface**:
  - Wrap `DCCircuitSolver` behind `ChallengeEngine` so future non-DC modules (op-amps, AC/transient, digital/sequential logic, CPU pipelines, embedded systems, DSP, differential equations, Laplace, control systems) plug into the shared UI shell cleanly without forcing non-circuit concepts (e.g., CPU pipelines) into `CircuitGraph`.

### Decision 4 — Procedural Generation, Canonical First-Clear & Validation Tolerances
- **Canonical First-Clear Challenge per Floor**:
  - Every floor has a deterministic, hand-verified canonical first-clear puzzle (e.g., Floor 01: `12 V` ideal source, `3 A` target, `4 Ω` solution) with clean values, predictable hints, and smooth difficulty ramp.
- **Deterministic Seeded Replayability**:
  - Implement an explicit pure-Swift `SeededGenerator` using **`UInt64` seeds** (never `Swift.Hasher` or `SystemRandomNumberGenerator`).
  - `(floorID, generatorVersion, seed)` must produce byte/value-identical challenges across runs and devices (ready for future Daily Circuit sharing).
  - Every generated challenge retains its `seed`, `generatorVersion`, `floorID`, `challengeType`, and `difficultyClassification`.
- **Constructive Generation**:
  - Construct valid problems and clean solutions backward (integers, simple fractions, exact terminating decimals, realistic part values, reachable slider increments/tray options) rather than blind random parameter sampling.
- **Physical Equivalence Validation**:
  - Tuning/repair floors validate the solved MNA circuit state against stated requirements—accepting *any* physically valid configuration (e.g., multiple valid resistor pairs achieving a voltage divider ratio).
- **Challenge-Specific Numerical Validation Policies**:
  - Separate internal **solver numerical tolerances** from **player answer acceptance policies**.
  - Do **not** apply a universal `0.02` minimum floor across all units (which could accept wildly wrong small currents/voltages).
  - Define per-challenge validation rules specifying: expected unit, display precision, rounding policy (with explicit rounding instructions shown when applicable), absolute tolerance, relative tolerance, or exact discrete matching, with proper absolute tolerances near `0`.

### Decision 5 — Progressive Hints (`Engineer's Notes`), Diagnostics & Worked Solutions
- **`"Engineer's Notes"` Hint Drawer**:
  - Hidden by default; opened via discreet `HINT` button; never auto-opens on mistakes.
  - Dark graphite drawer, muted brass border, cream text, subtle tier progress dots, restrained open/close motion, adaptive layout preserving schematic visibility.
  - **Three Progressive Tiers**:
    - **Tier 1 — Intuition**: Conceptual physical relationship (no equations unless strictly needed).
    - **Tier 2 — Method**: Governing equation/principle and relevant quantities without solving.
    - **Tier 3 — Guided Step**: Substitutes the challenge's actual seeded parameters into the equation/method, stopping short of revealing the final numerical answer.
  - Reopening unlocked tiers does not increment usage; track **highest hint tier revealed**.
- **Contextual Incorrect-Answer Feedback**:
  - Preserve player's current numerical input, component selection, and circuit configuration.
  - Display restrained amber feedback + subtle haptic + clear diagnostic message derived from the real mathematical model (never `"Wrong"` / `"Try again"`, never infer false reasoning from a bare number, never disclose the hidden unknown answer on analysis floors):
    - Tuning examples: `"Measured 2.00 A. Target is 3.00 A."`, `"Output voltage is below the required level."`, `"The load remains disconnected from the source."`
    - Analysis examples: `"Your current value leaves the junction unbalanced."`, `"The signed voltage drops do not sum to zero."`
  - Unlimited retries; zero lives, zero lockouts, zero forced restarts.
  - After repeated failed attempts, offer optional full-solution assistance; revealing full solution marks completion **`assisted`** while still letting the player complete and advance.
- **Worked Solutions (Completion Screen)**:
  - Display: `"Cleared."`, earned stars, governing formula, actual seeded parameter substitution, correct result with units, brief explanation of meaning (plus optional expandable detailed worked solution if multi-step), `NEXT FLOOR`, `REPLAY FLOOR`.
  - All hint/diagnostic/worked-solution copy is deterministically generated from actual challenge parameters via Swift templates.

### Decision 6 — Scoring, Sequential Progression & Telemetry
- **Time-Free Independence Star Rubric** (evaluate strictly in order to avoid overlap):
  1. **1 Star**: `>= 4` submitted attempts across challenge **OR** Tier 3 hint revealed **OR** completed with full-solution assistance.
  2. **3 Stars**: Solved on `1st` submitted attempt **AND** `0` hints revealed **AND** unassisted.
  3. **2 Stars**: Solved within `<= 3` submitted attempts **AND** highest hint `<= Tier 2` **AND** unassisted (when not 3 stars).
- **Non-Penalized Exploration**:
  - Moving sliders, changing values, swapping components, observing live meters, reopening already-unlocked hints, or submitting empty/invalid inputs **never** count as submitted attempts. Only valid `ENERGIZE` / `VERIFY` / `RESTORE POWER` actions count.
  - Avoid negative language for 1-star completions.
- **Active Time Tracking**:
  - Optional unobtrusive timer (hideable in Settings), paused on app backgrounding or challenge pause. Never reduces stars or prevents advancement.
- **Tower Progression & Directory States**:
  - Floor 01 starts unlocked; clearing a floor with `>= 1` star (even assisted) unlocks the next implemented floor (`01 → 10`).
  - Directory clearly distinguishes 4 states (by icon/label/VoiceOver + color):
    - **Completed**: Cleared with best recorded star rating; freely replayable.
    - **Current**: Next uncompleted floor (`ASCEND` target).
    - **Locked**: Floors `<= 10` awaiting prior floor completion.
    - **Future Unavailable**: Floors `11–99`.
  - Replaying preserves `max(bestStars)` (a lower replay score never downgrades saved progress) while logging lightweight versionable attempt records (`floorID`, `seed`, `generatorVersion`, `submittedAttempts`, `highestHintTier`, `isAssisted`, `activeElapsedTime`, `earnedStars`, `completionDate`).
- **Floor 10 Finale (`Workshop Complete.`)**:
  - Triggered upon clearing Floor 10; celebrates completing the first section with `10 floors cleared`, `total best stars / 30`, and concise summary of concepts encountered, with actions to return to Elevator/Directory or replay floors. Never navigates to Floor 11; never claims topic/EE mastery. After completion, Elevator's primary action routes cleanly to completed challenges / Directory.

### Decision 7 — Navigation Architecture & Elevator Transitions
- **Centralized State-Driven Navigation Coordinator**:
  - Explicitly represents: `Elevator`, `Directory`, `Settings`, `ActiveChallenge`, `FloorCompletion`, `WorkshopComplete`.
  - Prevents duplicate transitions or invalid progression on rapid button taps.
  - Future root extensions (Daily Circuit, Rankings, Profile) accommodated structurally without placeholder tabs or dead UI in V0.1.
- **Root Elevator Screen**:
  - Matches `Circuit99-master.png` centerpiece + discreet `44×44 pt` muted-brass top-left **Tower Directory** and top-right **Settings** triggers. No persistent tab bar.
  - Tapping `ASCEND` (or an available floor in Directory) updates indicator, plays subtle mechanical feedback, slides brushed-brass doors apart cleanly into the challenge (debounced against rapid double-taps; cross-dissolves/instant change when Reduce Motion is enabled).
- **Directory & Settings Modals**:
  - Dark-themed sheets (`#111210` / `#181710`), explicit close controls. Directory scrolls automatically toward current floor; tapping locked floors explains prerequisite; tapping `11–99` explains future expansion.
  - Settings includes only: Sound Effects toggle, Haptics toggle, Timer Visibility toggle, Reduced Motion preference (always respecting system Accessibility setting), Reset Local Progress (with explicit destructive confirmation), and App Version.
- **Challenge Persistence & Consecutive Flow**:
  - Discreet `ELEVATOR` / back control saves unfinished `ActiveSessionSnapshot` (`seed`, `numericalInput`, `componentConfig`, `submittedAttempts`, `highestHintTier`, `activeElapsedTime`, plus stage data for Floor 10) so returning resumes the exact puzzle.
  - Provide an explicit Restart action (generates fresh attempt without affecting prior completion/best stars).
  - Save completion before showing `Cleared.`; `NEXT FLOOR` moves directly to the next floor using a shorter thematic transition (reserving full elevator-door opening for Elevator/Directory launches).

### Decision 8 — Floor 09 (`Circuit Repair`) & Floor 10 (`Restore the Workshop`) Mechanics
- **Floor 09 (`Circuit Repair`)**:
  - Fault scenarios include open-circuit component, shorted component, wrong resistor value, or misconfigured switch.
  - Do **not** highlight the fault automatically; let players diagnose from live measurements and hints.
  - Player taps eligible schematic component slots (brass highlight) → selects replacement from minimal tray → sees immediate MNA simulation update → confirms via `RESTORE POWER`.
  - Validated against full stated electrical requirements (not a hidden canonical part ID).
- **Floor 10 (`Restore the Workshop`) — Reusable Multi-Stage Boss Pattern**:
  - One persistent multi-branch Workshop `CircuitGraph` and schematic across **3 sequential stages** inside the shared Challenge screen:
    - **Stage 1 — Repair the lighting branch** (fault diagnosis/replacement from Floor 09).
    - **Stage 2 — Calibrate the control branch** (tune divider/resistor for target voltage/power).
    - **Stage 3 — Verify the complete workshop** (analytical calculation/verification of total bus current, equivalent resistance, or system metric with queried quantity hidden until submit).
  - UI per stage keeps strict minimalism: discreet 3-stage progress indicator, 1 short objective, persistent schematic (completed branches remain lit in `#7CE0BA`), 1 active control dock, 1 primary button. Never show all controls at once.
  - Stage transitions lock or preserve prior repaired branch guarantees cleanly (with explicit recovery if earlier invariant could break, and final validation verifying all system requirements).
  - **Stage-Aware Floor 10 Scoring**:
    - `3 Stars`: `1st` valid submission on *every* stage AND `0` hints AND unassisted.
    - `2 Stars`: All stages cleared with `<= 2` incorrect submissions across the entire challenge AND hint `<= Tier 2` AND unassisted (when not 3 stars).
    - `1 Star`: `>= 3` incorrect submissions across challenge OR Tier 3 hint OR assisted.
  - Full multi-stage session persisted in `ActiveSessionSnapshot`. Reusable multi-stage engine design for future tower bosses.

### Decision 9 — Native iOS Stack, Persistence, Audio/Haptics & Build Order
- **Environment & Project Tooling**:
  - Minimum deployment target: **`iOS 18.0`** (matches available Simulator runtime on Xcode 27.2 / Swift 6.4.2).
  - **`XcodeGen`** (`project.yml`) as project config source of truth; do not hand-edit generated `.xcodeproj` when belonging in `project.yml`.
- **Two-Layer Package Architecture**:
  - **`Circuit99Engine` (Local Pure-Swift SPM Package, zero external dependencies)**:
    - `ChallengeEngine`, `CircuitGraph` & component models, DC MNA solver, measurements, `SeededGenerator`, constructive generators, tolerance validators, floor definitions, hint/worked-solution generators, session state/reducers, multi-stage logic, star scoring, progression rules.
    - **Forbidden imports inside `Circuit99Engine`**: `SwiftUI`, `UIKit`, `SwiftData`, `AVFoundation`, `CoreHaptics`.
    - Tested directly via `swift test`.
  - **iOS SwiftUI App Target**:
    - Navigation coordinator, design tokens & typography, elevator doors & animations, `Canvas` schematic renderer, instrument keypad, precision slider, part tray, `Engineer's Notes` drawer, Completion & Workshop Complete views, `SwiftData` persistence mapper, Accessibility, `AVAudioEngine` / `CoreHaptics` services.
    - Consumes validated engine state; never recalculates circuit answers in UI.
- **Persistence (`SwiftData`)**:
  - Versioned models separated from pure engine structs via lightweight mappers:
    - `FloorProgressRecord`
    - `ChallengeAttemptRecord`
    - `ActiveSessionSnapshot`
    - `PlayerSettings`
  - Persist across restarts/backgrounding; never silently wipe user progress if persistence init fails (surface graceful recovery/warning).
- **Audio & Haptics**:
  - Non-blocking isolated services using `CoreHaptics` / `sensoryFeedback` + lightweight procedural `AVAudioEngine` industrial soundscape (relay click, door glide, dial detents, part click, energization, subtle fault alert, completion chime).
  - Honor user settings, accessibility settings, audio interruptions, and Simulator/device capability fallbacks.
  - Essential haptics/feedback in the vertical slice; richer procedural audio polish after Floor 01 slice stabilizes.

---

## 5. Playable Floor Specifications (Floors 01–10)

| Floor | Topic | Mode | Primary Interaction | Canonical First-Clear / Notes |
|---|---|---|---|---|
| **01** | Ohm's Law | Tuning (Live) | Stepped precision slider + `RESTORE POWER` | `12 V` ideal source, target `3 A`, answer `4 Ω`. |
| **02** | Series Circuits | Analysis (Hidden unknown) | Instrument keypad (`Ω`) + `VERIFY` | Two series resistors, calculate equivalent resistance $R_{\text{eq}}$. |
| **03** | Parallel Circuits | Analysis (Hidden unknown) | Instrument keypad (`Ω`) + `VERIFY` | Two parallel branches, calculate $R_{\text{eq}}$ (clean fractions/integers). |
| **04** | Electrical Power | Tuning (Live) | Slider / discrete resistor selection + `ENERGIZE` | Configure resistance to deliver target power $P$ to load. |
| **05** | Voltage Divider | Tuning (Live) | Adjustable resistor(s) + `ENERGIZE` | Unloaded divider; accept any physically valid ratio meeting target $V_{\text{out}}$. |
| **06** | Kirchhoff's Current Law | Analysis (Hidden unknown) | Instrument keypad with `±` (`A`) + `VERIFY` | Junction with labeled signed current arrows; calculate missing current. |
| **07** | Kirchhoff's Voltage Law | Analysis (Hidden unknown) | Instrument keypad with `±` (`V`) + `VERIFY` | Closed loop with marked polarities; calculate unknown drop. |
| **08** | Mixed Circuits | Analysis (Hidden unknown) | Instrument keypad (`Ω`) + `VERIFY` | Clean series-parallel resistor network $R_{\text{eq}}$. |
| **09** | Circuit Repair | Repair (Live) | Tap schematic slot → Part tray + `RESTORE POWER` | Diagnose open/short/wrong resistor/wrong switch from measurements; multi-solution valid. |
| **10** | Restore the Workshop | 3-Stage Boss | Persistent bus: Slot tray → Slider/Divider → Keypad | Stage 1 Lighting repair → Stage 2 Control calibration → Stage 3 System analysis; leads to `Workshop Complete.`. |

---

## 6. Future 99-Floor Curriculum & Extensibility Hooks

- **Future Topics (Floors 11–99)**: Nodal & mesh analysis; Thévenin & Norton equivalents; Operational amplifiers; Differential equations; RC, RL & RLC circuits; AC circuit analysis; Semiconductor electronics; Digital logic & sequential circuits; Computer architecture, CPU pipelines & memory systems; Embedded systems (ADC, DAC, GPIO, PWM, interrupts); Signal processing; Laplace transforms; Feedback & control systems; State-space & advanced concepts.
- **Future Platform Hooks (schema/ID awareness only, no backend in V0.1)**:
  - Daily Circuit (shared deterministic `seed` + `generatorVersion` + difficulty division + streak + worked solution).
  - Rankings (daily/weekly/all-time/friends/university).
  - Profiles (engineering ranks, achievements, topic mastery statistics).

---

## 7. Mandatory Floor 01 Vertical Slice Acceptance Criteria

Do **not** implement Floors 02–10 until the **Floor 01 Vertical Slice** is complete and verified:
1. Generated `project.yml` → `.xcodeproj` via `xcodegen`.
2. Local pure-Swift `Circuit99Engine` package building and passing `swift test`.
3. Tested DC MNA solver covering analytical reference cases & fault/degenerate matrix checks.
4. Shared design system tokens, typography, and accessible components.
5. Elevator screen matching `Circuit99-master.png` with discreet Directory/Settings triggers and smooth door animation (honoring Reduce Motion).
6. Floor 01 canonical Ohm's Law challenge (`12 V`, `3 A` target, `4 Ω`).
7. Interactive normalized `Canvas` schematic + stepped precision resistance slider + live mint readout (`I = 3.00 A`).
8. Deterministic MNA-backed validation on `RESTORE POWER`.
9. `"Engineer's Notes"` 3-tier hint drawer + contextual diagnostic feedback on wrong submission.
10. `Cleared.` completion screen with 1–3 stars, `V = IR`, parameter substitution, explanation, `NEXT FLOOR` / `REPLAY FLOOR`.
11. `SwiftData` persistence across app restarts + active session resume.
12. Floor 02 unlock state recorded cleanly (even before Floor 02's topology is expanded, or verified via progression/directory state).
13. Successful `xcodebuild` + Simulator visual QA on `iPhone 16 Pro` and `iPhone SE (3rd generation)` comparing directly against `Circuit99-master.png`.

---

## 8. Comprehensive Testing Expectations

- **`Circuit99Engine` (`swift test`)**:
  - Independent analytical reference tests: Ohm's law, series, parallel, voltage dividers, KCL, KVL, mixed networks, multi-source circuits, power conservation ($\sum P_{\text{supplied}} = \sum P_{\text{dissipated}}$), equivalent resistance.
  - Solver edge cases: open circuits, short circuits, floating nodes, disconnected branches, conflicting ideal sources, singular matrices, non-finite/invalid inputs.
  - Generators & validators: identical `(floorID, generatorVersion, seed)` determinism, batch validity/reachability across hundreds of seeds, physical equivalence acceptance, rejection of bad inputs, signed values & rounding boundaries, zero/near-zero absolute tolerances, generator version stability.
  - Scoring & progression: every attempt/hint/assisted branch (including Floor 10 stage-aware rubric), invalid/empty submit immunity, sequential unlocking, best-star preservation on replay, Floor 10 -> Workshop Complete boundary, session pause/resume reducer fidelity.
- **App Integration & UI Tests (`xcodebuild test`)**:
  - SwiftData persistence & restart recovery, unfinished session snapshot restoration, rapid-tap debouncing, background/foreground active timer pause, Directory states (`01–99`) & blocking `11–99`, Reduce Motion behavior, Dynamic Type / VoiceOver labels, responsive layouts on `iPhone 16 Pro` and `iPhone SE (3rd generation)`.

---

## 9. Key Technical Risks & Planning Considerations

1. **Circuit Schematic vs. Solver Divergence**: Prevent by generating `Canvas` geometry and MNA stamps from the exact same `CircuitGraph` and decoupling layout coordinates from electrical node IDs.
2. **Compact Viewport Pressure (`iPhone SE`)**: Custom keypad + schematic + diagnostic banner + hint drawer can crowd `375 × 667 pt`. Design an adaptive control dock / compact schematic aspect ratio early in Floor 01 + verify Floor 09/10 tray/multi-stage fits comfortably.
3. **Floor 10 Cross-Stage Coupling**: Keep Stage 1 / Stage 2 / Stage 3 branches cleanly separable or explicitly validated at Stage 3 so tuning Stage 2 doesn't silently break Stage 1's lighting invariant without clear user recovery.
4. **Swift 6 Concurrency & SwiftData Isolation**: Keep `Circuit99Engine` types `Sendable` / `Equatable` value types cleanly separated from `@MainActor` SwiftUI views and `@Model` SwiftData entities.
5. **UI Kit Reference Completeness**: Only `START_HERE.md`, `DESIGN.md`, `design-tokens.json`, and `references/Circuit99-master.png` were inspected prior to handoff; the new session must list and inspect the remaining cropped PNGs in `Circuit99_UI_Kit/references/` before `/plan`.

---

## 10. Mandatory Pre-`/plan` Workspace Verification Gate

Before running `/plan` or creating any files in the new session, verify:
1. `pwd` is `/Users/rishthefish/Downloads/Circuit99` (NOT `lecti`).
2. `ls -la Circuit99_UI_Kit` and `ls -la Circuit99_UI_Kit/references` succeed and all remaining reference PNGs are inspected.
3. Toolchain check passes (`xcodebuild -version`, `swift --version`, `xcodegen --version`, `xcrun simctl list devices available` showing `iOS 18.0` simulators including `iPhone 16 Pro` and `iPhone SE (3rd generation)`).