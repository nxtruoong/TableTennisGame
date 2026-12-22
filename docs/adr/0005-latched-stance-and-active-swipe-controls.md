---
status: accepted
---

> Swipe timing superseded by [held spin controls](../controls-and-features.md).

# Use latched Q/E/R stances, 5-button mouse spin chords, and active swipe timing

We supersede ADR-0002's stateless chord mapping and update ADR-0004's input defaults to a latched Stance model with active velocity-driven mouse swipes. Pressing `Q` (Backhand Stance), `E` (Forehand Stance, default), or `R` (Push Stance) latches the player's readiness posture until changed, reshaping the Strike Zone and Sweet Spot per Stance. Holding any mouse spin button (`MB5` Topspin, `MB4` Backspin, `LMB` Left Sidespin, `RMB` Right Sidespin, `MMB` Flat, or chords) locks aim without auto-hitting, and contact triggers only on an active live swipe or button release using pure windowed `px/sec` velocity.

## Considered Options

- **Keep stateless Two-Phase chords (ADR-0002)**: Rejected because auto-detecting forehand vs backhand and auto-firing on hold removed intentional stance commitment and made Early Rise Counters effortless.
- **LMB-only swipe with toggled spin selection**: Rejected because holding spin buttons directly on a 5-button mouse preserves fast compound spin chords (`MB5 + RMB`) during rallies.
- **Latched Q/E/R Stances with active swipe timing (Chosen)**: Gives Forehand, Backhand, and Push distinct Strike Zone geometry, enforces physically legal spin-direction pairings, and separates slow touch swipes from fast power flicks.

## Consequences

- Forehand (`E`) and Backhand (`Q`) use wing-shifted Strike Zones with small center overlap; wrong-wing balls are unreachable unless the player pivots with footwork or switches Stance. Swipe direction (down-to-up Attack vs up-to-down Chop) wins and zeroes any forbidden vertical spin axis.
- Push (`R`) projects a wider dual-side Strike Zone covering both wings, strips `MB5` Topspin to a Flat Push, and auto-selects dedicated `fh_push` or `bh_push` rig animations based on ball side while `RacketTiltModifier` applies spin tilt.
- Swinging outside the active Strike Zone whiffs with short recovery, and `ON_THE_RISE` narrows clean and sweet timing windows sharply (`~0.46x` at default Strictness `6`, tunable in-game).
- Sidestep is removed in favor of two-tier footwork: faster normal `WASD` movement (`NORMAL_MAX_SPEED = 3.85 m/s`, scaled by a persisted `Move Speed 1-10` dial) plus `WASD + Shift` Dive (`1.48x` Strike Zone reach with heavy Balance/Stamina cost). Players move freely with `WASD` before and during serving, and any mouse spin button or `Enter` launches the player's serve.
- Points resolve immediately when a ball double-bounces, faults, drops below `TABLE_HEIGHT - 0.18` outside table XZ, leaves court bounds, or settles on the table, then advance to the next point `2.0` seconds later while the ball naturally settles.
- A collapsible two-column `[Tab]` Config drawer exposes ten persisted 1 to 10 sliders (Core Controls: Game Speed, Move Speed, Swipe Sensitivity, Timing Strictness; Ball Speeds by Shot Type: Topspin Drive at calmer default `4`, Sidespin Drive, Chop, Push, Flat/Smash, Serve), a `Reset Defaults` action, and live mouse-button and swipe speed readouts. Reset moves from `R` to `Backspace`.
