class_name StrokeGestureSolver
extends RefCounted

static func resolve_spin_chord(
	btn_top: bool,
	btn_back: bool,
	btn_left: bool,
	btn_right: bool,
	btn_flat: bool
) -> Vector2:
	var topspin_raw: float = (1.0 if btn_top else 0.0) - (1.0 if btn_back else 0.0)
	var sidespin_raw: float = (1.0 if btn_right else 0.0) - (1.0 if btn_left else 0.0)
	if btn_flat:
		topspin_raw = 0.0
	return Vector2(topspin_raw, sidespin_raw)


static func held_shot(stance: TableSpec.Stance, chord: Vector2, charge: float, aim: Vector2) -> ShotRequest:
	var req := ShotRequest.new()
	req.preparation = clampf(charge, 0.0, 1.0)
	req.target_xz = aim
	var brush := lerpf(0.28, 1.0, req.preparation)
	req.topspin_input = chord.x * brush
	req.sidespin_input = chord.y * brush
	req.stroke_speed = lerpf(0.23, 0.78, req.preparation)
	if stance == TableSpec.Stance.PUSH:
		req.mode = TableSpec.ShotMode.PUSH
		req.topspin_input = minf(0.0, req.topspin_input)
		req.stroke_distance = clampf(inverse_lerp(StrokeProfile.PUSH_SHORT, StrokeProfile.PUSH_DEEP, absf(aim.y)), 0.0, 1.0)
	elif chord.x < 0.0:
		req.mode = TableSpec.ShotMode.CHOP
	elif chord.is_zero_approx():
		req.mode = TableSpec.ShotMode.FLAT_HIT
		req.stroke_speed = 0.63
	else:
		req.mode = TableSpec.ShotMode.DRIVE
	return req


static func compute_timing_error(
	ball_z: float,
	player_z: float,
	side: TableSpec.CourtSide,
	ball_vel_y: float = 0.0
) -> float:
	var side_sign: float = 1.0 if side == TableSpec.CourtSide.PLAYER else -1.0
	var optimal_z: float = player_z - 0.50 * side_sign
	var raw_err: float = (ball_z - optimal_z) * side_sign * 0.42
	if ball_vel_y > 0.25:
		var rise_penalty: float = 0.045 * clampf(ball_vel_y / 3.5, 0.0, 1.0)
		var penalty_sign: float = -1.0 if raw_err <= 0.0 else 1.0
		raw_err += penalty_sign * rise_penalty
	return clampf(raw_err, -0.35, 0.35)
