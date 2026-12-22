# How a rally works

## How to chop

Choose **Q for backhand** or **E for forehand**. Move into line, aim deep, then hold **MB4** as the opponent's shot approaches. Release when the ball is in reach after the bounce. Start earlier for more backspin. Add the left or right mouse button for a sideways brush. Release all remaining buttons before preparing again. Releasing before the bounce or outside reach uses up the swing.

Against a fast loop, give yourself room behind the table so the ball has time to fall. Against a short serve, step in and switch to **R + MB4**. This changes the swing to a push. Aim toward the bottom of the screen for a short first bounce or toward the top for a deep one. You can charge a short push fully. How far it travels after bouncing will also depend on its speed and spin.

## What the hold controls

In Practice and Human vs AI, one hold prepares one return. A legal return needs one bounce on your side and a reachable ball. Holding does not extend your reach. Your movement and stance still decide where the racket meets the ball.

The [contact check](../src/scene/spin_visualizer.gd) runs on release and strikes at the current simulated ball position when reachable. The racket needs 0.26 seconds to recover after a return. The yellow dot marks the contact on the ball surface. The timing label reports milliseconds since the bounce or toss.

| Input in Q or E | Requested stroke |
|---|---|
| MB5 | Topspin drive |
| MB4 | Downward chop |
| Left or right mouse button | Sidespin drive, or add side brush to MB5 or MB4 |
| Middle button | Flat hit, upgraded to a smash at a ball height of at least 1.11 m above the floor |

Opposite buttons cancel on their shared axis. Middle clears the top/back axis while preserving any side input. R always selects a push and suppresses topspin input. A neutral input can still produce rotation through friction.

Charge builds during the incoming ball. At good balance it takes 0.40 seconds on the player clock to reach full preparation. The balance cap rises smoothly from zero at 0.35 balance to full at 0.85. Stretching can reduce the usable charge again at impact.

The [input solver](../src/sim/stroke_gesture_solver.gd) scales the requested brush with preparation. The [stroke profile](../src/sim/stroke_profile.gd) turns the request into racket speed and direction. A flat block uses a compact swing. Final revolutions per second depend on the ball arriving, the rubber, the face angle and whether the ball slips. Doubling the hold time does not guarantee twice the outgoing spin.

## Footwork and timing

The [footwork simulation](../src/sim/player_footwork_sim.gd) checks an ellipse on the floor and a ball height of 0.35–1.95 m. The smaller sweet spot needs balance of at least 0.55 and a player who is not stumbling.

| Stance | Sweet spot center relative to player | Sweet spot radii across × forward |
|---|---|---|
| E | 36 cm right, 50 cm forward | 28 × 28 cm |
| Q | 30 cm left, 50 cm forward | 26 × 26 cm |
| R | Centered, 54 cm forward | 54 × 30 cm |

The base movement cap drops from 3.85 to 2.95 m/s while preparing. A dive expands the outer reach radii by 48% and costs stamina and balance. Reaching into the outer 22% of the ellipse also costs balance. Effective balance below 0.38 triggers a stumble. Moving early gives you time to recover before committing to the hold.

Timing error measures how far the ball is from a line 50 cm in front of the player. Each metre past that line adds 0.42 to the score. Contact in front of the line gives a negative score. A rising ball adds up to 0.045 to the magnitude. The base clean and sweet thresholds are 0.14 and 0.08 in these score units. For the human player, timing is scored from the ball position and rise speed when the player releases. Meeting the ball inside the sweet spot ellipse requires a well-timed release.

* Contact near the apex widens timing tolerance by 12% for a moving ball. On the rise, the game tightens it.
* Being inside the sweet spot multiplies tolerance by 1.45. Prepared strokes can earn up to 22% extra tolerance by matching incoming top/back spin or countering sidespin.
* Timing outside the clean window changes face direction. Balance below 0.70 adds a repeatable angle error based on the contact and aim. An off-balance pop-up takes priority in the quality label below 0.40 balance.

## How the game aims

The target ring sets an intended first bounce. The [shot solver](../src/sim/shot_solver.gd) aims horizontally, compensates for some incoming lateral speed and adjusts yaw for side brush. With Auto Racket Angle on, it tests 37 face pitches at 120 simulation steps per second. It refines the best region with ten search iterations at 240 steps per second.

The search favors a legal bounce at the requested depth, penalizes excessive net clearance above 30 cm and mildly favors the stroke's natural face angle. Minimum preferred ball-bottom clearance is 3 cm for drives and blocks, 4.5 cm for chops, 4.2 cm for pushes and 2.5 cm for smashes. The game applies timing and balance errors after choosing the angle. Aiming well can still produce a miss.

Strong topspin drives use a more upward swing to clear the net and dip. Strong sidespin drives trade some pace for more curve, and the assisted face-angle search adjusts yaw to recover the intended placement. Heavy-backspin pushes and serves aim for lower net clearance. Serves check both bounces during the search.

Turning assistance off uses the stroke's nominal pitch with the selected spin. A topspin drive closes the face. Backspin opens the face on a chop or push. The face angle and the swing direction are independent. A player can open the face and still brush downward.

### Why a chop can stay low

A chop follows 80% of the incoming velocity component along the downward brush direction and adds its own cut. A push uses a shorter brush. Both adjust racket motion perpendicular to the face in three passes to approach a desired forward pace. This lets the rubber grip harder without every increase in brush forcing a longer shot.

With assistance on, the pace estimate uses contact height, distance to the net and distance beyond it. The angle search then checks flight with drag and spin. Without assistance, the base pace target is 7 m/s for a chop and 2.8–6.5 m/s for a push before speed settings. Push depth ranges from 0.36 to 1.18 m beyond the net. These targets have limits. A very low contact needs upward velocity to clear the net, and heavy backspin can hold a ball up in flight.

## What happens at the rubber

[Racket contact](../src/sim/racket_contact.gd) subtracts the racket's velocity from the ball's. A separating ball receives no impulse. For an approaching ball, the solver splits motion into the part perpendicular to the rubber and the part sliding across it.

1. Normal restitution controls rebound speed perpendicular to the face. Harder impacts reduce restitution.
2. The touching patch of ball also moves because the ball rotates. Its sliding speed combines sideways motion relative to the face with the rotation at that point.
3. Friction opposes that slip. The solver applies the smaller of the impulse needed for grip and the available friction limit. The impulse changes both the center velocity and the rotation.
4. The solver adds the racket velocity back, yielding the launch velocity in court coordinates.

The [rubber presets](../src/sim/rubber_profile.gd) set the following base coefficients. Sweet spot contact adds 0.045 to normal restitution and 0.05 to tangential restitution.

| Rubber | Normal restitution | Friction | Tangential restitution | Timing multiplier |
|---|---:|---:|---:|---:|
| All-Round Inverted | 0.84 | 0.62 | 0.22 | 1.00 |
| Tacky Loop-Driver | 0.80 | 0.95 | 0.48 | 0.94 |
| Carbon Speed Smasher | 0.90 | 0.34 | 0.05 | 1.04 |
| Long-Pips Chopper | 0.78 | 0.045 | 0 | 1.22 |

Try All-Round first to feel the effect of your own brush. Tacky rubber transfers more spin in both directions. Long pips let more incoming rotation survive. When travel reverses, the same physical rotation can change from incoming topspin to outgoing backspin.

The game repeats the same racket collision with incoming spin set to zero and compares the launch velocities. This helps diagnose a spin mismatch. A grippy block can pop up against topspin, dive into the net against backspin or deflect sideways against sidespin. The label describes an effect already present in the collision.

## Flight

The [table specification](../src/sim/table_spec.gd) uses metres, seconds and radians. X runs across the table, Y points up and positive Z points toward the human player. Divide angular speed by 2π for revolutions per second. The table is 2.74 × 1.525 m and 0.76 m high. The net rises another 15.25 cm. A 40 mm ball needs its center above 0.9325 m to clear the cord.

[Ball physics](../src/sim/ball_physics.gd) integrates position, velocity and angular velocity together with fourth-order Runge–Kutta at 240 steps per simulation second. Each step checks the earliest collision along its path and processes the remaining time, allowing up to four collisions in a step.

* Gravity accelerates downward at 9.81 m/s².
* Drag opposes velocity. Its magnitude is proportional to speed squared. For spin ratio S equal to rim speed divided by travel speed, the drag coefficient is `0.46 + 0.10 S / (S + 0.50)`.
* Magnus acceleration points along angular velocity crossed with velocity. Topspin dips, backspin floats and sidespin curves. Only rotation perpendicular to travel contributes directly. Using that perpendicular spin ratio P, the lift coefficient is `min(P / (1 + 2P), 0.45)` before a high-speed reduction near P = 0.5 above Reynolds number 60,000.
* Air torque gradually reduces rotation. The damping rate grows with travel speed plus 40% of rim speed.

## Table, edge, net and floor

At a normal table bounce the center descends through 0.78 m. The same friction calculation as the racket uses a stationary surface and a 2.7 g hollow sphere with rotational inertia `2 m r² / 3`. The normal restitution starts at `0.99 − 0.019 × approach speed`, limited to 0.72–0.91. Base friction depends on signed slip along travel. The game adds a spin-dependent adjustment to help players read the bounce, fading it out between 3.5 and 6.5 m/s of normal approach speed.

* **Topspin** reduces forward sliding at the bottom of the ball. Strong overspin reverses the slip, so friction can accelerate the ball forward.
* **Backspin** increases forward sliding. Friction brakes the ball and takes away some backspin. A slow, heavily cut ball can stop or come back.
* **Pure vertical-axis sidespin** curves flight but has no surface speed at the very bottom of the ball. A tilted axis with corkscrew spin creates sideways slip and a lateral kick. Surface contact damps rotation around the surface normal by 8%.

The outer 2.5 cm band uses a tilted outward normal, 78% of ordinary restitution and 45% of ordinary friction. Net mesh reverses the depth velocity at 15% strength and retains 40% of spin. The cord uses a separate height-and-spin rule. Topspin helps a graze roll over, backspin can pop it back and sidespin adds lateral deflection. Floor contact ends live play. Remaining bounces use 0.65 restitution before rolling slows to rest.

## Spin impact settings

Open Tab to adjust table and racket spin impact independently. The default multipliers are 2.50x for table and 2.00x for racket. At 1.00x the unscaled contact model applies. Higher values amplify the difference in rebound velocity between the actual spinning ball and the same contact with zero incoming spin. These settings affect contact, so the spin can still curve the incoming flight at 0.00x. At the table the ball keeps its existing rotation at 0.00x plus the spin produced by the bounce. At the racket only the strike generates outgoing spin at 0.00x.

## Serves, clocks and experiments

Serving uses its own toss and preset launch solver. It adjusts velocity to bounce on the server's side, clear the net and land on the receiver's side. Side serves include a corkscrew component at 52% of the signed sidespin rate. The [rally rules](../src/sim/rally_rules.gd) call a let for an otherwise legal serve touching the net.

Game Speed scales the player and ball clocks. Focus uses 45% speed. Ball Pace scales the ball clock separately, including the toss. Lowering Ball Pace gives you more player time to prepare. Per-shot speed settings change the stroke itself, which can change spin and landing.

For a repeatable comparison, choose one Practice feed, keep stance, rubber, aim and feet fixed, then alternate a late hold with an early one. Compare the outgoing spin and first bounce. Next keep the hold constant and move only the target in R. Finally, repeat with long pips to see how much spin comes from the incoming ball. The zero-spin reference arc isolates flight after launch. It cannot undo spin's earlier effect on the racket.
