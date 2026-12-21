# Table Tennis Controls and Implemented Systems

## Modes

Switch modes directly using the top-left HUD Mode Bar (`Showcase` / `Practice` / `Human vs AI` / `AI vs AI`) or press `[M]` to cycle:

1. **Spin and Rig Showcase**: Inspect all 9 spin/physics shot presets, all 25 animations on the 44-bone shakehand rig (including `fh_push` and `bh_push`), live `RacketTiltModifier` spin angles, per-Stance Strike Zone previews (`Q` / `E` / `R`), and the `[L]` Zero-Spin comparison reference trajectory.
2. **Practice Mode**: Practice live footwork, latched Stance geometry, and active mouse-swipe timing using the top-right **Practice Shot Selector**:
   - **1-Shot (11)**: Practice any individual shot type on repeat (Topspin Loop, Heavy Backspin Chop, Left Sidespin Curve, Right Sidespin Curve, Topspin + Right Sidespin, Topspin + Left Sidespin, Backspin + Sidespin Chop, Short Ghost Push, Deep Long Push, Fast Flat Counter, and High Lob Smash).
   - **Combinations (5)**: Structured multi-shot drills (Falkenberg Footwork, Short Push to Deep Loop, Left & Right Sidespin Mix, Loop to Chop to High Smash, and All Shot Types Mix).
3. **Human vs AI Match**: Full ITTF-rules match (Best-of-5 or single 11-point game via `[O]`) with free `WASD` movement before and during serves, vertical 16+ cm serve toss, Let Serve detection, immediate out-of-play scoring with a 2.0-second post-point countdown while the ball settles, opponent world-space Shot + Spin pop-ups, Focus Mode slow-motion, selectable AI difficulty (`[T]`) and AI rubber playstyle (`[Y]`), live 3D court scoreboard, and 0.35x broadcast Instant Replay (`[K]`).
4. **AI vs AI Match**: Watch two AI archetypes rally under full ITTF rules and configured shot ball speeds (`[N]` toggles quickly between Human vs AI and AI vs AI).

## Latched Stances and Strike Zones

Press `Q`, `E`, or `R` to latch your readiness Stance until changed. The rendered faded white Strike Zone and faded green Sweet Spot match the exact reachable ellipse of the active Stance:

- **Forehand Stance (`E`, default)**: Right-wing Strike Zone with a small center overlap. Balls deep on the backhand wing are outside the zone unless you reposition with footwork or switch Stance.
- **Backhand Stance (`Q`)**: Left-wing Strike Zone with a small center overlap. Balls deep on the forehand wing are outside the zone.
- **Push Stance (`R`)**: Wide dual-side Strike Zone covering both wings. Automatically selects Forehand Push (`fh_push`) or Backhand Push (`bh_push`) based on ball side, strips forbidden Topspin (`MB5`) into a Flat Push, and maps short/slow swipes to Short Ghost Pushes and faster/longer swipes to Deep Long Pushes.

## Active Swipe, Footwork, and Serving

- **Fast Normal Footwork & Dive**: Move freely with `WASD` (crisp base speed scaled by the persisted `Move Speed 1-10` slider) and lunge with `WASD + Shift` for a desperate `Dive` (1.48x Strike Zone reach with Balance/Stamina cost). Press `Alt` for a first-step `Split-Step`.
- **Free Movement During Serving**: In `Human vs AI`, move freely with `WASD` while preparing your serve, during your serve toss (the ball tracks your live hand position behind the baseline), and while positioning to receive the AI's serve.
- **Opponent Shot + Spin Pop-Ups**: Whenever the opponent hits a return, serves, or feeds a Practice shot, a color-coded world-space pop-up displays the exact Shot Type and Spin Type (e.g. `DRIVE | TOP + RIGHT SIDE`, `CHOP | HEAVY BACKSPIN`, `SERVE (SHORT) | BACKSPIN`), hidden automatically in Hardcore Mode (`[H]`).
- **2.0-Second Post-Point Advance**: Points resolve immediately on double bounces, faults, balls dropping below play level outside the table, balls exiting court bounds, or balls settling on the table, then advance to the next serve exactly 2.0 seconds later while the ball naturally settles. The 3D scoreboard and HUD switch cleanly between `PLAYER POINT!` / `AI POINT!` and `YOUR SERVE` / `AI SERVING` (keeping `DEUCE` visible at 10-10).
- **Spin Chords** (Hold = Aim Lock; Active Swipe or Release = Contact; No Auto-Hit):
  - `MB5` (`XBUTTON2`): Topspin
  - `MB4` (`XBUTTON1`): Backspin
  - `LMB`: Left Sidespin
  - `RMB`: Right Sidespin
  - `MMB`: Flat (neutralizes vertical spin)
  - Any mouse spin button (or `Enter`) initiates the player's serve toss when waiting to serve in `Human vs AI`.
- **Swipe Direction & Speed**: Upward swipe attacks (`DRIVE` / `FLAT_HIT`, stripping forbidden Backspin); downward swipe chops (`CHOP`, stripping forbidden Topspin). Swipe speed is measured over a rolling 85 ms window in `px/sec` (`SLOW`, `MED`, `FAST`).
- **Configurable Shot Ball Speeds (`[Tab]`)**: All 10 configuration dials persist in `user://game_config.cfg`: Core Controls (`Game Speed`, `Move Speed`, `Swipe Sensitivity`, `Timing Strictness`) and Ball Speeds by Shot Type (`Topspin Drive` calmer default 4/10, `Sidespin Drive`, `Chop`, `Push`, `Flat / Smash`, and `Serve`) plus a `Reset Defaults` button.

## Controls

| Action | Key / Input |
| :--- | :--- |
| Switch Mode (Showcase / Practice / Human vs AI / AI vs AI) | HUD Mode Bar or `M` |
| Toggle 2-Column Gameplay Config Drawer (Core Controls + Ball Speeds by Shot Type + Live Input Assessment) | `Tab` or HUD `Config [Tab]` button |
| Adjust Game Speed (1 to 10, persisted) | `-` / `=` or Config Drawer Slider |
| Adjust Move Speed & Per-Shot Ball Speeds (1 to 10, persisted) | Config Drawer (`Tab`) |
| Latch Backhand Stance | `Q` |
| Latch Forehand Stance | `E` |
| Latch Wide Dual-Side Push Stance | `R` |
| Reset Match / Replay Showcase Shot / Fire Practice Feed | `Backspace` |
| Fast Footwork (also free before & during Serve) | `W A S D` |
| Desperate Dive (1.48x Strike Zone reach, high balance and stamina cost) | `W A S D` + `Shift` |
| Split-Step (first-step acceleration burst) | `Alt` |
| Aim Target on Opponent Table | Mouse Move |
| Serve Toss (when waiting to serve in Human vs AI) | Any Mouse Button (`LMB` / `RMB` / `MMB` / `MB4` / `MB5`) or `Enter` |
| Spin Chords + Active Swipe / Release to Strike | `MB5` Top / `MB4` Back / `LMB` Left / `RMB` Right / `MMB` Flat |
| Focus Mode (0.45x slow-motion + FOV zoom, charged by Sweet Spot hits) | `Space` |
| Select Practice Single Shots & Combinations | Top-Right Practice Panel, `X`, or `1`-`9` |
| Cycle Player Rubber Archetype (All-Round / Tacky Looper / Speed Smasher / Long-Pips Chopper) | `P` |
| Cycle Serve Style (Pendulum Sidespin / Short Backspin / Fast Long Topspin) | `V` |
| Cycle AI Difficulty (Rookie / Club / Pro) | `T` |
| Cycle AI Playstyle Archetype | `Y` |
| Toggle Best-of-5 vs Single 11-Point Game | `O` |
| Toggle Human vs AI / AI vs AI | `N` |
| Toggle Quick Controls Help Card | `F1` |
| 0.35x Slow-Motion Broadcast Instant Replay | `K` |
| Cycle Camera (Behind Player / Side Broadcast / Top-Down / Racket Close-Up) | `C` |
| Toggle Zero-Spin Reference Curve (Showcase) | `L` |
| Toggle Hardcore Mode (hides Strike Zone, Sweet Spot, Spin Aura, and all pop-ups) | `H` |
| Toggle Ghost Trail | `G` |
| Mute / Unmute Procedural Audio SFX | `U` |
| Inspect All 25 Rig Actions (Showcase) | `[` and `]` |
| Manual Spin Tilt Inspection (Showcase) | Arrow Keys / `0` / `B` |
