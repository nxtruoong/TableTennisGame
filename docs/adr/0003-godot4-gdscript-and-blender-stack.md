# Use Godot 4 (GDScript) and Blender for Gameplay-First 3D Development

We build the game in **Godot 4.8 (standard GDScript build)** with **Blender 5.3** for 3D asset prep and rigging, rather than Unity 6. Development targets our integrated-GPU laptop (**AMD Ryzen 7 7730U / Radeon Vega 8 iGPU / 16 GB RAM**), so editor responsiveness, thermal efficiency, and fast AI-assisted iteration are critical.

## Considered Options

- **Unity 6 (URP)**: Stronger out-of-the-box cinematic cutscene tools (Timeline/Cinemachine) and larger 3D Asset Store, but heavier editor footprint (multi-GB install, continuous viewport redraws, slower domain reloads) and noisier `.unity` YAML diffs for AI coding agents.
- **Godot 4.8 + GDScript + Blender 5.3 (Chosen)**: Sub-2-second launch, on-demand viewport rendering (quiet/cool on iGPU), human-readable `.tscn`/`.tres`/`.gd` files ideal for AI agents and git diffs, MIT license, and clean headless CLI execution for automated physics tests.

## Consequences

- Default to Godot's **Mobile** or **Compatibility** renderer (avoiding heavy Forward+ post-processing/GI) so gameplay stays locked at high framerate on integrated graphics.
- All core gameplay scripts use strict static typing in GDScript 2.0 (`.gd`) so type errors surface immediately without needing a `.NET`/C# build toolchain.
- Story presentation and final character art are explicitly deferred until core rally gameplay feels great; `simple_male_humanoid_body_-_by_jeanx.glb` serves as our development character mesh.
