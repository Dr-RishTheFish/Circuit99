<div align="center">

# ⚡ CIRCUIT 99

**99 floors of engineering. One problem at a time.**

A native iOS electrical engineering puzzle game built with **Swift 6**, **SwiftUI**, **Canvas**, **SwiftData**, and a **pure-Swift Modified Nodal Analysis (MNA) DC circuit solver**.

![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white)
![iOS 18.0+](https://img.shields.io/badge/iOS-18.0%2B-000000?style=flat-square&logo=apple&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20Canvas-0A84FF?style=flat-square)
![MNA Solver](https://img.shields.io/badge/Engine-Pure--Swift%20MNA-7CE0BA?style=flat-square)
![Tests](https://img.shields.io/badge/Engine%20Tests-60%2F60%20Passing-2EA043?style=flat-square)

</div>

---

## 📱 App Showcase & Live Simulator Screens

> *All screenshots below are captured directly from the native iOS 18.0 simulator build.*

<table>
  <tr>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/01-elevator.png" alt="Brass Elevator Home" width="240" /><br/>
      <sub><b>Brass Elevator</b><br/>Art Deco entry & floor indicator</sub>
    </td>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/03-floor01.png" alt="Floor 01 Ohm's Law" width="240" /><br/>
      <sub><b>Floor 01 — Ohm's Law</b><br/>Live MNA slider & signal flow</sub>
    </td>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/08-floor06-kcl.png" alt="Floor 06 Kirchhoff's Current Law" width="240" /><br/>
      <sub><b>Floor 06 — KCL Analysis</b><br/>Signed instrument keypad</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/11-floor09-repair.png" alt="Floor 09 Circuit Repair" width="240" /><br/>
      <sub><b>Floor 09 — Circuit Repair</b><br/>Multi-slot fault diagnosis</sub>
    </td>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/14-floor10-stage3.png" alt="Floor 10 Workshop Boss" width="240" /><br/>
      <sub><b>Floor 10 — Workshop Boss</b><br/>Persistent 3-stage parallel bus</sub>
    </td>
    <td align="center" width="33%">
      <img src="artifacts/qa/final/iphone-16-pro/15-workshop-complete.png" alt="Workshop Complete" width="240" /><br/>
      <sub><b>Workshop Complete</b><br/>Concept summary & 30/30 stars</sub>
    </td>
  </tr>
</table>

---

## ✨ Key Highlights

- **Real DC Circuit Simulation (`Circuit99Engine`)**: Every measurement, fault state, open/short circuit, and power calculation is solved in real time using Modified Nodal Analysis (Gaussian elimination with partial pivoting) — zero hardcoded answers.
- **10 Playable Floors (`01–10`)**: Sequential progression from Ohm's Law (`V = IR`) through Series/Parallel/Mixed networks, Power, Voltage Dividers, KCL, KVL, Multi-Slot Circuit Repair, and a 3-Stage Boss Challenge.
- **Deterministic Seeded Replays**: Replay any cleared floor with fresh, mathematically verified circuit variations.
- **Tactile Art Deco Instrument UI**: Brushed-brass elevator doors, vector IEEE schematic rendering, animated current flow, custom numeric keypad, precision sliders, component replacement tray, and 3-tier Engineer's Notes hints.
- **Procedural Audio, Haptics & Accessibility**: `AVAudioEngine` synthesized mechanical/electrical feedback, `CoreHaptics`, `Reduce Motion` support, and VoiceOver-accessible schematic targets.
- **Local Persistence**: SwiftData (`SchemaV1`) saves best star ratings, replay history, and mid-challenge / mid-stage state across app restarts.

---

## 🧭 Floor Curriculum (V0.1)

| Floor | Topic | Mode | Core Concept |
| :---: | :--- | :--- | :--- |
| **01** | Ohm's Law | Tuning | `V = I · R` |
| **02** | Series Circuits | Analysis | `R_eq = R₁ + R₂` |
| **03** | Parallel Circuits | Analysis | `1/R_eq = 1/R₁ + 1/R₂` |
| **04** | Electrical Power | Component Tray | `P = V² / R` |
| **05** | Voltage Divider | Dual Sliders | `V_out = V_in · R₂ / (R₁ + R₂)` |
| **06** | Kirchhoff's Current Law | Signed Analysis | `∑ I_in = ∑ I_out` |
| **07** | Kirchhoff's Voltage Law | Signed Analysis | `∑ ΔV = 0` |
| **08** | Mixed Circuits | Analysis | Series-parallel reduction |
| **09** | Circuit Repair | Multi-Slot Repair | Fault isolation & equivalent repair |
| **10** | Restore the Workshop | 3-Stage Boss | Persistent dual-branch system verification |

---

## 🏗️ Architecture

```text
circuit99/
├── project.yml                  # XcodeGen specification (iOS 18.0+, Swift 6.0)
├── Packages/Circuit99Engine/    # Pure-Swift SPM package (Zero UI/framework imports)
│   ├── Sources/Circuit99Engine/
│   │   ├── Circuit/             # CircuitGraph, components, presentation metadata
│   │   ├── Contracts/           # Engine, solver, validation, scoring, session contracts
│   │   ├── Solver/              # MNA builder, Gaussian elimination, Req analyzer
│   │   ├── Generation/          # Seeded generator, reducer, progression, scoring
│   │   └── Floors/              # Floor01OhmsLaw .. Floor10RestoreWorkshop
│   └── Tests/Circuit99EngineTests/
├── App/
│   ├── Sources/                 # SwiftUI DesignSystem, Components, Screens, Services, SwiftData
│   ├── Tests/Circuit99AppTests/ # Navigation, Persistence, Progression & SwiftData tests
│   └── UITests/Circuit99UITests/# End-to-end playthrough & visual QA suites
└── artifacts/qa/final/          # Verified iPhone 16 Pro & iPhone SE screenshots
```

---

## 🚀 Getting Started

### Prerequisites
- **Xcode 16+** (iOS 18.0+ SDK)
- **XcodeGen** (optional, only if modifying `project.yml`)

### Run in Xcode
```bash
git clone https://github.com/Dr-RishTheFish/Circuit99.git
cd Circuit99
open Circuit99.xcodeproj
```
Select the **Circuit99** scheme and an iOS 18.0+ Simulator (or your connected iPhone with your Development Team selected under **Signing & Capabilities**), then press **Cmd + R**.

### Run Pure-Swift Engine Tests
```bash
swift test --package-path Packages/Circuit99Engine
```
