# Initial Research: Rockstar-Style PC Table Tennis Game

*Hardware detected on dev machine (MSI Modern 15 B7M):* AMD Ryzen 7 7730U (8C/16T), AMD Radeon Graphics (Vega 8 iGPU, no discrete GPU), 15.4 GB RAM.

---

## 1. *Rockstar Games Presents Table Tennis* (2006) — Mechanics & Physics

### Core Gameplay Loop ("Tug-of-War" Design)
Rockstar's game hides deep tactical execution behind simple, hyper-responsive inputs. The entire rally is a rhythmic read-and-react duel:

- **Semi-Automated Footwork:** The player nudges position with the left stick, while the game assists fine alignment to the intercept point. This keeps attention on *timing, spin, charge, and placement* rather than frustrating whiffed swings.
- **4 Primary Spins + Compound Spins:**
  - **Topspin:** Dips fast, bounces low and deep (offensive drive).
  - **Backspin (Underspin):** Floats slower, stays low/checks on bounce, forces net errors if misread.
  - **Left / Right Sidespin:** Curves laterally across the table to drag the opponent off-center.
  - **Compound Spins:** Combining directions (e.g., Topspin + Sidespin) creates sharper dipping curves.
  - **Counterspinning:** Matching the incoming spin type (signaled by the **color-coded spin aura/ring** and particle trail around the ball) is the safest return.
- **Early Charging & Overcharge Risk:** Holding a spin input *early* (even while the opponent is swinging) charges power and spin. Aiming happens during the charge. Charging too long or aiming too aggressively triggers a **rumble/warning** and risks launching the ball long/out.
- **Special Shots:**
  - **Soft / Drop Shot:** Modifier + spin kills pace so the ball dies near the net.
  - **Smash:** Contextually triggered when the opponent pops up a high mistake ball.
  - **Dive Shot:** Last-resort desperate reach when stretched far out of position (high risk of setting up a pop-up).
- **Focus System:** Rallies and high-pressure returns fill a **Focus Meter** (3 tiers).
  - **Focus Shot:** Modifier + spin drains meter to unleash a blistering high-speed/heavy-spin strike.
  - **Full Focus Mode:** Filling the meter boosts player speed, reaction, and shot efficiency (auto or manual activation).
- **Serve System:** Two-part timing meter controlling **Power** (meter height) and **Spin** (expanding border) while steering landing depth/angle. Weaker characters have faster, less forgiving meters.
- **Character Archetypes:** 11 playable characters differentiated by **Power, Spin, Speed/Agility, and Accuracy** (e.g., agile angle players vs. heavy power drivers).

### How Rockstar Built the Engine & Physics
- **Birth of RAGE:** Following EA's acquisition of RenderWare (Criterion), Rockstar San Diego built the proprietary **RAGE (Rockstar Advanced Game Engine)** and used *Table Tennis* as a tightly scoped, high-discipline **physics and hardware testbed** on Xbox 360 before scaling RAGE to *GTA IV* and *Red Dead Redemption*.
- **Why Gameplay Felt So Good:** A single tiny, fast-moving ball interacting with table friction, net, and racket forced uncompromising collision precision, tight input-to-swing responsiveness, and strict frame pacing.
- **Proven Racket-Sport Ball Physics Architecture (Industry Standard):**
  Pure general-purpose Rigid Body physics (PhysX/Jolt rigid bodies bouncing off a mesh paddle) is notoriously hard to tune for *Rockstar*-style gameplay because small angle changes cause wild misses, tunneling occurs at high speed, and aiming becomes uncontrollable. Instead, high-feel racket sports use a **Hybrid Deterministic Architecture**:
  1. **In-Flight Integrator (Custom Math, Fixed Timestep):** Computes ball flight deterministically under Gravity, Quadratic Air Drag ($\mathbf{F}_D = -\frac{1}{2}\rho C_D A \|\mathbf{v}\|\mathbf{v}$), and the **Magnus Effect** ($\mathbf{F}_M = S(\boldsymbol{\omega} \times \mathbf{v})$) for topspin dip, backspin float, and sidespin curve.
  2. **Shot Solver (Target-Assisted Ballistics):** Given the player's *aim target*, *charge level*, *timing quality*, *spin vector*, and *incoming spin mismatch*, solve for the initial launch velocity $\mathbf{v}_0$ and angular velocity $\boldsymbol{\omega}_0$ that lands near the intended target (with deliberate error/out-of-bounds scatter if overcharged, mistimed, or mis-countered).
  3. **Surface & Net Collision Solver:** Analytical ray/swept-sphere checks against the table plane, table edges, and net cord, applying restitution + tangential spin-to-velocity friction coupling on bounce (so sidespin kicks sideways and heavy backspin checks/slows on contact).

---

## 2. Tech Stack Comparison (for MSI Modern 15 B7M — Ryzen 7 7730U, Vega 8 iGPU, 16 GB RAM)

| Criterion | **Godot 4 (4.4+)** | **Unity 6 (URP)** |
| :--- | :--- | :--- |
| **Laptop iGPU Experience** | **Excellent.** ~100 MB install, <2s startup, low RAM (~200–400 MB), **on-demand viewport rendering** (cool/quiet fans). `Compatibility` (OpenGL 3) or `Mobile` (Vulkan) renderers fly on Vega 8. | **Heavier.** Multi-GB install, 10–30s launch, 1–2 GB+ idle RAM, continuous viewport redraws run warmer/louder unless capped. URP scales very well at runtime once configured. |
| **AI Coding Agent Workflow** | **Best-in-class.** Scenes (`.tscn`), resources (`.tres`), and GDScript/C# are plain human-readable text. Agents can read, diff, edit, and run headless CLI tests directly. | **Good with MCP**, but `.unity` YAML scenes/prefabs are verbose and GUID-heavy; domain reloads on C# edits slow down tight agent iteration loops. |
| **Physics & Gameplay Code** | Built-in **Jolt Physics** (plus easy custom deterministic physics in GDScript or C#). | PhysX / Unity Physics (plus custom C# solver). |
| **3D Animation & Cutscenes** | `AnimationPlayer`, `AnimationTree`, `SkeletonIK3D`, `Camera3D` tracks — completely solid for stylized/mid-poly cutscenes and rally animations. | **Stronger out-of-the-box** for complex cinematic cutscenes (Timeline, Cinemachine, humanoid retargeting / Mixamo). |
| **Licensing & Cost** | 100% MIT open-source, zero royalties/seat fees. | Free Personal tier under revenue thresholds; proprietary runtime/terms. |
| **Ecosystem / Assets** | Smaller 3D asset store; relies on Blender + glTF/GLB + Mixamo/Kenney/Sketchfab. | Huge Asset Store; official Antigravity plugin available in Marketplace. |

**Recommendation for this laptop + AI-assisted workflow:** **Godot 4** (using the **Mobile** or **Compatibility** renderer and a custom deterministic ball solver in **GDScript** or **C#**). It stays fast and cool on the Ryzen 7 7730U / Vega 8 iGPU, gives instant iteration for tuning game feel, and pairs seamlessly with AI coding agents. Unity 6 (URP) is the better pick only if you already know Unity well or want heavy Timeline/Cinemachine cutscene production and Asset Store packs.

---

## 3. Popular AI Game-Dev Skills, MCP Servers & Asset Pipelines (2025–2026)

1. **Engine MCP Bridges (giving the AI eyes & hands in the editor):**
   - **Godot:** `Coding-Solo/godot-mcp` or `KeeVeeG/godot-mcp` — inspect/edit scene trees, launch scenes, capture console/runtime errors, take viewport screenshots.
   - **Unity:** `CoplayDev/unity-mcp` or `IvanMurzak/Unity-MCP`, plus Unity's official **Antigravity Marketplace plugin** (`antigravity-plugins-partners/plugin/unity`).
2. **3D Asset & Animation Pipeline (Low/Mid-Poly Friendly):**
   - **Blender MCP (`ahujasid/mcp-for-blender`):** Script/generate stylized low-to-mid-poly tables, rackets, arena props, and materials directly in Blender, exported as `.glb`/`.gltf`.
   - **Character Rigging & Animations:** **Blender + Mixamo** (free humanoid rigging/motion clips) or **Meshy / Tripo** (AI text/image-to-3D meshes, retopologized in Blender for low-res/stylized look).
3. **Agent Skills & Engineering Practices:**
   - **Engine-specific rules/skills** (e.g., Godot 4.x strict typing + Jolt rules, or Unity URP skills) to eliminate deprecated API hallucinations.
   - **Already available locally in your setup:** `domain-modeling`, `tdd`, `web-3d-asset-pipeline` (glTF/GLB cleanup & optimization workflows), `systematic-debugging`, `code-review`.

---

## 4. Final Tooling & Environment Setup (Completed)

- **Engine & 3D Tools:** Godot **4.8-stable** (standard GDScript build) and Blender **5.3.1** (see [ADR-0003](../adr/0003-godot4-gdscript-and-blender-stack.md)).
- **Dev Character Model:** `simple_male_humanoid_body_-_by_jeanx.glb` (2,432 verts / 3,640 polys, 1.85 m tall, unrigged).
- **MCP Servers Configured** (global Antigravity `mcp_config.json`):
  - `godot` (`@coding-solo/godot-mcp`, wired to `Godot_v4.8-stable_win64.exe`).
  - `blender` (`uvx mcp-for-blender`, add-on installed to Blender 5.3's `scripts/addons/blender_mcp.py`).
- **Workspace Godot 4 Skills Installed** (`.agents/skills/`):
  - `godot-best-practices`, `godot-code-gen`, `godot-scene-design`, `godot-shader`.
- **Global Engineering Plugin Installed:**
  - `pstack` (`backnotprop/pstack`, v0.15.51 — 60 skills + `poteto-agent` & `comment-sicko`, invoked via `/pstack:<skill>` such as `/pstack:poteto-mode`, `/pstack:statechart`, `/pstack:tdd`, `/pstack:setup-pstack`).
