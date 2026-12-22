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
var restitution_speed_drop: float = 0.0080
var friction: float = 0.62
var tangential_restitution: float = 0.16
var speed_mult: float = 1.0
var spin_mult: float = 1.0
var timing_window_mult: float = 1.0
var incoming_spin_sensitivity: float = 1.0
var spin_reversal: float = 0.0
var net_clearance_bias: float = 0.0


static func create(kind: Archetype) -> RubberProfile:
	var p: RubberProfile = RubberProfile.new()
	p.archetype = kind
	match kind:
		Archetype.TACKY_LOOPER:
			p.display_name = "Tacky Loop-Driver"
			p.restitution = 0.80
			p.restitution_speed_drop = 0.0085
			p.friction = 0.88
			p.tangential_restitution = 0.30
			p.speed_mult = 0.96
			p.spin_mult = 1.24
			p.timing_window_mult = 0.94
			p.incoming_spin_sensitivity = 1.12
			p.spin_reversal = 0.08
			p.net_clearance_bias = 0.015
		Archetype.SPEED_SMASHER:
			p.display_name = "Carbon Speed Smasher"
			p.restitution = 0.90
			p.restitution_speed_drop = 0.0060
			p.friction = 0.42
			p.tangential_restitution = 0.08
			p.speed_mult = 1.15
			p.spin_mult = 0.80
			p.timing_window_mult = 1.04
			p.incoming_spin_sensitivity = 0.68
			p.spin_reversal = 0.0
			p.net_clearance_bias = -0.008
		Archetype.LONG_PIPS_CHOPPER:
			p.display_name = "Long-Pips Chopper"
			p.restitution = 0.78
			p.restitution_speed_drop = 0.0080
			p.friction = 0.06
			p.tangential_restitution = 0.0
			p.speed_mult = 0.84
			p.spin_mult = 0.92
			p.timing_window_mult = 1.22
			p.incoming_spin_sensitivity = 0.50
			p.spin_reversal = 0.62
			p.net_clearance_bias = 0.025
		_:
			p.display_name = "All-Round Inverted"
	return p
