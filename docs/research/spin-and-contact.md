# Spin, contact and preparation

## Flight

The ball has a 20 mm radius and a mass of 2.7 g. The simulation integrates velocity and angular velocity at 240 Hz. Drag acts against travel. The Magnus force follows the cross product of angular velocity and travel. Topspin pulls a forward shot down, backspin keeps it airborne, and vertical-axis sidespin curves it sideways. Spin parallel to travel generates no Magnus lift, but can still change the bounce.

[Miyazaki and colleagues](https://www.jstage.jst.go.jp/article/jsmemecj/2016/0/2016_J2340102/_article/-char/en) measured a lift minimum near spin parameter 0.5, with almost no lift at Reynolds number 90,000. Their [lab summary](https://www.ru.uec.ac.jp/e-bulletin/topics/2017/fluid-mechanics-of-table-tennis-balls-discovery-of-spin-crisis.html) explains why lift need not keep increasing with spin.

The game approximates this with a smooth dip above 22.5 m/s, strongest at 33.75 m/s. The depth (92%), width (0.3 to 0.7) and extension to mixed spin using only transverse rotation are design choices. Most rallies stay below this regime. Drag and spin decay remain approximations.

## Table contact

[Inaba et al., 2017](https://pmc.ncbi.nlm.nih.gov/articles/PMC5304273/) studied seamed Nittaku balls and calculated the examples in Figure 3. The table below compares those predictions with the game at the instant of impact. These examples guided the tuning, so they do not independently validate the model. Speeds are horizontal and vertical magnitudes in km/h. Positive spin is topspin in revolutions per second.

| Stroke | Incoming | Spin | Published rebound | Game rebound |
| --- | --- | ---: | --- | --- |
| Serve | 21 / 8 | -60 | 16.3 / 7.7 | 15.9 / 7.6 |
| Smash | 77 / 28 | 60 | 61.2 / 23.5 | 61.1 / 23.6 |
| Drive | 42 / 24 | 100 | 43.4 / 20.7 | 43.5 / 20.7 |
| Drive | 42 / 24 | 170 | 51.9 / 20.7 | 51.6 / 20.7 |

The key input is contact speed. Add the ball's tangential velocity to the velocity of the rotating surface at its bottom. A ball with topspin can still slow down. It accelerates forward only when the bottom slips backward. Vertical-axis spin produces no slip at the bottom of a level ball. A tilted axis can produce a sideways kick.

The game uses the paper's plastic-ball friction regression, 0.2526 plus 0.0011 times signed contact speed in km/h, bounded to 0.19–0.36. It projects slip onto travel to extend the planar fit to diagonal shots. The impulse opposes the full slip vector and cannot exceed the impulse allowed by friction. Normal restitution follows a bounded approximation to the published examples. Extra grip and bounce-height differences emphasize spin at rally speeds and fade out by 6.5 m/s normal impact. Edge contacts use a tilted normal and reduced grip.

## Racket contact

[Tiefenbacher and Durey](https://sasportssience.blob.core.windows.net/ijtts/IJTTS_2_pdf%20files/IJTTS_2_1_14_Tiefenbacher_The%20Impact.pdf) describe normal rebound and tangential elasticity in the racket frame. [Rubber collision experiments](https://www.jstage.jst.go.jp/article/jsmeshd/2017/0/2017_D-7/_article/-char/en) examine rebound speed and spin for different coverings.

The existing contact solver subtracts racket velocity, resolves the normal and tangential impulses, then adds racket velocity back. The same angular velocity that skids on the table can climb a near-vertical racket. An open face can pop up against topspin. A flat block can dive against backspin. Brushing changes the relative surface speed. The rubber profiles are illustrative and have no calibration to specific products.

## Game design

[Rockstar's overview](https://www.rockstargames.com/games/tabletennis) describes spin, power and placement. The [Xbox 360 manual](https://www.videogamemanual.com/xbox360/Rockstar%20Games%20Presents%20Table%20Tennis.pdf) documents charging after the opponent hits, matching incoming spin, combining directions and taking pace off the ball. [Contemporary hands-on reporting](https://games.kikizo.com/news/200604/013.asp) describes trail intensity as a cue for spin strength. These sources do not disclose the engine's numerical solver.

Here, holding a spin input during an incoming live rally prepares a stroke. Full preparation takes 0.40 seconds on the player clock. Balance limits charge. Full charge adds 10% racket speed on active strokes and leaves compact flat blocks alone. Mouse aim sets push depth. A strong matching read widens the timing window by up to 22%. The match uses incoming top or back rotation relative to travel and the opposing horizontal brush for sidespin. Table and racket spin impact default to 1.00x. Separately adjustable settings change how much incoming spin alters the rebound. Manual pitch and assisted pitch share these rules.

Run `Godot --headless --path . --script res://tools/spin_contacts.gd` with the local Godot executable to reproduce the comparisons. The headless suite also checks charge, spin response and the high-speed lift dip.
