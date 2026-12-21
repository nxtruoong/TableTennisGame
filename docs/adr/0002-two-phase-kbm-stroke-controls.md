---
status: superseded by ADR-0005
---

# Use Two-Phase Aim-Lock Mouse Strokes and Three-Tier Footwork for PC Controls

Rather than translating *Rockstar Games Presents Table Tennis*'s gamepad button-charge controls directly to PC—or mapping raw 2D mouse movement to a free-floating 3D paddle—we adopt a PC-native **Two-Phase Aim-Lock** control scheme: free mouse movement rotates facing and the quarter-circle **Strike Zone**, while holding any spin chord (Left/Right Click for sidespin, Mouse4/Mouse5 for top/backspin) or `E` (Flat Hit) locks aim and turns vertical mouse motion into a directional **Stroke** (down-to-up for attacking strokes/drives, up-to-down for **Chops**; `Q` enters **Push** mode where stroke travel controls Short vs. Long Push depth). Footwork uses a three-tier **Balance** system (`WASD` normal maneuver, double-tap `WASD` **Sidestep** with Strike Zone tilt toward the **Sweet Spot**, and `WASD` + `Shift` **Dive** with heavy Balance loss), with `Space` triggering **Focus Mode**.

## Considered Options

- **Separated Axes (Mouse X = Aim, Mouse Y = Stroke)**: Rejected because continuous simultaneous aiming and vertical swinging makes intentional aim commitment less distinct than Two-Phase Lock.
- **Free 2D Vector Flick**: Rejected because flick direction conflicts with pre-aiming the Strike Zone and causes upward mouse drift over long rallies.
- **Two-Phase Aim-Lock + Directional Vertical Stroke (Chosen)**: Preserves deliberate pre-aiming, maps physical stroke speed/distance/direction cleanly to Drives, Chops, Pushes, and Flat Hits, and keeps left-hand ergonomics uncluttered.

## Consequences

- Input detection must distinguish stroke direction *through the contact window* (down-to-up vs. up-to-down) so winding up doesn't accidentally fire a Chop.
- Because Mouse4/Mouse5 side buttons are used for Topspin/Backspin, all spin inputs must remain rebindable (with an optional keyboard/scroll fallback for standard 2-button mice).
- Both **Balance** recovery and **Sweet Spot** expansion become core gameplay tuning parameters rather than cosmetic animations.
