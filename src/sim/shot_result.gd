class_name ShotResult
extends RefCounted

enum ContactPhase {
	ON_THE_RISE,
	AT_APEX,
	FALLING,
	BELOW_TABLE,
}

var launch_velocity: Vector3 = Vector3.ZERO
var launch_spin: Vector3 = Vector3.ZERO
var quality: TableSpec.ShotQuality = TableSpec.ShotQuality.CLEAN
var contact_phase: ContactPhase = ContactPhase.AT_APEX
var expected_landing_xz: Vector2 = Vector2.ZERO
var net_clearance: float = 0.0
var is_smash: bool = false
var incoming_spin_deflection: Vector3 = Vector3.ZERO
var spin_transfer_bonus: float = 0.0
var post_bounce_velocity: Vector3 = Vector3.ZERO
var post_bounce_lateral_kick: float = 0.0
var post_bounce_forward_kick: float = 0.0
