# Table Tennis Controls and Implemented Systems

## Modes

Press `[M]` to cycle between the three modes:

1. **Spin and Rig Showcase**: Inspect all 9 spin/physics shot presets, all 25 animations on the 44-bone shakehand rig (including `fh_push` and `bh_push`), live `RacketTiltModifier` spin angles, per-Stance Strike Zone previews (`Q` / `E` / `R`), and the `[L]` Zero-Spin comparison reference trajectory.
2. **Ball Machine Practice and Pro Drills**: Practice live footwork, latched Stance geometry, active mouse-swipe timing, and 5 structured pro drills (`[X]`): Falkenberg Footwork, Short-Long Push-Loop, Sidespin Hook and Kick, Lob and Kill Smash, and Chaos Off-Balance Survival.
3. **1v1 AI Rally Match**: Full ITTF-rules match (Best-of-5 or single 11-point game via `[O]`) with legal own-side-bounce serves, vertical 16+ cm serve toss, Let Serve detection, Focus Mode slow-motion, selectable AI difficulty (`[T]`) and AI rubber playstyle (`[Y]`), live 3D court scoreboard, and 0.35x broadcast Instant Replay (`[K]`).

## Latched Stances and Strike Zones

Press `Q`, `E`, or `R` to latch your readiness Stance until changed. The rendered faded white Strike Zone and faded green Sweet Spot match the exact reachable ellipse of the active Stance:

- **Forehand Stance (`E`, default)**: Right-wing Strike Zone with a small center overlap. Balls deep on the backhand wing are outside the zone unless you pivot with footwork or switch Stance.
- **Backhand Stance (`Q`)**: Left-wing Strike Zone with a small center overlap. Balls deep on the forehand wing are outside the zone.
- **Push Stance (`R`)**: Wide dual-side Strike Zone covering both wings. Automatically selects Forehand Push (`fh_push`) or Backhand Push (`bh_push`) based on ball side, strips forbidden Topspin (`MB5`) into a Flat Push, and maps short/slow swipes to Short Ghost Pushes and faster/longer swipes to Deep Long Pushes.

## Active Swipe and 5-Button Mouse Spin Chords

Holding any spin mouse button locks aim (`Aim Lock`) without auto-hitting. Contact triggers only when you execute an active swipe (crossing vertical travel and speed thresholds) or release the last held spin button. Swinging when the ball is outside your active Strike Zone whiffs with short recovery.

- **Spin Chords** (combine vertical + horizontal freely; opposing buttons on the same axis cancel):
  - `MB5` (`XBUTTON2`): Topspin
  - `MB4` (`XBUTTON1`): Backspin
  - `LMB`: Left Sidespin (also initiates serve toss when waiting to serve)
  - `RMB`: Right Sidespin
  - `MMB`: Flat (neutralizes vertical spin)
- **Swipe Direction Rules** (Forehand and Backhand Stances):
  - **Down-to-Up or Neutral**: Attacking Drive or Flat Hit/Smash. Holding `MB4` Backspin during an upward Attack strips backspin to `0.0`.
  - **Up-to-Down**: Defensive Chop. Holding `MB5` Topspin during a downward Chop strips topspin to `0.0`.
- **Swipe Speed**: Measured over a rolling 85 ms window in pure `px/sec` (independent of hold time and FPS) with distinct `SLOW` (touch loop / short push), `MED` (rally drive), and `FAST` (power flick / smash) bands.
- **Early Rise Timing**: Contacting the ball `ON_THE_RISE` narrows Clean and Sweet Spot timing windows sharply (`~0.46x` at default Strictness 6) compared to `AT_APEX`.

## Controls

| Action | Key / Input |
| :--- | :--- |
| Switch Mode (Showcase / Ball Machine / 1v1 AI) | `M` |
| Toggle Collapsible Gameplay Config Drawer (Game Speed, Swipe Sensitivity, Timing Strictness, Live Input Assessment) | `Tab` or HUD `Config [Tab]` button |
| Adjust Game Speed (1 to 10, persisted) | `-` / `=` or Config Drawer Slider |
| Latch Backhand Stance | `Q` |
| Latch Forehand Stance | `E` |
| Latch Wide Dual-Side Push Stance | `R` |
| Reset Match / Replay Showcase Shot / Fire Machine Feed | `Backspace` |
| Footwork Step | `W A S D` |
| Explosive Sidestep (tilts and widens Sweet Spot) | Double-tap `W A S D` |
| Desperate Dive (1.48x Strike Zone reach, high balance and stamina cost) | `W A S D` + `Shift` |
| Split-Step (first-step acceleration burst) | `Alt` |
| Aim Target on Opponent Table | Mouse Move |
| Serve Toss (when waiting to serve in Match Mode) | `LMB` or `Enter` |
| Spin Chords + Active Swipe / Release to Strike | `MB5` Top / `MB4` Back / `LMB` Left / `RMB` Right / `MMB` Flat |
| Focus Mode (0.45x slow-motion + FOV zoom, charged by Sweet Spot hits) | `Space` |
| Cycle Player Rubber Archetype (All-Round / Tacky Looper / Speed Smasher / Long-Pips Chopper) | `P` |
| Cycle Serve Style (Pendulum Sidespin / Short Backspin / Fast Long Topspin) | `V` |
| Cycle AI Difficulty (Rookie / Club / Pro) | `T` |
| Cycle AI Playstyle Archetype | `Y` |
| Cycle Ball Machine Drill | `X` |
| Toggle Best-of-5 vs Single 11-Point Game | `O` |
| Toggle AI vs AI Exhibition Demo (Match Mode) | `N` |
| Toggle Quick Controls Help Card | `F1` |
| 0.35x Slow-Motion Broadcast Instant Replay | `K` |
| Cycle Camera (Behind Player / Side Broadcast / Top-Down / Racket Close-Up) | `C` |
| Toggle Zero-Spin Reference Curve (Showcase) | `L` |
| Toggle Hardcore Mode (hides Strike Zone, Sweet Spot, Spin Aura, and callouts) | `H` |
| Toggle Ghost Trail | `G` |
| Mute / Unmute Procedural Audio SFX | `U` |
| Inspect All 25 Rig Actions (Showcase) | `[` and `]` |
| Manual Spin Tilt Inspection (Showcase) | Arrow Keys / `0` / `B` |
