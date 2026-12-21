# Set Milestone 1 simulation and input defaults

We lock eight concrete, reversible defaults so Milestone 1 implementation starts without guesswork while keeping simulation pure and single-player scope tight.

## Decisions

- **Mouse aiming mode.** Free aiming uses captured relative mouse motion (`MOUSE_MODE_CAPTURED`) to rotate facing yaw and the **Strike Zone** arc. This avoids screen-edge clamping during rallies.
- **Windup versus Chop detection.** Downward mouse motion before the ball enters the **Strike Zone** contact window counts as backswing windup. Vertical mouse velocity triggers an upward attack or a downward **Chop** only inside the contact window.
- **Input chords and Aim Lock cancel.** Holding `Q` modifies a spin chord into a **Push** or locks aim as a neutral **Push** when held alone. Releasing **Aim Lock** before ball contact cancels the swing cleanly. Holding opposing spin buttons on the same axis cancels that axis to zero spin. Default two-button mouse fallbacks bind `R` to topspin and `F` to backspin alongside Mouse5 and Mouse4.
- **Player handedness.** Milestone 1 defaults to right-handed players, placing the **Sweet Spot** on the right pocket of the **Strike Zone**.
- **Focus Mode mechanics.** Milestone 1 ships time-slowing **Focus Mode** only and defers Focus Shots. Pressing `Space` toggles **Focus Mode** when the Focus meter is at least 33 percent full, runs simulation time at `0.45` scale, and drains the meter until toggled off or empty.
- **Spin Aura color map.** Topspin uses orange (`#FF6B1A`), backspin uses cyan (`#00D4FF`), left sidespin uses magenta (`#E040FB`), and right sidespin uses lime green (`#64DD17`). Compound spin blends the active axis colors weighted by spin magnitude.
- **Simulation step rate, test runner, and folder layout.** Deterministic ball physics runs at a fixed `240 Hz` step (`dt = 1.0 / 240.0`) inside `res://src/sim/` using pure `RefCounted` classes with zero `Node`, `Input`, or rendering dependencies. Headless tests live in `res://tests/` and run with a zero-dependency GDScript runner (`res://tests/run_tests.gd`) invoked by `scripts/run-tests.ps1`. Scene nodes and adapters live under `res://src/scene/` and `res://scenes/`.
- **Godot console resolution.** `scripts/run-tests.ps1` checks the `GODOT_CONSOLE_PATH` environment variable first, then `PATH`, and falls back to `C:\Users\MODERN15\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`.

## Consequences

- Every default above is reversible by editing one constant resource or input map entry once playtesting begins.
- Isolating pure simulation in `res://src/sim/` lets headless tests run in under one second and keeps future online PvP rollback feasible.
