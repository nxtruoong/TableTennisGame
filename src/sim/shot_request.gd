class_name ShotRequest
extends RefCounted

var striker: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER
var contact_position: Vector3 = Vector3(0.0, 0.9, 1.2)
var incoming_velocity: Vector3 = Vector3.ZERO
var incoming_spin: Vector3 = Vector3.ZERO
var racket_spin_impact: float = 1.0
var table_spin_impact: float = 1.0
var target_xz: Vector2 = Vector2(0.0, -0.85)
var mode: TableSpec.ShotMode = TableSpec.ShotMode.DRIVE
var sidespin_input: float = 0.0
var topspin_input: float = 0.0
var stroke_speed: float = 0.65
var stroke_distance: float = 0.6
var preparation: float = 0.0
var timing_error: float = 0.0
var timing_window_scale: float = 1.0
var early_rise_timing_mult: float = 0.48
var in_sweet_spot: bool = false
var ball_speed_mult: float = 1.0
var balance: float = 1.0
var rubber: RubberProfile = null
var auto_racket_angle: bool = true
var face_angle_error_deg: Vector2 = Vector2.ZERO
