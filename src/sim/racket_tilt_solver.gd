class_name RacketTiltSolver
extends RefCounted

const EXPECTED_ACTIONS: Array[StringName] = [
	&"idle_ready",
	&"aim_lock",
	&"focus_ready",
	&"walk_forward",
	&"walk_back",
	&"walk_left",
	&"walk_right",
	&"sidestep_left",
	&"sidestep_right",
	&"dive_left",
	&"dive_right",
	&"fh_drive_topspin",
	&"bh_drive_topspin",
	&"fh_sidespin_right",
	&"fh_sidespin_left",
	&"fh_flat_hit",
	&"fh_smash",
	&"fh_chop_backspin",
	&"bh_chop_backspin",
	&"push_short",
	&"push_long",
	&"fh_push",
	&"bh_push",
	&"serve_toss_stroke",
	&"off_balance_stumble",
]

const LOOPING_ACTIONS: Array[StringName] = [
	&"idle_ready",
	&"aim_lock",
	&"focus_ready",
	&"walk_forward",
	&"walk_back",
	&"walk_left",
	&"walk_right",
]

const MAX_TOPSPIN_CLOSE_DEG: float = 48.0
const MAX_BACKSPIN_OPEN_DEG: float = 52.0
const MAX_SIDESPIN_YAW_DEG: float = 32.0
const MAX_TIP_ROLL_DEG: float = 14.0


static func is_looping_action(action_name: StringName) -> bool:
	return LOOPING_ACTIONS.has(action_name)


static func contact_time_for_action(action_name: StringName) -> float:
	match action_name:
		&"fh_drive_topspin":
			return 18.0 / 30.0
		&"bh_drive_topspin":
			return 12.0 / 30.0
		&"fh_sidespin_right":
			return 14.0 / 30.0
		&"fh_sidespin_left":
			return 14.0 / 30.0
		&"fh_flat_hit":
			return 11.0 / 30.0
		&"fh_smash":
			return 12.0 / 30.0
		&"fh_chop_backspin":
			return 16.0 / 30.0
		&"bh_chop_backspin":
			return 16.0 / 30.0
		&"push_short":
			return 12.0 / 30.0
		&"push_long":
			return 13.0 / 30.0
		&"fh_push":
			return 13.0 / 30.0
		&"bh_push":
			return 13.0 / 30.0
		&"serve_toss_stroke":
			return 20.0 / 30.0
		&"off_balance_stumble":
			return 12.0 / 30.0
	return 0.0


static func solve_tilt_degrees(
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	is_backhand: bool = false,
	is_smash: bool = false
) -> Vector3:
	var top: float = clampf(topspin_input, -1.0, 1.0)
	var side: float = clampf(sidespin_input, -1.0, 1.0)
	var y_deg: float = 0.0
	var side_scale: float = 1.0

	match mode:
		TableSpec.ShotMode.DRIVE:
			if top >= 0.0:
				y_deg = lerpf(6.0, MAX_TOPSPIN_CLOSE_DEG, top)
			else:
				y_deg = lerpf(6.0, -44.0, -top)
		TableSpec.ShotMode.CHOP:
			if top <= 0.0:
				y_deg = lerpf(-18.0, -MAX_BACKSPIN_OPEN_DEG, -top)
			else:
				y_deg = lerpf(-18.0, -6.0, top)
		TableSpec.ShotMode.PUSH:
			if top <= 0.0:
				y_deg = lerpf(-16.0, -46.0, -top)
			else:
				y_deg = lerpf(-16.0, -4.0, top)
		TableSpec.ShotMode.FLAT_HIT:
			if is_smash:
				y_deg = 24.0 + top * 12.0
				side_scale = 0.5
			else:
				y_deg = top * 18.0

	y_deg = clampf(y_deg, -MAX_BACKSPIN_OPEN_DEG, MAX_TOPSPIN_CLOSE_DEG)
	var x_deg: float = clampf(-MAX_SIDESPIN_YAW_DEG * side * side_scale, -MAX_SIDESPIN_YAW_DEG, MAX_SIDESPIN_YAW_DEG)
	var z_deg: float = clampf(MAX_TIP_ROLL_DEG * side * side_scale, -MAX_TIP_ROLL_DEG, MAX_TIP_ROLL_DEG)

	if is_backhand:
		y_deg = -y_deg
		x_deg = -x_deg

	return Vector3(x_deg, y_deg, z_deg)


static func degrees_to_quaternion(tilt_degrees: Vector3) -> Quaternion:
	var rad: Vector3 = Vector3(
		deg_to_rad(tilt_degrees.x),
		deg_to_rad(tilt_degrees.y),
		deg_to_rad(tilt_degrees.z)
	)
	return Basis.from_euler(rad, EULER_ORDER_XYZ).get_rotation_quaternion()


static func solve_tilt_quaternion(
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	is_backhand: bool = false,
	is_smash: bool = false
) -> Quaternion:
	return degrees_to_quaternion(solve_tilt_degrees(mode, topspin_input, sidespin_input, is_backhand, is_smash))


static func nominal_tilt_degrees(action_name: StringName) -> Vector3:
	match action_name:
		&"fh_drive_topspin":
			return Vector3(0.0, 38.0, 0.0)
		&"bh_drive_topspin":
			return Vector3(0.0, -38.0, 0.0)
		&"fh_sidespin_right":
			return Vector3(-30.0, 20.0, 0.0)
		&"fh_sidespin_left":
			return Vector3(24.0, 14.0, -14.0)
		&"fh_flat_hit":
			return Vector3(0.0, 6.0, 0.0)
		&"fh_smash":
			return Vector3(0.0, 22.0, 0.0)
		&"fh_chop_backspin":
			return Vector3(0.0, -48.0, 0.0)
		&"bh_chop_backspin":
			return Vector3(0.0, 46.0, 0.0)
		&"push_short":
			return Vector3(0.0, -38.0, 0.0)
		&"push_long":
			return Vector3(0.0, -44.0, 0.0)
		&"fh_push":
			return Vector3(0.0, -38.0, 0.0)
		&"bh_push":
			return Vector3(0.0, 38.0, 0.0)
		&"serve_toss_stroke":
			return Vector3(26.0, -34.0, 0.0)
		&"off_balance_stumble":
			return Vector3(0.0, -34.0, 0.0)
		&"aim_lock":
			return Vector3(0.0, 12.0, 0.0)
		&"focus_ready":
			return Vector3(0.0, 14.0, 0.0)
	return Vector3.ZERO


static func solve_additive_delta_degrees(
	action_name: StringName,
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	is_backhand: bool = false,
	is_smash: bool = false
) -> Vector3:
	var target_deg: Vector3 = solve_tilt_degrees(mode, topspin_input, sidespin_input, is_backhand, is_smash)
	var delta_deg: Vector3 = target_deg - nominal_tilt_degrees(action_name)
	return Vector3(
		clampf(delta_deg.x, -MAX_SIDESPIN_YAW_DEG, MAX_SIDESPIN_YAW_DEG),
		clampf(delta_deg.y, -MAX_BACKSPIN_OPEN_DEG, MAX_TOPSPIN_CLOSE_DEG),
		clampf(delta_deg.z, -MAX_TIP_ROLL_DEG, MAX_TIP_ROLL_DEG)
	)


static func action_for_shot(
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	_stroke_distance: float = 0.5,
	is_backhand: bool = false,
	is_smash: bool = false
) -> StringName:
	match mode:
		TableSpec.ShotMode.FLAT_HIT:
			if is_smash:
				return &"fh_smash"
			return &"fh_flat_hit"
		TableSpec.ShotMode.CHOP:
			return &"bh_chop_backspin" if is_backhand else &"fh_chop_backspin"
		TableSpec.ShotMode.PUSH:
			return &"bh_push" if is_backhand else &"fh_push"
		TableSpec.ShotMode.DRIVE:
			if is_backhand:
				return &"bh_drive_topspin"
			if absf(sidespin_input) >= 0.45 and absf(sidespin_input) > absf(topspin_input):
				return &"fh_sidespin_right" if sidespin_input > 0.0 else &"fh_sidespin_left"
			return &"fh_drive_topspin"
	return &"idle_ready"
