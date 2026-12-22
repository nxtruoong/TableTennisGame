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
var racket_spin_delta: Vector3 = Vector3.ZERO
var quality: TableSpec.ShotQuality = TableSpec.ShotQuality.CLEAN
var contact_phase: ContactPhase = ContactPhase.AT_APEX
var expected_landing_xz: Vector2 = Vector2.ZERO
var net_clearance: float = 0.0
var is_smash: bool = false
var face_normal: Vector3 = Vector3(0.0, 0.0, -1.0)
var racket_velocity: Vector3 = Vector3.ZERO
var contact_point: Vector3 = Vector3.ZERO
var applied_face_pitch_deg: float = 0.0
var assist_used: bool = false
var post_bounce_velocity: Vector3 = Vector3.ZERO
var post_bounce_lateral_kick: float = 0.0
var post_bounce_forward_kick: float = 0.0
