# Table Tennis Game

A PC-first 3D table tennis game inspired by *Rockstar Games Presents Table Tennis*, built around high-responsiveness rallies, footwork balance, spin reading, and keyboard-and-mouse stroke control.

## Language

### Strokes & Aiming

**Stance**:
The latched readiness posture (Forehand, Backhand, or Push) that persists until changed, governing the player's active Strike Zone, Sweet Spot, and allowed Strokes.
_Avoid_: Shot type, grip mode, weapon mode

**Strike Zone**:
The stance-dependent reachable area around a player, determined by their body position, facing direction, and active Stance, within which they can legally strike the ball.
_Avoid_: Hit box, able-to-hit-in zone, reach arc

**Sweet Spot**:
The optimal pocket inside the active Stance's Strike Zone; meeting the ball here expands the timing window and boosts speed on attacking Strokes or spin on Chops and Pushes.
_Avoid_: Sweat zone, perfect zone, hot spot

**Aim Lock**:
The commitment phase in which a player's facing direction and Strike Zone freeze so they can execute a Stroke.
_Avoid_: Charge lock, aim freeze

**Stroke**:
A player's racket swing through the Strike Zone, whose direction (upward attack vs. downward Chop), speed, and travel distance govern contact heaviness, placement depth, and spin intensity.
_Avoid_: Swing, flick, hit

**Chop**:
A downward defensive Stroke that slices under the ball to generate heavy backspin or compound slice.
_Avoid_: Cut, slice-down, lob

**Push**:
A short-game touch Stroke whose length (Short Push or Long Push) determines landing depth and whose speed determines spin heaviness.
_Avoid_: Drop shot, soft shot, chop

**Flat Hit**:
A direct, minimal-spin Stroke prioritizing raw speed, escalating into a Smash when striking a high ball.
_Avoid_: Power shot, slap, smash-only

### Movement & Stability

**Balance**:
A player's physical stability; losing Balance delays directional reversal and degrades Stroke control, increasing error and pop-up risk.
_Avoid_: Stamina, poise, footing

**Sidestep**:
A quick directional footwork burst (including lateral pivots) with a slight Balance cost; lateral Sidesteps tilt the Strike Zone to align the ball with the Sweet Spot for bonus timing, speed, or spin.
_Avoid_: Dash, sprint, dodge

**Dive**:
An extreme last-resort lunge to reach a ball beyond normal Sidestep range, severely depleting Balance and risking a weak pop-up return.
_Avoid_: Lunging save, desperate hit

### Tactical Systems

**Spin Aura**:
The color-coded visual ring and trail on the ball that communicates incoming spin direction and intensity (disabled in Hardcore Mode).
_Avoid_: Ball glow, color indicator

**Focus Mode**:
A time-slowing tactical state activated manually once the player has built up enough Focus meter during rallies.
_Avoid_: Bullet time, slow-mo, rage mode
