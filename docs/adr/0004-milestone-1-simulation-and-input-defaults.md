# Set Milestone 1 simulation and input defaults

We lock eight concrete, reversible defaults so Milestone 1 implementation starts without guesswork while keeping simulation pure and single-player scope tight.

## Decisions

- **Mouse aiming mode.** Free cursor aiming projects the viewport mouse position directly onto the opponent half of the table to place the target marker and rotate player facing. Keeping the cursor visible lets players interact directly with the HUD mode bar, `[Tab]` Config drawer, and Practice shot selector without toggling pointer capture.
- **Windup versus Chop detection.** Slow pre-contact downward mouse motion during **Aim Lock** is treated as windup via turnaround tracking over a rolling `85 ms` microsecond velocity window. Vertical mouse velocity triggers an upward attack or a downward **Chop** when actively swiping through contact or releasing.
- **Input chords, Stances, and Footwork.** Superseded by ADR-0005 (`Q` latches Backhand Stance, `E` latches Forehand Stance, `R` latches Push Stance; holding `MB5`/`MB4`/`LMB`/`RMB`/`MMB` locks aim and swipes actively; Sidestep is removed in favor of fast configurable `WASD` movement plus `WASD + Shift` Dive; Reset moves to `Backspace`). Holding opposing spin buttons on the same axis cancels that axis to zero spin.
- **Player handedness and per-Stance Sweet Spots.** Milestone 1 defaults to right-handed players, shifting the **Strike Zone** and **Sweet Spot** to the right wing in Forehand Stance (`E`), the left wing in Backhand Stance (`Q`), and a wide dual-side zone in Push Stance (`R`).
- **Focus Mode mechanics.** Milestone 1 ships time-slowing **Focus Mode** only and defers Focus Shots. Pressing `Space` toggles **Focus Mode** when the Focus meter exceeds `8` percent (or anytime in Showcase), runs simulation time at `0.45` scale, and drains the meter until toggled off or empty.
- **Persisted in-game tuning (`GameConfig`).** Ten 1 to 10 sliders persist to `user://game_config.cfg` (Game Speed, Move Speed, Swipe Sensitivity, Timing Strictness, and six per-shot ball speed multipliers: Topspin Drive at calmer default `4`, Sidespin Drive, Chop, Push, Flat/Smash, and Serve).
- **Spin Aura color map.** Topspin uses orange (`#FF6B1A`), backspin uses cyan (`#00D4FF`), left sidespin uses magenta (`#E040FB`), and right sidespin uses lime green (`#64DD17`). Compound spin blends the active axis colors weighted by spin magnitude.
- **Simulation step rate, test runner, and folder layout.** Deterministic ball physics runs at a fixed `240 Hz` step (`dt = 1.0 / 240.0`) inside `res://src/sim/` using pure `RefCounted` classes with zero `Node`, `Input`, or rendering dependencies. Headless tests live in `res://tests/` and run with a zero-dependency GDScript runner (`res://tests/run_tests.gd`) invoked by `scripts/run-tests.ps1`. Scene nodes and adapters live under `res://src/scene/` and `res://scenes/`.
- **Godot console resolution.** `scripts/run-tests.ps1` checks the `GODOT_CONSOLE_PATH` environment variable first, then `PATH`, and falls back to `C:\Users\MODERN15\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`.

## Consequences

- Every default above is reversible by editing one constant resource or input map entry once playtesting begins.
- Isolating pure simulation in `res://src/sim/` lets headless tests run in under one second and keeps future online PvP rollback feasible.
