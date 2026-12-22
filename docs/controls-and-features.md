# Table Tennis Controls and Implemented Systems

## Play the latest edits on Windows

Save your changes, close the previous game window, then double-click `Play.cmd` in the project folder. From PowerShell in that folder, run `.\Play.cmd`. The launcher refreshes imported assets and starts the saved Godot project. Blender edits require exporting the updated GLB first.

## Reading spin

In Practice and Human vs AI, hold a spin button as the ball approaches. Release a held spin button after the bounce while the ball is in reach to swing once. Release all remaining buttons before you prepare another shot. The yellow ring projects your mouse onto the far half of the table and stays at your aim through opponent shots.

Longer holds add brush. With good balance, Charge reaches 100% in 0.40 seconds on the player clock. Poor balance limits charge. A flat block keeps its compact swing. Hardcore hides the charge display. The release determines timing. Press early to build charge, then release near your sweet spot to hit. The dot and popup show the ball-surface contact point and elapsed simulation time since bounce or toss.

The bounce bar points in the direction spin changes the rebound compared with a spinless ball at the same impact. A longer bar means a larger change. Topspin carries forward and stays lower. Backspin checks forward speed. A tilted spin axis can kick the ball sideways.

In Practice, compare a compact middle-button block with a charged MB5 drive against the same backspin feed. The block can drop into the net. A stronger upward brush helps lift the return. Against incoming topspin, a passive block or open push can pop up. Spin mismatch callouts show the direction the rubber deflected the ball.

## Modes

Switch modes directly using the top-left HUD Mode Bar (`Showcase` / `Practice` / `Human vs AI` / `AI vs AI`) or press `[M]` to cycle:

1. **Spin and Rig Showcase**: Inspect all 9 spin and physics shot presets, all 25 animations on the 44-bone shakehand rig (including `fh_push` and `bh_push`), live `RacketTiltModifier` spin angles, physical contact arm reach and face-normal alignment, transient 3D contact-plane visuals, per-Stance Strike Zone previews (`Q` / `E` / `R`), and the `[L]` Zero-Spin comparison reference trajectory.
2. **Practice Mode**: Practice live footwork, latched Stance geometry, and spin charge timing using the top-right **Practice Shot Selector**:
   - **1-Shot (11)**: Practice any individual shot type on repeat (Topspin Loop, Heavy Backspin Chop, Left Sidespin Curve, Right Sidespin Curve, Topspin + Right Sidespin, Topspin + Left Sidespin, Backspin + Sidespin Chop, Short Ghost Push, Deep Long Push, Fast Flat Counter, and High Lob Smash).
   - **Combinations (5)**: Structured multi-shot drills (Falkenberg Footwork, Short Push to Deep Loop, Left & Right Sidespin Mix, Loop to Chop to High Smash, and All Shot Types Mix).
3. **Human vs AI Match**: Full ITTF-rules match (Best-of-5 or single 11-point game via `[O]`) with free `WASD` movement before and during serves, vertical 16+ cm serve toss, Let Serve detection, immediate out-of-play scoring with a 2.0-second post-point countdown while the ball settles, opponent world-space Shot + Spin pop-ups, Focus Mode slow-motion, selectable AI difficulty (`[T]`) and AI rubber playstyle (`[Y]`), live 3D court scoreboard, and 0.35x broadcast Instant Replay (`[K]`).
4. **AI vs AI Match**: Watch two AI archetypes rally under full ITTF rules and configured shot ball speeds (`[N]` toggles quickly between Human vs AI and AI vs AI).

## Latched Stances and Strike Zones

Press `Q`, `E`, or `R` to latch your readiness Stance until changed. The rendered faded white Strike Zone and faded green Sweet Spot match the exact reachable ellipse of the active Stance:

- **Forehand Stance (`E`, default)**: Right-wing Strike Zone with a small center overlap. Balls deep on the backhand wing are outside the zone unless you reposition with footwork or switch Stance.
- **Backhand Stance (`Q`)**: Left-wing Strike Zone with a small center overlap. Balls deep on the forehand wing are outside the zone.
- **Push Stance (`R`)** covers both wings. Aim toward the bottom of the screen for a short push and the top for a deep push. The yellow ring shows the intended first bounce. Hold `MB4` for backspin. Start earlier for a heavier push at the same target. `MB5` alone requests a neutral push. Racket friction can still impart spin.

## Held shots, footwork and serving

- **Fast Normal Footwork & Dive**: Move freely with `WASD` (crisp base speed scaled by the persisted `Move Speed 1-10` slider) and lunge with `WASD + Shift` for a desperate `Dive` (1.48x Strike Zone reach with Balance/Stamina cost). Press `Alt` for a first-step `Split-Step`.
- **Free Movement During Serving**: In `Human vs AI`, move freely with `WASD` while preparing your serve, during your serve toss (the ball tracks your live hand position behind the baseline), and while positioning to receive the AI's serve.
- **Opponent Shot + Spin Pop-Ups**: Whenever the opponent hits a return, serves, or feeds a Practice shot, a color-coded world-space pop-up displays the exact Shot Type and Spin Type (e.g. `DRIVE | TOP + RIGHT SIDE`, `CHOP | HEAVY BACKSPIN`, `SERVE (SHORT) | BACKSPIN`), hidden automatically in Hardcore Mode (`[H]`).
- **2.0-Second Post-Point Advance**: Points resolve immediately on double bounces, faults, balls dropping below play level outside the table, balls exiting court bounds, or balls settling on the table, then advance to the next serve exactly 2.0 seconds later while the ball naturally settles. The 3D scoreboard and HUD switch cleanly between `PLAYER POINT!` / `AI POINT!` and `YOUR SERVE` / `AI SERVING` (keeping `DEUCE` visible at 10-10).
- **Spin chords** combine the buttons held at contact.
  - `MB5` (`XBUTTON2`): Topspin
  - `MB4` (`XBUTTON1`): Backspin
  - `LMB`: Left Sidespin
  - `RMB`: Right Sidespin
  - `MMB`: Flat (neutralizes vertical spin)
  - Any mouse spin button (or `Enter`) initiates the player's serve toss when waiting to serve in `Human vs AI`.
- **Chopping**. Select `E` for forehand or `Q` for backhand. Hold `MB4` early for heavy backspin or start closer to contact for a lighter chop. Add `LMB` or `RMB` for sidespin. Aim deeper for a longer return. Switch to `R` for a push.
- **Physical Contact, Auto Racket Angle, and 3D Contact Plane**:
  - Every shot resolves as an impulse between the ball and a moving, oriented racket face. Contact height, timing error, swing speed, incoming spin, and rubber friction decide launch speed, arc, and spin.
  - **Auto Racket Angle (`[Tab]`, default `ON`)**: When `ON (Auto Pitch)`, the solver searches face pitch per shot so the ball clears the net toward the aim depth while swing speed, timing error, and incoming spin still apply. When `OFF (Manual Fixed)`, face pitch uses the stroke's nominal angle plus the spin chord offset, so contact height and timing alone decide whether the shot clears the net or sails long. The AI always uses `ON`.
  - **Contact Frame Sync and 3D Contact-Plane Flash**: At impact, the player rig seeks the stroke animation to its contact frame, reaches the right arm to the ball's contact height, and aligns the striking rubber face to the simulated `face_normal`. Outside Hardcore Mode (`[H]`), a transient 3D contact-plane flash renders at the contact point with an oval blade plane, a face-normal pointer (emerald-cyan for Auto Pitch `ON`, warm amber for Manual `OFF`), and a tangent brush arrow showing upward topspin brush or downward chop slice.
- **Ball Pace vs Game Speed (`[Tab]`)**:
  - **Ball Pace (`1-10`, default `5/10` = `0.67x`)**: Scales only the ball's simulation clock (`0.40x` at level 1 to `1.00x` real-time physics at level 10) while keeping player footwork speed untouched.
  - **Game Speed (`1-10`, default `6/10`)**: Scales the entire simulation, including player movement, animations, and ball flight.
- **Configurable Gameplay Dials (`[Tab]`)**: All 13 configuration settings persist in `user://game_config.cfg`: Core Controls (`Game Speed`, `Ball Pace`, `Auto Racket Angle`, `Move Speed`, `Timing Strictness`), Spin Impact (`Table` and `Racket`), and Ball Speeds by Shot Type (`Topspin Drive` default 7/10, `Sidespin Drive`, `Chop`, `Push`, `Flat / Smash`, and `Serve`), plus a `Reset Defaults` button. Table spin impact defaults to 2.50x and racket spin impact defaults to 2.00x. Raise either slider for a stronger rebound change or set it to zero to remove the influence of incoming spin at that contact. F1 opens Controls. Both menus pause play.

## Controls

| Action | Key / Input |
| :--- | :--- |
| Switch Mode (Showcase / Practice / Human vs AI / AI vs AI) | HUD Mode Bar or `M` |
| Open Settings (gameplay, shot speeds, and spin impact) | `Tab` or HUD `Settings [Tab]` button |
| Adjust Game Speed (1 to 10, persisted) | `-` / `=` or Config Drawer Slider |
| Adjust Ball Pace (1 to 10, ball-only clock, persisted) | Settings (`Tab`) |
| Toggle Auto Racket Angle (`ON (Auto Pitch)` / `OFF (Manual Fixed)`, persisted) | Settings (`Tab`) |
| Adjust Move Speed & Per-Shot Ball Speeds (1 to 10, persisted) | Settings (`Tab`) |
| Latch Backhand Stance | `Q` |
| Latch Forehand Stance | `E` |
| Latch Wide Dual-Side Push Stance | `R` |
| Reset Match / Replay Showcase Shot / Fire Practice Feed | `Backspace` |
| Fast Footwork (also free before & during Serve) | `W A S D` |
| Desperate Dive (1.48x Strike Zone reach, high balance and stamina cost) | `W A S D` + `Shift` |
| Split-Step (first-step acceleration burst) | `Alt` |
| Aim Target on Opponent Table | Mouse Move |
| Serve Toss (press Enter or release a spin button on your turn) | Any Mouse Button (`LMB` / `RMB` / `MMB` / `MB4` / `MB5`) or `Enter` |
| Hold to charge, release to swing | `MB5` Top / `MB4` Back / `LMB` Left / `RMB` Right / `MMB` Flat |
| Focus Mode (0.45x slow-motion + FOV zoom, charged by Sweet Spot hits) | `Space` |
| Select Practice Single Shots & Combinations | Top-Right Practice Panel, `X`, or `1`-`9` |
| Cycle Player Rubber Archetype (All-Round / Tacky Looper / Speed Smasher / Long-Pips Chopper) | `P` |
| Cycle Serve Style (Pendulum Sidespin / Short Backspin / Fast Long Topspin) | `V` |
| Cycle AI Difficulty (Rookie / Club / Pro) | `T` |
| Cycle AI Playstyle Archetype | `Y` |
| Toggle Best-of-5 vs Single 11-Point Game | `O` |
| Toggle Human vs AI / AI vs AI | `N` |
| Open Controls | `F1` |
| 0.35x Slow-Motion Broadcast Instant Replay | `K` |
| Cycle Camera (Behind Player / Side Broadcast / Top-Down / Racket Close-Up) | `C` |
| Toggle Zero-Spin Reference Curve (Showcase) | `L` |
| Toggle Hardcore Mode (hides Strike Zone, Sweet Spot, Spin Aura, contact plane, and pop-ups) | `H` |
| Toggle Ghost Trail | `G` |
| Mute / Unmute Procedural Audio SFX | `U` |
| Inspect All 25 Rig Actions (Showcase) | `[` and `]` |
| Manual Spin Tilt Inspection (Showcase) | Arrow Keys / `0` / `B` |
