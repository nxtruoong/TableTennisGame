---
status: accepted
---

# Use latched Q/E/R stances, 5-button mouse spin chords, and active swipe timing

We supersede ADR-0002's stateless chord mapping and update ADR-0004's input defaults to a latched Stance model with active velocity-driven mouse swipes. Pressing `Q` (Backhand Stance), `E` (Forehand Stance, default), or `R` (Push Stance) latches the player's readiness posture until changed, reshaping the Strike Zone and Sweet Spot per Stance. Holding any mouse spin button (`MB5` Topspin, `MB4` Backspin, `LMB` Left Sidespin, `RMB` Right Sidespin, `MMB` Flat, or chords) locks aim without auto-hitting, and contact triggers only on an active live swipe or button release using pure windowed `px/sec` velocity.

## Considered Options

- **Keep stateless Two-Phase chords (ADR-0002)**: Rejected because auto-detecting forehand vs backhand and auto-firing on hold removed intentional stance commitment and made Early Rise Counters effortless.
- **LMB-only swipe with toggled spin selection**: Rejected because holding spin buttons directly on a 5-button mouse preserves fast compound spin chords (`MB5 + RMB`) during rallies.
- **Latched Q/E/R Stances with active swipe timing (Chosen)**: Gives Forehand, Backhand, and Push distinct Strike Zone geometry, enforces physically legal spin-direction pairings, and separates slow touch swipes from fast power flicks.

## Consequences

- Forehand (`E`) and Backhand (`Q`) use wing-shifted Strike Zones with small center overlap; wrong-wing balls are unreachable unless the player pivots with footwork or switches Stance. Swipe direction (down-to-up Attack vs up-to-down Chop) wins and zeroes any forbidden vertical spin axis.
- Push (`R`) projects a wider dual-side Strike Zone covering both wings, strips `MB5` Topspin to a Flat Push, and auto-selects dedicated `fh_push` or `bh_push` rig animations based on ball side while `RacketTiltModifier` applies spin tilt.
- Swinging outside the active Strike Zone whiffs with short recovery, and `ON_THE_RISE` narrows clean and sweet timing windows sharply (`~0.50x`, tunable in-game).
- A collapsible `[Tab]` Config drawer exposes persisted 1 to 10 sliders for Game Speed, Mouse Swipe Sensitivity, and Timing Strictness alongside live mouse button and swipe speed readouts. Reset moves from `R` to `Backspace`.
