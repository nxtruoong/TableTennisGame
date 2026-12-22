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
Holding spin buttons prepares a Stroke while the mouse continues to control placement.
_Avoid_: Charge lock, aim freeze

**Stroke**:
A racket action triggered by releasing a held spin button. After the ball bounces, a release can strike it inside the Strike Zone. Release the remaining buttons before preparing the next Stroke.
_Avoid_: Swing, flick, hit

**Contact Point**:
The spot on the ball's surface that meets the racket face during a Stroke.

**Contact Timing**:
The moment of a Stroke relative to the incoming bounce and the player's ideal position for striking.

**Chop**:
A defensive Stroke triggered by releasing MB4 in Forehand or Backhand Stance. Longer holds build more backspin. Adding LMB or RMB mixes in sidespin.
_Avoid_: Cut, slice-down, lob

**Push**:
A touch Stroke in Push Stance. Mouse aim sets depth, and holding MB4 longer increases backspin.
_Avoid_: Drop shot, soft shot, chop

**Flat Hit**:
A direct, minimal-spin Stroke prioritizing raw speed, escalating into a Smash when striking a high ball.
_Avoid_: Power shot, slap, smash-only

### Movement & Stability

**Balance**:
A player's physical stability; losing Balance delays directional reversal and degrades Stroke control, increasing error and pop-up risk.
_Avoid_: Stamina, poise, footing

**Dive**:
An extreme last-resort lunge to reach a ball beyond normal footwork range, severely depleting Balance and risking a weak pop-up return.
_Avoid_: Lunging save, desperate hit

### Tactical Systems

**Spin Aura**:
The color-coded visual ring and trail on the ball that communicates incoming spin direction and intensity (disabled in Hardcore Mode).
_Avoid_: Ball glow, color indicator

**Focus Mode**:
A time-slowing tactical state activated manually once the player has built up enough Focus meter during rallies.
_Avoid_: Bullet time, slow-mo, rage mode
