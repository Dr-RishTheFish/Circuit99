# Circuit 99 — Playable Floor Specifications (Floors 01–10)

> **Scope**: Authoritative engineering, mathematical, UI, hint, diagnostic, and verification specification for **Floors 01–10** in V0.1.
> **Conventions**: Passive sign convention (`I_c` positive from `positiveTerminal -> negativeTerminal`); `V_c = V(pos) - V(neg)`; `P_c = V_c * I_c` (`> 0` dissipated, `< 0` supplied).

---

## Global Generation & Validation Rules

1. **Canonical First-Clear**: Every floor has a fixed `canonicalSeed` (`isCanonical = true`) served on first clear. Replays (or explicit `Restart`) use deterministic `UInt64` seeds via `SeededGenerator` (`SplitMix64`).
2. **No Answer Leakage on Analysis Floors**: Diagnostics for Floors `02`, `03`, `06`, `07`, `08`, and `10 (Stage 3)` never reveal the target number directly.
3. **Solver-Backed Truth**: Every hint, diagnostic, live readout, and worked solution is derived directly from the `ChallengeInstance` parameters and `DCCircuitSolver` solution—never hardcoded separately in UI views.

---

## Floor 01 — Ohm's Law

- **Learning Objective**: Understand inverse proportionality between resistance and current ($I = V / R$) in a single closed loop.
- **Mode & Action**: `.tuning` (Live) | `RESTORE POWER`
- **Canonical First-Clear**:
  - **Topology**: `nBottom (gnd)` -> `Vs (dcVoltageSource: 12 V, + nTop, - gnd)` -> `R1 (resistor, + nTop, - gnd)`.
  - **Numerical Parameters**: $V_s = 12\text{ V}$, slider `R1` range `1...24 Ω` (step `1 Ω`), initial `R1 = 12 Ω` ($I = 1.00\text{ A}$).
  - **Prompt**: `"Set the resistance to deliver 3 A."`
  - **Expected Solution**: $R_1 = 4\ \Omega$ ($I = 3.00\text{ A}$, $P = 36.0\text{ W}$).
- **Player Controls**: Stepped precision slider (`RESISTANCE`, `4 Ω`) + `RESTORE POWER`.
- **Measurements**: Live mint-green capsule `I = X.XX A`; schematic updates `R = X Ω` and current pulse speed/visibility live.
- **Seeded Generation Constraints**:
  - Pick $I_{\text{target}} \in \{1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0\}\text{ A}$ and $R_{\text{sol}} \in \{2, 3, 4, 5, 6, 8, 9, 10, 12\}\ \Omega$ such that $V_s = I_{\text{target}} \cdot R_{\text{sol}}$ is an integer in `[6, 48] V`.
  - Slider step `1.0 Ω` (always exact integer $R_{\text{sol}}$), range `1...max(24, 2 * R_sol)`, initial $R_{\text{init}} \neq R_{\text{sol}}$.
- **Answer Validation**: Physical condition via MNA: `|I(R1) - I_target| <= max(0.01, 0.005 * I_target)`.
- **Progressive Hints**:
  1. `"With source voltage fixed, lowering resistance lets more current flow; raising resistance restricts it."`
  2. `"Ohm's Law relates voltage, current, and resistance: V = I · R, so R = V / I."`
  3. `"Divide the \(V_s) V source by the \(I_target) A target current to find the required resistance."`
- **Incorrect Diagnostics**:
  - $I < I_{\text{target}}$: `"Measured \(I_meas) A — current is below the \(I_target) A target. Lower the resistance."`
  - $I > I_{\text{target}}$: `"Measured \(I_meas) A — current exceeds the \(I_target) A target. Increase the resistance."`
- **Worked Solution**: Formula `V = IR`, substitution `R = 12 V / 3 A = 4 Ω`, meaning `"At 4 Ω, a 12 V source drives exactly 3.00 A around the loop."`
- **Test Cases**: Canonical `4 Ω` passes; `3 Ω` (`4.00 A`) and `5 Ω` (`2.40 A`) fail with directional diagnostic; 200 seeds produce reachable exact slider steps and valid `R_sol`.

---

## Floor 02 — Series Circuits

- **Learning Objective**: Compute total equivalent resistance of resistors connected sequentially along one current path ($R_{\text{eq}} = R_1 + R_2$).
- **Mode & Action**: `.analysis` (Hidden target) | `VERIFY`
- **Canonical First-Clear**:
  - **Topology**: `gnd` -> `Vs (12 V)` -> `n1` -> `R1 (4 Ω)` -> `n2` -> `R2 (8 Ω)` -> `gnd`.
  - **Prompt**: `"Calculate the total equivalent resistance between the source terminals."`
  - **Expected Solution**: $R_{\text{eq}} = 12\ \Omega$ (verified via `EquivalentResistanceAnalyzer` between `n1` and `gnd`; internal loop current $I = 1.00\text{ A}$).
- **Player Controls**: Custom Instrument Keypad (unit `Ω`) + `VERIFY`.
- **Measurements**: $R_1$, $R_2$, and $V_s$ shown on schematic; $R_{\text{eq}}$ and $I$ hidden during editing; loop current revealed upon completion.
- **Seeded Generation Constraints**: $R_1, R_2$ chosen from integers `[2, 30] Ω` (with occasional `.5` steps on higher seeds, ensuring $R_1 \neq R_2$); $V_s \in \{9, 12, 18, 24\}\text{ V}$.
- **Answer Validation**: `numericalAnswer(expected: R_eq, unit: .ohm, absTol: 0.005, relTol: 0.005)`.
- **Progressive Hints**:
  1. `"The same current must pass sequentially through every resistor, so their oppositions add."`
  2. `"In series, equivalent resistance equals the sum of individual resistances: R_eq = R₁ + R₂."`
  3. `"Sum the two loop resistors directly: R_eq = \(R1) Ω + \(R2) Ω."`
- **Incorrect Diagnostics (No Answer Leak)**:
  - Value $\le 0$: `"Equivalent resistance of passive resistors must be greater than zero."`
  - Value matches parallel formula $(R_1 R_2)/(R_1+R_2)$: `"That matches a parallel combination rather than a single series path."`
  - Value $< \max(R_1, R_2)$: `"Series resistance cannot be smaller than any individual resistor in the loop."`
  - General mismatch: `"Your entry does not match the combined opposition along the series loop."`
- **Worked Solution**: Formula `R_eq = R₁ + R₂`, substitution `R_eq = 4 Ω + 8 Ω = 12 Ω` (`I = 1.00 A`), meaning `"Series resistances add directly because current has only one path."`
- **Test Cases**: Canonical `12` passes; `2.67` triggers parallel diagnostic; `0` / `-12` rejected constructively; 200 seeds match `EquivalentResistanceAnalyzer`.

---

## Floor 03 — Parallel Circuits

- **Learning Objective**: Compute equivalent resistance of two parallel branches ($1/R_{\text{eq}} = 1/R_1 + 1/R_2$) and verify $R_{\text{eq}} < \min(R_1, R_2)$.
- **Mode & Action**: `.analysis` (Hidden target) | `VERIFY`
- **Canonical First-Clear**:
  - **Topology**: `gnd` -> `Vs (12 V)` -> `nTop`; `R1 (6 Ω)` (`nTop -> gnd`) in parallel with `R2 (3 Ω)` (`nTop -> gnd`).
  - **Expected Solution**: $R_{\text{eq}} = (6 \cdot 3)/(6 + 3) = 2\ \Omega$ ($I_{\text{total}} = 6.00\text{ A}$).
- **Player Controls**: Custom Instrument Keypad (unit `Ω`) + `VERIFY`.
- **Measurements**: $V_s, R_1, R_2$ shown; $R_{\text{eq}}$ and branch currents hidden until cleared.
- **Seeded Generation Constraints (Constructive Exact Integers)**:
  - Pick $m \in \{2, 3, 4, 5\}$ and $c \in \{1, 2, 3, 4, 5, 6\}$:
    - $R_{\text{eq}} = c \cdot (m - 1)$
    - $R_1 = m \cdot c \cdot (m - 1)$
    - $R_2 = m \cdot c$
  - Verify $\frac{1}{R_1} + \frac{1}{R_2} = \frac{1}{R_{\text{eq}}}$ exactly with integer $R_1, R_2 \in [3, 60]\ \Omega$ and integer $R_{\text{eq}}$.
- **Answer Validation**: `numericalAnswer(expected: R_eq, unit: .ohm, absTol: 0.005, relTol: 0.005)`.
- **Progressive Hints**:
  1. `"Parallel branches provide multiple current paths, lowering total resistance below the smallest branch."`
  2. `"Combine parallel conductances: 1/R_eq = 1/R₁ + 1/R₂, or R_eq = (R₁ · R₂) / (R₁ + R₂)."`
  3. `"Compute (\(R1) · \(R2)) ÷ (\(R1) + \(R2))."`
- **Incorrect Diagnostics (No Answer Leak)**:
  - Value $\le 0$: `"Equivalent resistance must be positive."`
  - Value matches $R_1 + R_2$: `"That is the series sum; parallel branches share voltage and reduce total opposition."`
  - Value $\ge \min(R_1, R_2)$: `"Parallel equivalent resistance must be strictly less than the smallest branch (\(\min(R1, R2)) Ω)."`
  - General mismatch: `"Recheck how the two parallel conductances combine across the shared nodes."`
- **Worked Solution**: Formula `1/R_eq = 1/R₁ + 1/R₂`, substitution `R_eq = (6 · 3) / (6 + 3) = 2 Ω` (`I_total = 6.00 A`), meaning `"Sharing voltage across two paths lowers total resistance below 3 Ω."`
- **Test Cases**: Canonical `2` passes; `9` triggers series-sum error; `3` triggers `< min branch` hint; 200 seeds match `EquivalentResistanceAnalyzer`.

---

## Floor 04 — Electrical Power

- **Learning Objective**: Select a load resistance to deliver a target electrical power ($P = V^2 / R$) from a fixed voltage source.
- **Mode & Action**: `.tuning` (Live) | `ENERGIZE`
- **Canonical First-Clear**:
  - **Topology**: `Vs (12 V)` (`+ nTop`, `- gnd`) -> `R_load` (`nTop -> gnd`).
  - **Prompt**: `"Select the load resistor that delivers 24 W."`
  - **Tray Options**: `[3 Ω, 4 Ω, 6 Ω, 12 Ω, 18 Ω]` (initial `12 Ω` -> `12.0 W`).
  - **Expected Solution**: $R_{\text{load}} = 6\ \Omega$ ($I = 2.00\text{ A}$, $P = 12^2 / 6 = 24.0\text{ W}$).
- **Player Controls**: Tap-to-select load resistor slot (or direct minimal 5-part tray `[3 Ω ... 18 Ω]`) + `ENERGIZE`.
- **Measurements**: Live mint readout `P = XX.X W` (plus live current flow).
- **Seeded Generation Constraints**:
  - Pick $I_{\text{target}} \in \{1, 1.5, 2, 3, 4\}\text{ A}$ and $R_{\text{sol}} \in \{2, 3, 4, 5, 6, 8, 9, 10, 12\}\ \Omega$ with integer $V_s = I_{\text{target}} \cdot R_{\text{sol}} \in [6, 36]\text{ V}$ and integer $P_{\text{target}} = I_{\text{target}}^2 \cdot R_{\text{sol}}$.
  - Construct 4 distinct distractors producing distinct non-target powers alongside $R_{\text{sol}}$, sorted ascending.
- **Answer Validation**: Physical condition via MNA: `|P(R_load) - P_target| <= max(0.1, 0.005 * P_target)`.
- **Progressive Hints**:
  1. `"With fixed supply voltage, lower resistance increases current and raises dissipated power."`
  2. `"Power across a resistor is P = V² / R, which rearranges to R = V² / P."`
  3. `"Divide (\(V_s) V)² by \(P_target) W to choose the matching load."`
- **Incorrect Diagnostics**:
  - $P < P_{\text{target}}$: `"Load delivers \(P_meas) W, below the \(P_target) W target. Choose a smaller resistance."`
  - $P > P_{\text{target}}$: `"Load delivers \(P_meas) W, exceeding the \(P_target) W target. Choose a higher resistance."`
- **Worked Solution**: Formula `P = V² / R`, substitution `R = 12² / 24 = 6 Ω` (`P = 24.0 W`, `I = 2.00 A`), meaning `"Power scales inversely with resistance when voltage is held constant."`
- **Test Cases**: Canonical `6 Ω` passes; `12 Ω` (`12 W`) and `4 Ω` (`36 W`) fail with exact directional guidance; 200 seeds produce unique solution inside tray.

---

## Floor 05 — Voltage Divider

- **Learning Objective**: Tune an unloaded resistive divider ($V_{\text{out}} = V_{\text{in}} \cdot \frac{R_2}{R_1 + R_2}$) and recognize that any physically valid resistance ratio achieves the target output.
- **Mode & Action**: `.tuning` (Live) | `ENERGIZE`
- **Canonical First-Clear**:
  - **Topology**: `Vs (12 V)` (`+ nIn`, `- gnd`) -> `R1` (`nIn -> nOut`) -> `R2` (`nOut -> gnd`), open probe at `nOut` (`V_out`).
  - **Prompt**: `"Adjust R₁ and R₂ to produce 4.00 V at V_out."`
  - **Sliders**: `R1` and `R2` each `2...24 Ω` (step `2 Ω`), initial `R1 = 6 Ω, R2 = 6 Ω` ($V_{\text{out}} = 6.00\text{ V}$).
  - **Expected Solution**: Any `(R1, R2)` with $R_1 = 2 R_2$, e.g. `(4, 2)`, `(8, 4)`, `(12, 6)`, `(16, 8)`, `(20, 10)`, `(24, 12)`.
- **Player Controls**: Two stacked stepped precision sliders (`R₁` and `R₂`) + `ENERGIZE`.
- **Measurements**: Live mint readout `V_out = X.XX V`.
- **Seeded Generation Constraints**:
  - Pick coprime $n < d$ with $d \in \{3, 4, 5, 6\}$, multiplier $k \in \{2, 3, 4, 5\}$ -> $V_s = k \cdot d \in [6, 30]\text{ V}$, $V_{\text{target}} = k \cdot n\text{ V}$.
  - Guarantee at least 3 distinct `(R1, R2)` pairs on step `2 Ω` within `[2, 24] Ω` achieve exact $V_{\text{target}}$; set initial `(R1, R2)` off-target.
- **Answer Validation**: Physical condition via MNA: `|V(nOut) - V_target| <= 0.02` (never rejects equivalent `(R1, R2)` pairs!).
- **Progressive Hints**:
  1. `"An unloaded divider splits supply voltage in proportion to the bottom resistor's fraction of total resistance."`
  2. `"Use V_out = V_in · R₂ / (R₁ + R₂). Any resistor pair with the same ratio gives the same V_out."`
  3. `"Set R₁ and R₂ so R₂ / (R₁ + R₂) = \(n) / \(d) (keep R₁ : R₂ = \(d-n) : \(n))."`
- **Incorrect Diagnostics**:
  - $V_{\text{out}} < V_{\text{target}}$: `"V_out reads \(V_out) V (below \(V_target) V). Increase R₂ or decrease R₁."`
  - $V_{\text{out}} > V_{\text{target}}$: `"V_out reads \(V_out) V (above \(V_target) V). Decrease R₂ or increase R₁."`
- **Worked Solution**: Formula `V_out = V_in · R₂ / (R₁ + R₂)`, substitution showing actual player `(R1, R2)` ratio (`12 · 4 / (8 + 4) = 4.00 V`), meaning `"Voltage divides proportionally across series resistances."`
- **Test Cases**: Canonical `(4, 2)`, `(8, 4)`, `(12, 6)` all pass; `(10, 6)` (`4.50 V`) fails; 200 seeds verify `>= 3` reachable valid pairs.

---

## Floor 06 — Kirchhoff's Current Law (KCL)

- **Learning Objective**: Apply current conservation at a node ($\sum I_{\text{in}} = \sum I_{\text{out}}$), including interpreting negative current as flow opposite the reference arrow.
- **Mode & Action**: `.analysis` (Hidden target) | `VERIFY`
- **Canonical First-Clear**:
  - **Topology (MNA-backed)**: Central junction `nJ` connected to `gnd` via:
    - Branch 1: `Is1` (`+5.0 A` into `nJ`, arrow **INTO** `nJ`, labeled `I₁ = 5 A`)
    - Branch 2: `Is2` (`+8.0 A` out of `nJ`, arrow **OUT** of `nJ`, labeled `I₂ = 8 A`)
    - Branch 3: `R_sense (1 Ω)` (`nJ -> gnd`, arrow **OUT** of `nJ`, labeled `I₃ = ? A`)
    - MNA checks: KCL at `nJ` solves $v_J = -3\text{ V} \implies I_3 = -3.00\text{ A}$!
  - **Prompt**: `"Determine the signed current I₃ at the junction."`
  - **Expected Solution**: $I_3 = -3\text{ A}$.
- **Player Controls**: Custom Instrument Keypad with `±` active (unit `A`) + `VERIFY`.
- **Measurements**: Known branch arrow labels (`I₁ = 5 A`, `I₂ = 8 A`) + `?` on `I₃` shown; `v_J` and `I₃` hidden until cleared.
- **Seeded Generation Constraints**:
  - Construct 3–4 branches at `nJ` with randomly assigned arrow directions (`into` / `out`) and clean `0.5 A` / `1 A` multiples in `[-9, 9] \ {0}` so true $I_{\text{missing}} \in [-12, 12]\text{ A}$ (clean integer or `.5 A`, including occasional `0 A` and negative values!). Backing MNA graph uses `Is` sources + `R_sense = 1 Ω`.
- **Answer Validation**: `numericalAnswer(expected: I_missing, unit: .ampere, absTol: 0.005, relTol: 0.005)`.
- **Progressive Hints**:
  1. `"Charge cannot accumulate at a junction: total current entering equals total current leaving."`
  2. `"Sum currents by arrow direction: ∑ I_in = ∑ I_out. Use a minus sign when flow opposes the drawn arrow."`
  3. `"Write the balance: \(inSumExpr) = \(outSumExpr), and solve for the unknown arrow."`
- **Incorrect Diagnostics (No Answer Leak)**:
  - `expected != 0 && player == -expected`: `"Magnitude matches, but check the arrow direction — your sign reverses the flow."`
  - General: `"Your current value leaves the junction unbalanced (entering and leaving currents do not sum equally)."`
- **Worked Solution**: Formula `∑ I_in = ∑ I_out`, substitution `5 A = 8 A + I₃ ⇒ I₃ = -3 A`, meaning `"A −3 A reading indicates 3 A actually flows into the junction, opposite the drawn arrow."`
- **Test Cases**: Canonical `-3` passes; `+3` triggers opposite-sign diagnostic; `0` / `13` fail cleanly; `0 A` seeded target passes within `±0.005`.

---

## Floor 07 — Kirchhoff's Voltage Law (KVL)

- **Learning Objective**: Apply energy conservation around a closed loop ($\sum \Delta V = 0$) respecting component `+ / −` polarity markings.
- **Mode & Action**: `.analysis` (Hidden target) | `VERIFY`
- **Canonical First-Clear**:
  - **Topology (MNA-backed)**: Closed clockwise loop `gnd ->[Vs = 12 V, + n1]-> n1 ->[R1 = 5 Ω]-> n2 ->[R2 = 3 Ω]-> n3 ->[R3 = 4 Ω]-> gnd`.
  - MNA solves $I = 1.00\text{ A}$, $V_1 = +5.0\text{ V}$, $V_2 = +3.0\text{ V}$, $V_x = V(n_3) - V(\text{gnd}) = +4.0\text{ V}$.
  - **Prompt**: `"Find the voltage drop V_x across the lower branch."`
  - **Expected Solution**: $V_x = 4\text{ V}$.
- **Player Controls**: Custom Instrument Keypad with `±` active (unit `V`) + `VERIFY`.
- **Measurements**: $V_s = 12\text{ V}$, $V_1 = 5\text{ V}$, $V_2 = 3\text{ V}$ with explicit `+ / −` polarities and `?` on `V_x` (resistor values hidden so player solves by KVL, not $V=IR$ division!).
- **Seeded Generation Constraints**:
  - Pick $I_{\text{loop}} = 1.0\text{ A}$ (or `2.0 A`), integer drops $V_1, V_2 \in [2, 12]\text{ V}$, and $V_s \in [10, 36]\text{ V}$ with $V_x \neq 0$; on ~35% of seeds flip the drawn `+ / −` polarity markers on $V_x$ so $V_x < 0$ exercises signed polarity! Backed by positive resistors $R_k = V_k / I_{\text{loop}}$ in `CircuitGraph`.
- **Answer Validation**: `numericalAnswer(expected: V_x, unit: .volt, absTol: 0.005, relTol: 0.005)`.
- **Progressive Hints**:
  1. `"Following a complete closed loop brings you back to your starting electric potential."`
  2. `"Kirchhoff's Voltage Law states that the signed sum of rises and drops around a loop equals zero: ∑ ΔV = 0."`
  3. `"Trace clockwise: +\(Vs) V rise minus \(V1) V minus \(V2) V, accounting for the +/− marks on V_x."`
- **Incorrect Diagnostics (No Answer Leak)**:
  - `player == -expected`: `"Magnitude matches, but check the marked + and − polarity terminals on V_x."`
  - General: `"The signed voltage drops around the closed loop do not sum to zero."`
- **Worked Solution**: Formula `∑ ΔV = 0`, substitution `+12 V − 5 V − 3 V − V_x = 0 ⇒ V_x = 4 V`, meaning `"Loop rises equal loop drops around every closed path."`
- **Test Cases**: Canonical `4` passes; `-4` triggers polarity diagnostic; flipped-polarity seeded test accepts negative answer and rejects positive.

---

## Floor 08 — Mixed Circuits

- **Learning Objective**: Reduce a series-parallel resistor network step-by-step to compute total equivalent resistance.
- **Mode & Action**: `.analysis` (Hidden target) | `VERIFY`
- **Canonical First-Clear**:
  - **Topology**: `Vs (18 V)` (`+ nIn`, `- gnd`) -> `R1 (4 Ω)` (`nIn -> nMid`), followed by parallel pair `R2 (6 Ω)` (`nMid -> gnd`) and `R3 (3 Ω)` (`nMid -> gnd`).
  - **Expected Solution**: $R_{23} = (6 \cdot 3)/(6+3) = 2\ \Omega$, $R_{\text{eq}} = 4 + 2 = 6\ \Omega$ (verified via `EquivalentResistanceAnalyzer` between `nIn` and `gnd`; $I_{\text{total}} = 3.00\text{ A}$ revealed on completion).
- **Player Controls**: Custom Instrument Keypad (unit `Ω`) + `VERIFY`.
- **Seeded Generation Constraints**:
  - Pattern A (`R1 + (R2 || R3)`): Construct integer $R_{23}$ using Floor 03 parallel formula, then add integer $R_1 \in [2, 20]\ \Omega$.
  - Pattern B (`(R1 + R2) || R3`): Choose integer $R_{\text{eq}}$ via Floor 03 formula with $R_{\text{series}} = m \cdot c \cdot (m-1) \ge 4$, split into two integers $R_1 + R_2 = R_{\text{series}}$, and $R_3 = m \cdot c$.
  - Both patterns guarantee exact integer $R_{\text{eq}}$ and clean 3-resistor schematic layouts!
- **Answer Validation**: `numericalAnswer(expected: R_eq, unit: .ohm, absTol: 0.005, relTol: 0.005)`.
- **Progressive Hints**:
  1. `"Reduce the network from the inside out: collapse the tightest sub-group before combining with the rest."`
  2. `"Identify which resistors share both nodes (parallel) versus share a single unbranched path (series)."`
  3. `"First reduce \(subGroupLabel), then combine that intermediate value with \(remainingLabel)."`
- **Incorrect Diagnostics**:
  - Input equals $R_1 + R_2 + R_3$: `"You added all three resistors in series; reduce the parallel branch first."`
  - Input $\le 0$: `"Equivalent resistance must be positive."`
  - General mismatch: `"Recheck the order in which you combined the parallel and series sections."`
- **Worked Solution**: Formula `R_eq = R₁ + (R₂ ∥ R₃)`, substitution `R₂₃ = (6·3)/(6+3) = 2 Ω, R_eq = 4 + 2 = 6 Ω`, meaning `"Combining parallel branches first reveals the effective load seen by the source."`
- **Test Cases**: Canonical `6` passes; `13` (`4+6+3`) triggers series-mistake diagnostic; 200 seeds match `EquivalentResistanceAnalyzer` for both Pattern A & Pattern B.

---

## Floor 09 — Circuit Repair

- **Learning Objective**: Diagnose an electrical fault (open circuit, short circuit, wrong resistor, or misconfigured switch) purely from live measurements and restore specified operation.
- **Mode & Action**: `.repair` (Live) | `RESTORE POWER`
- **Canonical First-Clear**:
  - **Topology (3-Slot Diagnostic Bus)**:
    - `Vs = 12 V` (`+ nSrc`, `- gnd`)
    - **Slot `S1`** (`nSrc -> nBus`): nominal `Closed Switch`
    - **Slot `S2`** (`nBus -> nOut`): canonical initial `2 Ω [openCircuit fault]`
    - **Slot `S3`** (`nOut -> gnd`): nominal `4 Ω`
  - **Prompt**: `"Restore 2.00 A to load S3 while maintaining V_bus = 12.0 V."`
  - **Initial Live Telemetry**: `V_bus = 12.0 V`, `V_out = 0.00 V`, `I_load = 0.00 A` (fault NOT auto-highlighted!).
  - **Tray Options per Slot**:
    - `S1`: `[Closed Switch, Open Switch]`
    - `S2`, `S3`: `[1 Ω, 2 Ω, 4 Ω, 6 Ω, 8 Ω, Short Wire (0 Ω)]` (clean minimal set).
  - **Valid Solutions**: Any physical configuration meeting $V_{\text{bus}} = 12.0\text{ V}$ and $I_{\text{S3}} = 2.00\text{ A}$ with non-shorted resistive `S3` (`(S1=Closed, S2=2 Ω, S3=4 Ω)`, `(S1=Closed, S2=4 Ω, S3=2 Ω)`, `(S1=Closed, S2=0 Ω, S3=6 Ω)` if `0 Ω` jumper allowed—Wait: keep `S2` resistive `[1 Ω, 2 Ω, 4 Ω, 6 Ω, 8 Ω]` + optional `Short` only if faulted, or include `[2 Ω, 4 Ω, 6 Ω, 8 Ω]` so both `(2 Ω, 4 Ω)` and `(4 Ω, 2 Ω)` are valid non-short solutions!).
- **Seeded Generation Constraints**:
  - Generate healthy baseline `(S1=Closed, R_S2, R_S3)` with integer target $I_{\text{target}} = V_s / (R_{S2} + R_{S3}) \in \{1.5, 2, 3, 4\}\text{ A}$.
  - Inject 1 seeded fault from: `.openCircuit(S2)`, `.openCircuit(S3)`, `.shortCircuit(S2)`, `.wrongResistor(S2 or S3)`, `.misconfiguredSwitch(S1)`.
  - Assert initial MNA solve fails target requirement before repair and all valid `(S2, S3)` sums in tray satisfy it.
- **Answer Validation**: Physical MNA validation: `S1` conducting, `V(nBus) ~= V_s`, `S3` not shorted, `|I(S3) - I_target| <= 0.02`.
- **Progressive Hints (Computed from initial fault signature)**:
  1. `"Compare V_bus, V_out, and I_load: unexpected voltage drops or zero current reveal where conduction fails."`
  2. `"Open paths drop full voltage with 0 A current; shorted series paths pass excess current with 0 V drop across them."`
  3. Dynamic clue matching initial fault class (e.g., `"V_bus is 12.0 V while V_out is 0.00 V, so current is blocked between nBus and nOut (S2). Ensure R_S2 + R_S3 = 6 Ω."`).
- **Incorrect Diagnostics**:
  - `V_bus == 0 V`: `"V_bus is 0.00 V — power is disconnected before the bus (check S1)."`
  - `I_load == 0 A` & `V_out == 0 V`: `"V_bus is energized, but 0.00 V reaches the load — series path S2 is open."`
  - `I_load == 0 A` & `V_out == V_s`: `"Full voltage appears at V_out with 0.00 A flowing — load branch S3 is open."`
  - `I_load > I_target`: `"Load current is \(I_load) A (above \(I_target) A). Increase total branch resistance or clear a short."`
  - `I_load < I_target`: `"Load current is \(I_load) A (below \(I_target) A). Lower series+load resistance."`
- **Worked Solution**: Formula `I = V / (R_S2 + R_S3)`, substitution showing actual healthy repaired parts (`I = 12 V / (2 Ω + 4 Ω) = 2.00 A`), meaning `"Tracing node voltages isolates open, shorted, and misvalued components."`
- **Test Cases**: All 4 fault classes produce unique initial telemetry signatures; repairing `S2 = 2 Ω` passes; alternate equivalent `(S2 = 4 Ω, S3 = 2 Ω)` also passes; wrong repairs emit accurate MNA diagnostics.

---

## Floor 10 — Restore the Workshop (Persistent 3-Stage Boss)

- **Learning Objective**: Combine fault repair (Stage 1), divider calibration (Stage 2), and full-network analysis (Stage 3) on one persistent multi-branch DC bus.
- **Mode & Action**: `.multiStage` | Stage 1: `RESTORE POWER`, Stage 2: `ENERGIZE`, Stage 3: `VERIFY`

### Complete Persistent Topology & Mutual Consistency Proof

```text
          nBus (+Vs = 24 V)
   +---------+-------------------+
   |         |                   |
[Vs=24V]  [SW_light]         [R_ctrl1] (slider)
   |      [R_ballast] (slot)     |
   |         |                 nCtrlOut (V_ctrl)
   |       nLight                |
   |      [R_lamp = 6 Ω]     [R_ctrl2 = 8 Ω]
   |         |                   |
  gnd       gnd                 gnd
```

- **Supply**: Ideal `Vs = 24 V` connected `gnd -> nBus`. Because `nBus` is regulated at `24.0 V` directly by `Vs`, Branch 1 (Lighting) and Branch 2 (Control) are in parallel across `nBus`:
  1. **Stage 1 — Repair the Lighting Branch**:
     - Initial state: `SW_light = Closed`, `R_ballast = 2 Ω [openCircuit fault]`, `R_lamp = 6 Ω` (fixed), `R_ctrl1 = 8 Ω`, `R_ctrl2 = 8 Ω` (control branch shown dimmed/pending or inactive until Stage 2, wait: mathematically even if active or isolated by `SW_ctrl`, keeping `SW_ctrl` open during Stage 1 and closing in Stage 2 means `I_lamp` is purely Branch 1!). Let's include an internal/schematic `SW_ctrl` (`Open` during Stage 1, automatically `Closed` on entering Stage 2) OR parallel always-connected branch! Actually, having `SW_ctrl` visually open (or Stage 2 branch shaded `#303630` until Stage 2 activates!) means:
       - In Stage 1, ONLY Branch 1 can light in `#7CE0BA`! Target: `"Restore 3.00 A to the lighting lamp (R_lamp = 6 Ω)."`
       - Tray for `R_ballast`: `[2 Ω, 4 Ω, 6 Ω, 12 Ω]` (plus `SW_light` slot `[Closed, Open]`).
       - Solution: `SW_light = Closed`, `R_ballast = 2 Ω` -> $R_{B1} = 2 + 6 = 8\ \Omega$, $I_{\text{lamp}} = 24 / 8 = 3.00\text{ A}$!
       - **Lock-in**: Upon Stage 1 completion, `SW_light` and `R_ballast` lock; Lighting Branch remains lit `#7CE0BA` across Stages 2 and 3.
  2. **Stage 2 — Calibrate the Control Branch**:
     - Branch 2 connects across `nBus (24 V)` -> `gnd` via `R_ctrl1` (stepped slider `4...24 Ω`, step `4 Ω`, initial `8 Ω` -> `V_ctrl = 12.00 V`) and fixed `R_ctrl2 = 8 Ω`.
     - Target: `"Calibrate R_ctrl1 so control voltage V_ctrl = 8.00 V."`
     - Live telemetry shows `V_ctrl = X.XX V` and Lighting branch stays stably lit at `3.00 A`.
     - Solution: $V_{\text{ctrl}} = 24 \cdot \frac{8}{R_{\text{ctrl1}} + 8} = 8.00\text{ V} \implies R_{\text{ctrl1}} = 16\ \Omega$!
     - Branch 2 total resistance: $R_{B2} = 16 + 8 = 24\ \Omega$, Branch 2 current: $I_{B2} = 24 / 24 = 1.00\text{ A}$.
     - **Mutual Consistency Proof**: Since `nBus` is ideal `24 V`, changing `R_ctrl1` never perturbs `I_lamp = 3.00 A`; Stage 1's repaired invariant holds identically during and after Stage 2!
     - **Lock-in**: `R_ctrl1` locks at `16 Ω`; Control Branch stays lit `#7CE0BA` entering Stage 3.
  3. **Stage 3 — Verify the Complete Workshop**:
     - Both branches remain visibly lit and labeled (`R_ballast = 2 Ω`, `R_lamp = 6 Ω`, `R_ctrl1 = 16 Ω`, `R_ctrl2 = 8 Ω`, `Vs = 24 V`), while `I_total` and `R_eq` are hidden!
     - Target (canonical): `"Verify total supply current I_total delivered by the 24 V bus."`
     - Solution from MNA: $I_{\text{total}} = I_{B1} + I_{B2} = 3.00 + 1.00 = 4.00\text{ A}$ (and $R_{\text{eq}} = (8 \cdot 24)/(8 + 24) = 6.00\ \Omega$).
     - Player enters `4` (`A`) on Instrument Keypad -> `VERIFY` -> triggers `Workshop Complete.`!

### Seeded Generation for Floor 10 (Guaranteed Exact Integers Across All 3 Stages)
- Construct using `(m, c)` pairs `(m ∈ {3, 4}, c ∈ {2, 3, 4, 5})`:
  - $R_{B1} = m \cdot c$ (split into $R_{\text{ballast}} = c$, $R_{\text{lamp}} = (m-1)c$)
  - $R_{B2} = m \cdot c \cdot (m - 1)$ (split into $R_{\text{ctrl2}} = R_{B1}$, $R_{\text{ctrl1}} = R_{B2} - R_{\text{ctrl2}} = m \cdot c \cdot (m - 2)$ — notice for $m \ge 3$, $R_{\text{ctrl1}} \ge m c > 0$!)
  - $V_s = R_{B2} = m \cdot c \cdot (m - 1)$ (clipped to clean values `[18, 24, 30, 36] V`!)
  - Check exactness:
    - Stage 1 target $I_{B1} = V_s / R_{B1} = m - 1$ (exact integer `2 A` or `3 A`!)
    - Stage 2 target $V_{\text{ctrl}} = V_s \cdot \frac{R_{\text{ctrl2}}}{R_{B2}} = c$ (exact integer `2..5 V` or scaled `k*c`! Wait: let's check $V_s = 24\text{ V}, m=4, c=2$: $R_{B1}=8, R_{B2}=24, R_{\text{ctrl2}}=8, R_{\text{ctrl1}}=16 \implies V_{\text{ctrl}} = 24 \cdot 8/24 = 8\text{ V} = R_{B1}$? Wait: $V_s \cdot \frac{R_{B1}}{R_{B2}} = R_{B1} \cdot \frac{V_s}{R_{B2}} = R_{B1} = m c = 8\text{ V}$! Because $V_s = R_{B2}$, $I_{B2} = 1\text{ A}$ so $V_{\text{ctrl}} = 1 \cdot R_{\text{ctrl2}} = m c$ ALWAYS!)
    - Stage 3 targets: $I_{\text{total}} = (m - 1) + 1 = m$ (exact integer `3 A` or `4 A`!) and $R_{\text{eq}} = c(m-1)$ (exact integer `4..15 Ω`!).
  - Seeded replay alternates Stage 1 fault (`open` on `R_ballast` vs `open` on `SW_light` vs `wrongResistor` on `R_ballast`) and Stage 3 query (`I_total` vs `R_eq`).
- **Stage-Aware Scoring & Persistence**:
  - `ActiveSessionSnapshot` persists `currentStageIndex`, `lockedOverrides`, `stageIncorrectAttempts`, `totalIncorrectSubmissions`, `highestHintTier`, and `activeElapsedSeconds` so quitting mid-Stage 2 resumes directly on Stage 2 with Stage 1 still locked and lit!
  - Star rubric: `0` incorrect across all 3 stages + `0` hints + unassisted -> **3 Stars**; `<= 2` incorrect total + hint `<= Tier 2` + unassisted -> **2 Stars**; otherwise **1 Star**.
- **Test Cases**: Full 3-stage canonical walkthrough passes MNA invariants at every stage; Stage 2 tuning never alters Stage 1's `3.00 A` current; 200 seeds verify exact integers and non-zero stage 1/2/3 deltas; stage scoring boundary (`0`, `1`, `2`, `3` total wrong submits) verified.
