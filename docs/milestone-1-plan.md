# Milestone 1: Core Gameplay Vertical Slice

**Goal:** Deliver a responsive, 60+ FPS playable Godot 4.8 prototype on the MSI Modern 15 B7M (Ryzen 7 7730U / Vega 8 iGPU) that nails the core *Rockstar*-inspired rally loop with our PC Keyboard + Mouse control scheme. Story, cutscenes, and final rigged 3D character art are deferred until gameplay feels great.

## Reference Docs
- Glossary: [CONTEXT.md](../CONTEXT.md)
- Decisions:
  - [ADR-0001: Hybrid Deterministic Ball Physics](./adr/0001-hybrid-deterministic-ball-physics.md)
  - [ADR-0002: Two-Phase KB+M Stroke & Footwork Controls](./adr/0002-two-phase-kbm-stroke-controls.md)
  - [ADR-0003: Godot 4 (GDScript) & Blender Stack](./adr/0003-godot4-gdscript-and-blender-stack.md)
  - [ADR-0004: Milestone 1 Simulation & Input Defaults](./adr/0004-milestone-1-simulation-and-input-defaults.md)
- Research: [Initial Research](./research/initial-research.md)

## Deliverables

1. **Godot 4.8 Project Scaffold & Regulation Court**
   - Renderer: `mobile` (fallback `gl_compatibility` if needed on Vega 8 iGPU).
   - Regulation-scale 3D table (`2.74 m × 1.525 m × 0.76 m`), net (`0.1525 m`), `40 mm` ball, and both player/AI using `simple_male_humanoid_body_-_by_jeanx.glb` (`1.85 m`, unrigged) with procedural posture (lean, sidestep tilt, dive lunge) and pivoted paddle.
   - Elevated behind-player dynamic camera with soft lateral tracking, Focus zoom punch, and torso silhouette fade when obstructing ball line-of-sight.

2. **Deterministic Ball Physics & Hybrid Shot Solver (Pure Logic + Headless Tests)**
   - Fixed-timestep integrator: gravity, quadratic air drag, Magnus force ($\mathbf{F}_M = S(\boldsymbol{\omega} \times \mathbf{v})$), swept table/edge/net collisions, and spin-coupled bounce friction.
   - Target-assisted ballistic shot solver taking aim line, timing window, stroke direction/speed/distance, spin chord vs. incoming spin (counterspin & mismatch error), shot mode (Drive / **Chop** / **Push** / **Flat Hit**), **Sweet Spot** bonus, and **Balance** penalty.
   - Headless GDScript test suite run via `Godot_v4.8-stable_win64_console.exe --headless`.

3. **Two-Phase KB+M Controls & Three-Tier Footwork**
   - `WASD` normal maneuver (subtle Strike Zone rim micro-align), double-tap `WASD` **Sidestep** (slight Balance cost; lateral `A`/`D` tilts **Strike Zone** toward **Sweet Spot** for expanded timing + bonus speed/spin), `WASD` + `Shift` **Dive** (heavy Balance cost + recovery lag + pop-up risk).
   - Free mouse aims facing & quarter-circle **Strike Zone**; holding spin buttons (LMB/RMB sidespin, Mouse4/Mouse5 top/backspin, rebindable for 2-button mice) or `E` (**Flat Hit**) triggers **Aim Lock** and reads mouse vertical **Stroke** (down→up attack, up→down **Chop**, `Q` **Push** where travel distance sets Short vs. Long Push depth and speed sets spin heaviness).
   - Unified mouse-stroke **Serve** (decoupled from solver so Rockstar-style timing meter can be swapped in if playtesting warrants it).
   - `Space` activates time-slowing **Focus Mode** fueled by rally Focus meter.

4. **Visual & Audio Readability**
   - Color-coded **Spin Aura** ring/trail on ball (plus Hardcore Mode toggle to hide spin colors).
   - Diegetic **Strike Zone** & **Sweet Spot** court projection with edge/over-swing/off-balance risk color & audio cues (replacing controller rumble).

5. **Playable Modes**
   - **Practice Mode (Ball Machine toggle):** Feed configurable spins/speeds/placements to tune stroke, chop, push, sidestep, and Sweet Spot feel.
   - **1v1 AI Match Mode:** Rallying AI opponent + 11-point table tennis rules (2-point serve rotation, let/net fault, deuce win-by-2).

## Scope Boundaries & Deferred Work
- **Single-Player Only for v1:** Keep the deterministic match simulation cleanly decoupled from input/AI/rendering so online PvP multiplayer (and a PvP-friendly **Focus Mode** rule) can be added after single-player is complete.
- **Deferred Past Milestone 1:** Story/rival campaign, cutscenes, final character rigging/art, and Hardcore Mode challenge ladder (though the **Spin Aura** toggle is wired in Milestone 1).

## Dev Tooling Ready
- Godot 4.8 + Blender 5.3 MCP servers configured globally (`godot`, `blender`).
- Workspace Godot 4 skills in `.agents/skills/` (`godot-best-practices`, `godot-code-gen`, `godot-scene-design`, `godot-shader`).
- Global `pstack` plugin installed (`/pstack:poteto-mode`, `/pstack:statechart`, `/pstack:tdd`, `/pstack:unslop`).
