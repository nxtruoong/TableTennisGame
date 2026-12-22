class_name RubberProfile
extends RefCounted

enum Archetype {
	ALL_ROUND,
	TACKY_LOOPER,
	SPEED_SMASHER,
	LONG_PIPS_CHOPPER,
}

var archetype: Archetype = Archetype.ALL_ROUND
var display_name: String = "All-Round Inverted"
var restitution: float = 0.84
var restitution_speed_drop: float = 0.0120
var friction: float = 0.62
var tangential_restitution: float = 0.22
var timing_window_mult: float = 1.0


static func create(kind: Archetype) -> RubberProfile:
	var p: RubberProfile = RubberProfile.new()
	p.archetype = kind
	match kind:
		Archetype.TACKY_LOOPER:
			p.display_name = "Tacky Loop-Driver"
			p.restitution = 0.80
			p.restitution_speed_drop = 0.0120
			p.friction = 0.95
			p.tangential_restitution = 0.48
			p.timing_window_mult = 0.94
		Archetype.SPEED_SMASHER:
			p.display_name = "Carbon Speed Smasher"
			p.restitution = 0.90
			p.restitution_speed_drop = 0.0090
			p.friction = 0.34
			p.tangential_restitution = 0.05
			p.timing_window_mult = 1.04
		Archetype.LONG_PIPS_CHOPPER:
			p.display_name = "Long-Pips Chopper"
			p.restitution = 0.78
			p.restitution_speed_drop = 0.0100
			p.friction = 0.045
			p.tangential_restitution = 0.0
			p.timing_window_mult = 1.22
		_:
			p.display_name = "All-Round Inverted"
	return p
