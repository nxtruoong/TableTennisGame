# Use Hybrid Target-Assisted Shot Solver with Deterministic Aerodynamic Flight

We will not use raw rigid-body paddle-to-ball collisions to drive rallies. Instead, contact within the **Strike Zone** is resolved by a target-assisted ballistic shot solver (factoring in stroke timing, mouse velocity/distance, spin selection vs. incoming spin, shot modifier, and player balance), while in-flight ball motion and table/net bounces run on a custom fixed-timestep deterministic physics integrator modeling gravity, quadratic air drag, the Magnus effect, and spin-coupled surface friction.

## Considered Options

- **Pure 3D Rigid-Body Paddle Collision**: Rejected because intersecting a 40mm ball with a 2D-mouse-controlled paddle mesh is overly unforgiving and makes fast, Rockstar-style tactical rallies unreliable.
- **Hybrid Solver + Deterministic Aerodynamics (Chosen)**: Preserves responsive, readable high-speed rallies while still translating physical player errors (over-swinging, misreading spin, off-balance strokes) into believable net faults, long misses, and smashable pop-ups.

## Consequences

- Engine physics (e.g., Jolt or PhysX) are not the source of truth for rally ball flight; the custom solver stays portable, deterministic, and easy to unit-test headlessly.
- Tuning "game feel" becomes explicit math (timing windows, spin-mismatch deflection, Magnus coefficients) rather than fighting opaque rigid-body collision jitter.
