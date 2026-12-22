---
status: accepted
---

# Resolve racket contact as a physical impulse with an optional Auto Racket Angle assist

We supersede the target-seeking half of ADR-0001. A stroke no longer picks a canned speed and spin per mode and then re-aims the launch velocity until the ball lands on the target. Contact is now a physical impulse between the ball and a moving, oriented racket face. The face normal, the racket velocity, and the rubber decide the launch velocity and spin. Contact height and timing pick where on a per-stroke swing arc the racket meets the ball, so the same input at a different height or moment gives a different shot. Deterministic aerodynamic flight from ADR-0001 stays, and gains a spin-parameter lift model and speed-dependent spin decay.

## Data shape

- `StrokeProfile` (one table entry per stroke: Drive/Loop, Chop, Push, Flat/Smash, Serve): nominal face pitch, swing direction (forward and vertical components), racket head speed range, ideal contact height and phase, timing-to-face-error gains.
- `RacketStrike` (value): `face_normal`, `racket_velocity`, `contact_point`, rubber contact params. One pure function `RacketContact.resolve(ball, strike) -> (velocity, spin)` takes the ball into the racket frame, applies the normal restitution and tangential friction impulse (the table-bounce impulse math with rubber parameters), and returns to the world frame.
- `RubberProfile` gains physical contact params (normal restitution, friction, tangential restitution). Long pips get low friction, so spin reversal becomes emergent.
- `ShotResult` exposes `face_normal`, `racket_velocity`, `contact_point`, and `applied_face_pitch_deg` so the scene can draw the contact it simulated.

## Auto Racket Angle (config toggle, default ON)

- **ON:** search face pitch to clear the net and land at the aim depth. For chops and pushes, estimate forward pace from contact height, distance to the net and target depth using an 8 cm clearance goal. Adjust the racket velocity along the face normal to cushion incoming pace. The contact impulse and aerodynamic flight determine the actual clearance and landing. Timing errors still change the face angle.
- **OFF:** face pitch is the stroke's nominal angle plus the spin chord offset. Contact height and timing alone decide whether the ball clears the net.
- Face yaw always follows the mouse aim in both modes.
- The AI always plays with the assist ON. Difficulty adds face-angle and timing noise.

## Pace

Real swing speeds and spin rates are used. A new persisted `Ball Pace 1-10` slider slows only the ball's simulation clock, so players keep normal movement speed while learning fast rallies. `Game Speed` still slows everything.

## Considered Options

- **Keep the target-seeking solver, add visual racket only:** rejected because timing and height would stay cosmetic, which is the reported problem.
- **Engine rigid-body paddle collision:** rejected for the ADR-0001 reasons (tunnelling, jitter, unforgiving 2D-mouse control).
- **Analytic impulse on a solved racket state at commit time (chosen):** deterministic, headless-testable, and timing, height, angle, and incoming spin all change the outcome through one physical rule.

## Consequences

- Spin-mismatch deflection, pace borrowing, and spin reversal stop being hand-tuned additive terms and come out of the contact impulse. The `SPIN_MISMATCH` quality label stays for callouts.
- Tests assert physical behaviour (a closed face on a low falling ball hits the net with the assist OFF, incoming backspin pulls a flat contact down, a tacky rubber produces more spin than a speed rubber) instead of tuned constants.
- The rig syncs the stroke's contact frame to the strike moment, reaches the racket hand toward the contact point, and orients the racket face to the simulated `face_normal`.

## Physical constants

### Ball and aerodynamic flight

- Ball geometry and mass (ITTF 40+ plastic ball): radius `R = 0.020 m`, cross-sectional area `A = pi * R^2 = 1.257e-3 m^2`, mass `m = 0.0027 kg`, hollow-sphere moment of inertia `I = (2/3) * m * R^2 = 7.20e-7 kg*m^2`.
- Standard sea-level air density: `rho = 1.225 kg/m^3` (ISA, 15 C), gravity `g = 9.81 m/s^2`.
- Spin parameter: `SP = R * |w| / |v|` (transverse spin parameter `SP_perp = R * |w x v| / |v|^2` for lift so rifle/corkscrew spin along `v` produces zero lift).
- Drag coefficient: `C_D(SP) = 0.46 + 0.10 * SP / (SP + 0.50)`, ranging from `0.46` at zero spin to `0.51` at `SP = 0.5` and saturating near `0.56` at high spin. Consistent with smooth subcritical sphere and 40 mm table tennis wind-tunnel measurements (Nakashima et al. 2010, *Sports Engineering*; Zhang et al. 2012; Goff 2013, *Eur. J. Phys.*).
- Magnus lift force: `F_L = 0.5 * rho * A * C_L(SP_perp) * |v|^2` along `(w x v) / |w x v|`, with saturating `C_L(SP) = min(1 / (2 + 1 / SP), 0.45) = min(SP / (1 + 2 * SP), 0.45)`. Based on the standard sports-sphere saturation relation (Stepanek 1988; Sawicki, Hubbard, and Stronge 2003; Cross 2011, *Physics of Baseball & Softball*).
- Aerodynamic spin decay torque: `dw/dt = -(0.5 * rho * A * R^2 * C_M / I) * (|v| + 0.40 * R * |w|) * w` with `C_M = 0.08`, scaling linearly with airspeed plus a quadratic still-air rotational shear term (`~0.23/s` at `5 m/s`, `~0.42/s` at `10 m/s`, `~0.77/s` at `20 m/s`; Cross 2011; Goff 2013).
- Fixed-timestep 4th-order Runge-Kutta integrator at `dt = 1/240 s` (`FIXED_DT`), deterministic and side-effect free.

### Table, net, and floor bounce

- Table restitution starts at `clamp(0.99 - 0.019 * normal_speed, 0.72, 0.91)`. Friction depends on signed contact speed. Tangential restitution is 0.14. See [spin and contact](../research/spin-and-contact.md) for the rally adjustments, high-speed lift correction and comparison data.
- Floor restitution `0.65`, friction `0.25`; net cord restitution `0.45`, net mesh damping `0.15`.

### Racket contact and rubbers

- Coordinate convention: `face_normal` is a unit vector in Godot world space pointing outward from the striking rubber surface toward the opponent's half (`face_normal.z < 0` for `PLAYER`, `face_normal.z > 0` for `OPPONENT`). `applied_face_pitch_deg = rad_to_deg(asin(face_normal.y))`: `0 deg` is vertical, negative is closed (tilted down toward table), positive is open (tilted up toward sky).
- Contact resolution runs in the racket's instantaneous rest frame (`v_rel = v_in - v_racket`) through `BallPhysics.apply_surface_impulse`, then transforms back (`v_out = v_rel_post + v_racket`). Hollow-sphere tangential effective mass `m_eff = (2/5) * m`, stick impulse `J_stick = (1 + e_t) * m_eff * v_slip`, Coulomb slip cap `J_max = mu * J_n`, and `dw = (r x J_t) / I` with `r = -R * face_normal` (Cross 2002, *Am. J. Phys.*; Cross 2005; Cross 2014, *Table Tennis Rubber*; Tiefenbacher and Durey 1994).
- Rubber profiles (normal COR drop reflects ABS shell buckling and sponge hysteresis at rally speeds; inverted rubber `e_t` reflects elastic topsheet shear recoil measured by Cross 2010, 2014):
  - `ALL_ROUND` (inverted): `e = 0.84` (`-0.0120` per `m/s`, floor `0.56`), `mu = 0.62`, `e_t = 0.22`.
  - `TACKY_LOOPER` (tacky inverted): `e = 0.80` (`-0.0120` per `m/s`, floor `0.56`), `mu = 0.95`, `e_t = 0.48`.
  - `SPEED_SMASHER` (carbon / fast short-pips feel): `e = 0.90` (`-0.0090` per `m/s`, floor `0.56`), `mu = 0.34`, `e_t = 0.05`.
  - `LONG_PIPS_CHOPPER` (low-friction long pips): `e = 0.78` (`-0.0100` per `m/s`, floor `0.56`), `mu = 0.045`, `e_t = 0.00`. Tall flexible pips buckle into Coulomb slip against incoming spin, keeping most incoming angular momentum intact when travel reverses so spin reversal emerges without a special case.

### Stroke kinematics

- Racket head speed ranges mapped from `stroke_speed` (Iino and Kojima 2009, *J. Sports Sci.*; Bankosz and Winiarski 2018):
- `PUSH` uses a 2.0 to 4.4 m/s brush range. Vertical mouse aim selects first bounce depth between 0.36 and 1.18 m past the net. Nominal pitch opens from +21 to +31 degrees with backspin.
- `CHOP` uses a 5.0 to 10.0 m/s brush range. The racket follows 80% of incoming velocity along the downward blade tangent before adding the cut. Nominal pitch opens from 0 to +8 degrees with backspin.
  - `DRIVE` (loop): `10.0 - 22.0 m/s`, swing direction `+46 deg` forward-upward brush, nominal face pitch `-11.5 deg` (`-23 deg` at full topspin).
  - `FLAT_HIT` uses a cubic stroke speed response over 0.8 to 10.5 m/s, a +18 degree swing and a nominal -4 degree face. A short block borrows incoming pace.
  - `SMASH` (`FLAT_HIT` above `TABLE_HEIGHT + 0.35 m`): `14.0 - 24.0 m/s` (up to `~29 m/s` on overswing), swing direction `-12 deg` forward-downward, nominal face pitch `-13 deg`.
- Sweet spot adds `+0.045` to effective normal restitution `e`, `+0.05` to `e_t`, and `1.45x` to timing windows.
- Auto pitch progressively underestimates strong incoming vertical spin between 70 and 240 rad/s. At maximum, flat blocks leave 28% uncompensated, pushes against topspin leave 15%, and drives leave up to 20% depending on brush. The final impact uses the full incoming spin. These are gameplay tuning values.
- `ball_speed_mult` scales racket head speed directly; overswing (`stroke_speed > 1.0`) scales above `max_swing_speed`.
- Auto Racket Angle searches face pitch only via 37-sample coarse scan and 10-iteration golden-section refinement using `BallPhysics.simulate_until_first_bounce`, prioritizing opponent-table landings that clear the net by `profile.min_net_clearance`.

### Ball Pace scale

- `GameConfig.ball_pace_level` (`1..10`, default `5`) maps linearly to `ball_pace_scale()` in `[0.40, 1.00]`.
- Default level `5` yields `0.667x` ball-only simulation clock speed. Physical rally topspin drives launch at `14 - 19 m/s` versus `9 - 11 m/s` in the prior ballistic solver (~`1.5x` faster), so `0.667x` reproduces the prior playable rally tempo while keeping player footwork speed untouched. Level `10` runs full `1.00x` real-time physics and level `1` runs `0.40x` slow-motion learning pace.
