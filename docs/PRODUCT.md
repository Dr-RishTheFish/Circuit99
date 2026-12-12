# Circuit 99 — Product Specification (V0.1)

> **Status**: Approved Planning Baseline (Derived from `PROJECT_HANDOFF.md` & `Circuit99_UI_Kit/`)
> **Authoritative Original**: Keep `PROJECT_HANDOFF.md` intact as the original handoff artifact.

---

## 1. Product Vision & Central Philosophy

**Circuit 99** is a minimalist, portrait-first native iPhone engineering puzzle game set inside a mysterious 99-floor tower. Players enter a brushed-brass Art Deco elevator and ascend floor by floor by solving focused, interactive electrical engineering challenges.

- **Central Philosophy**: *"The problems get more complicated as you ascend. The UI never does."*
- **Product Positioning**: A luxury Art Deco / scientific precision instrument — never an academic homework portal, multiple-choice quiz app, or cluttered educational dashboard.
- **Learning Ethos**: Understanding matters more than speed. Experimentation is actively encouraged and never penalized. Elapsed time never causes failure or reduces stars.

---

## 2. Target Audience & User Experience Tone

- **Audience**: Learners, students, hobbyists, and engineers who appreciate crisp physical intuition, restrained aesthetics, and genuine mathematical feedback.
- **Tone**: Calm, precise, constructive, non-punitive.
  - Never display `"Wrong"`, `"Incorrect"`, or `"Try again"` without mathematical context.
  - Never claim mastery from clearing one floor or all 10 prototype floors.
  - Never punish tuning exploration or hint inspection once unlocked.

---

## 3. Prototype Scope (V0.1)

### Included in V0.1
- **Platform**: Native portrait-only iPhone application (`iOS 18.0` minimum deployment target).
- **Playable Floors**: **Floors 01–10** (DC Electrical Engineering fundamentals through multi-branch Workshop restoration):
  - Canonical hand-crafted first-clear experience on every floor.
  - Deterministic seeded parameter variations on replay (`SeededGenerator` with `UInt64` seeds).
- **Core Screens**:
  1. **The Elevator** (Root screen): `CIRCUIT` / `99` wordmark, amber floor indicator (`01 ↑`), symmetric brushed-brass doors, `ASCEND`, discovery counter (`X / 99 FLOORS DISCOVERED`), discreet top-left Tower Directory and top-right Settings triggers.
  2. **The Tower / Floor Directory** (Modal sheet): 4-column scrollable circular grid covering **Floors 01–99** (`01–10` playable/unlockable; `11–99` clearly marked locked for future expansion under `"THE UNKNOWN AWAITS"`).
  3. **Engineering Challenge** (Shared reusable screen): Supports tuning sliders, discrete component tray selection, tap-to-select schematic component slots, custom instrument keypad, `"Engineer's Notes"` 3-tier hint drawer, restrained amber diagnostic banner, and Floor 10's persistent 3-stage progression.
  4. **Floor Completion (`Cleared.`)** & **Floor 10 Finale (`Workshop Complete.`)**: Independent 1–3 star rating, governing formula, seeded numerical substitution, physical meaning, optional detailed steps, `NEXT FLOOR ↑`, `REPLAY FLOOR`. After Floor 10, `Workshop Complete.` summarizes the 10-floor section without claiming mastery or linking to unavailable Floor 11.
  5. **Settings** (Restrained modal sheet): Sound Effects toggle, Haptics toggle, Show Elapsed Timer toggle, Reduced Motion toggle (always respecting system Accessibility setting), Reset Local Progress (with explicit confirmation), App Version.
- **Local Persistence**: `SwiftData` storing floor progress, best star ratings, lightweight attempt history, unfinished active challenge snapshots (including Floor 10 stage state), and player settings.
- **Tactile & Audio Polish**: Non-blocking `CoreHaptics` / `sensoryFeedback` and procedural `AVAudioEngine` soundscape honoring user and system preferences.

### Explicitly Out of Scope in V0.1
Must **not** be implemented, mocked, stubbed as active flows, or exposed as placeholder tabs:
- User accounts, authentication, profiles, engineering ranks, or achievement badges.
- Cloud backends, sync, subscriptions, payments, or multiplayer.
- Daily Circuit live UI, global/weekly/friends/university leaderboards.
- Runtime AI/LLM hints, explanations, or answer grading.
- Arbitrary drag-and-drop wiring or unrestricted circuit-builder sandbox.
- AC phasor, transient ODE, op-amp, semiconductor, digital logic, CPU pipeline, DSP, or control-systems solvers.
- Google Stitch integration or rasterized screenshot UI backgrounds.

---

## 4. Core Gameplay Loops

### Loop A — Tuning & Repair Floors (`01`, `04`, `05`, `09`, `10` Stages 1–2)
1. Player enters the floor via Elevator doors (or direct `NEXT FLOOR` transition).
2. Live readouts and mint-green (`#7CE0BA`) schematic flow animate immediately when sliders move or parts are swapped.
3. Tactile haptics acknowledge adjustments without penalizing experimentation.
4. Player taps `RESTORE POWER` or `ENERGIZE` to evaluate MNA state against physical targets.
5. Incorrect configurations trigger restrained amber diagnostics derived from live measurements without modifying player state; valid configurations save progression and present `Cleared.`.

### Loop B — Analysis Floors (`02`, `03`, `06`, `07`, `08`, `10` Stage 3)
1. Player inspects the static vector schematic displaying all known parameters and `?` target indicator.
2. Target unknown quantity (and dependent live readouts that would reveal it) remain hidden while editing.
3. Player enters a numerical answer via the custom native Instrument Keypad (with `±` when signed quantities apply) and fixed engineering unit.
4. Tapping `VERIFY` validates against the challenge's numerical tolerance policy:
   - **Incorrect**: Preserves player input, displays constructive mathematical diagnostic without leaking the hidden target answer, increments attempt counter.
   - **Correct**: Saves completion, reveals calculated circuit behavior & worked solution on `Cleared.`.

---

## 5. Progression, Hints & Scoring Summary

- **Unlocking**: Floor 01 starts unlocked. Clearing Floor `N` (`1 <= N < 10`) with `>= 1` star (including assisted completion) unlocks Floor `N + 1`. Clearing Floor 10 presents `Workshop Complete.`.
- **Replay & Best Score**: All completed floors remain freely replayable. Replaying preserves `max(bestStars)` while logging each new attempt record.
- **Star Rubric (Time-Free Independence)**:
  - **1 Star**: `>= 4` submitted attempts (`>= 3` incorrect submissions across stages on Floor 10), **OR** Tier 3 hint revealed, **OR** full-solution assistance used.
  - **3 Stars**: Solved on 1st valid submission (`0` incorrect submissions across all stages on Floor 10) **AND** `0` hints revealed **AND** unassisted.
  - **2 Stars**: All remaining unassisted completions (`<= 3` submitted attempts on Floors 01–09 or `<= 2` incorrect submissions on Floor 10, **AND** highest hint `<= Tier 2`).
- **Active Timer**: Optional unobtrusive `MM:SS` indicator in top-right; pauses when app backgrounds or exits to Elevator; never affects stars.

---

## 6. Future Curriculum Extensibility (Structural Awareness Only)

Floors `11–99` remain locked and visibly marked `"THE UNKNOWN AWAITS"` in V0.1, covering future domains (Nodal/Mesh, Thévenin/Norton, Op-Amps, RLC/Transient, AC Phasors, Semiconductors, Digital Logic, Computer Architecture/CPU Pipelines, Embedded Systems, DSP, Laplace, Control Systems). `Circuit99Engine` exposes a domain-agnostic `ChallengeEngine` protocol and carries `seed`, `generatorVersion`, and `challengeType` fields in persisted records so future Daily Circuit sharing and non-DC engines attach cleanly without UI shell rewrites.
