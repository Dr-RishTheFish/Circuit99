# Circuit 99 — UI implementation reference (V0.1)

The master PNG is the approved direction. Individual screen PNGs are crops, not production assets. The two original screenshots are secondary references; their old arcade content and name are superseded by Circuit 99. Implement native SwiftUI/vector views, not screenshot backgrounds. No Stitch required.

## Visual language
Luxury Art Deco elevator meets scientific instrumentation. Portrait iPhone, safe areas, adaptive layout, restrained metallic texture, generous whitespace. Serif display headings, tracked sans-serif labels, monospaced numerical values. Use system fonts. The circuit is the hero. No generic dashboards, mascots or excessive glow.

## Screen contract
- Elevator: CIRCUIT wordmark, large serif 99, amber floor indicator, symmetric brushed brass doors, ASCEND, progress, discreet directory/settings access. Doors animate open/closed; honor Reduce Motion.
- Directory: The Tower, four-column circular floor buttons, 01–99, scrollable. Distinguish completed, current, locked and future unavailable using text/accessibility labels as well as color. Floors 11–99 unavailable in V0.1.
- Challenge: floor label, optional elapsed timer, topic title, one-line instruction, large accurate schematic, relevant input controls, hint, primary submit button. Support numeric input as well as sliders. Show units. Wrong answers allow retries. Use live readouts only when appropriate to learning objective.
- Completion: Cleared., earned stars, concise worked solution, formula, NEXT FLOOR and REPLAY FLOOR. Floor 10 leads to Workshop complete rather than unavailable floor 11. Never claim mastery from a single answer.
- Settings: sound, haptics, reduced motion, reset progress with confirmation. Native modal sheet using same palette.
- States: idle, editing, correct, incorrect, hint expanded, paused, completed, locked/unavailable. Use explicit text/icons in addition to color. Keep controls accessible (44pt minimum touch targets), support Dynamic Type and VoiceOver.

## Initial floor content and interaction
| Floor | Topic | UI interaction |
|---|---|---|
| 01 | Ohm's law | 12 V ideal source, adjustable resistor; target 3 A, answer 4 ohms |
| 02 | Series circuits | Two resistors in series, equivalent resistance numeric entry |
| 03 | Parallel circuits | Two parallel branches, equivalent resistance numeric entry |
| 04 | Electrical power | Select/configure a resistor for a target power |
| 05 | Voltage divider | Adjust resistor values for target output voltage, no load assumed |
| 06 | KCL | Junction with labeled signed current arrows, missing current entry |
| 07 | KVL | Closed loop, marked polarities, missing voltage drop entry |
| 08 | Mixed circuits | Series-parallel network, equivalent resistance entry |
| 09 | Circuit repair | Select and replace an incorrect component |
| 10 | Restore the Workshop | Multi-step challenge combining prior concepts |

All diagrams and generated problems must match deterministic Swift models; validate units, sign conventions, solvability and tolerances. These are UI specifications, not a full mathematical implementation. Reuse shared challenge layout and component renderer. Keep daily challenge, rankings, accounts and remaining floors out of V0.1, but preserve extensibility.

## Implementation notes
Use SwiftUI, Canvas/Path for schematics, native controls, local persistence, system haptics. Suggested spacing: 8/12/16/24/32pt, outer padding 24pt, primary button height 56pt, corner radius 12pt, floor buttons circular. Adapt to screen and text size rather than hardcoding pixel coordinates. No need to import external font files or trace raster text. Use the PNG for visual comparison against simulator screenshots. Exact layout details are proposed defaults, subject to testing.
