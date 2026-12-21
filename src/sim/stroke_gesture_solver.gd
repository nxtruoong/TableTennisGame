class_name StrokeGestureSolver
extends RefCounted

const DOWN_CHOP_THRESHOLD_PX: float = 36.0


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


static func solve_stance_gesture(
	stance: TableSpec.Stance,
	btn_top: bool,
	btn_back: bool,
	btn_left: bool,
	btn_right: bool,
	btn_flat: bool,
	swipe_delta_px: Vector2,
	peak_vel_px_per_sec: float,
	viewport_size: Vector2,
	sensitivity_scale: float = 1.0
) -> Dictionary:
	var vp_h: float = maxf(viewport_size.y, 1.0)
	var norm_vel: float = (maxf(peak_vel_px_per_sec, 0.0) / vp_h) * clampf(sensitivity_scale, 0.35, 2.20)
	var speed_band: String = "SLOW"
	var stroke_speed: float = 0.22
	if norm_vel < 0.75:
		speed_band = "SLOW"
		stroke_speed = lerpf(0.22, 0.48, norm_vel / 0.75)
	elif norm_vel < 1.65:
		speed_band = "MED"
		stroke_speed = lerpf(0.48, 0.82, (norm_vel - 0.75) / 0.90)
	else:
		speed_band = "FAST"
		stroke_speed = lerpf(0.82, 1.24, clampf((norm_vel - 1.65) / 1.40, 0.0, 1.0))

	var dy_up: float = -swipe_delta_px.y
	var raw_chord: Vector2 = resolve_spin_chord(btn_top, btn_back, btn_left, btn_right, btn_flat)
	var topspin_in: float = raw_chord.x
	var sidespin_in: float = raw_chord.y
	var stripped_forbidden_spin: bool = false
	var mode: TableSpec.ShotMode = TableSpec.ShotMode.DRIVE
	var stroke_distance: float = clampf(maxf(absf(dy_up) / (vp_h * 0.24), (stroke_speed - 0.22) / 0.95), 0.20, 1.0)

	if stance == TableSpec.Stance.PUSH:
		mode = TableSpec.ShotMode.PUSH
		if topspin_in > 0.0:
			topspin_in = 0.0
			stripped_forbidden_spin = true
		elif topspin_in < 0.0:
			topspin_in = -0.90
		else:
			topspin_in = 0.0
		stroke_distance = clampf(maxf(absf(dy_up) / (vp_h * 0.22), (stroke_speed - 0.22) / 0.85), 0.12, 0.96)
	else:
		if dy_up < -DOWN_CHOP_THRESHOLD_PX:
			mode = TableSpec.ShotMode.CHOP
			if topspin_in > 0.0:
				topspin_in = 0.0
				stripped_forbidden_spin = true
			if topspin_in < 0.0:
				topspin_in = -1.0
			elif absf(sidespin_in) > 0.05 and not stripped_forbidden_spin and not btn_flat and not btn_top:
				topspin_in = -0.35
			else:
				topspin_in = 0.0
		else:
			if topspin_in < 0.0:
				topspin_in = 0.0
				stripped_forbidden_spin = true
			topspin_in = clampf(topspin_in, 0.0, 1.0)
			if topspin_in <= 0.001 and absf(sidespin_in) < 0.05:
				mode = TableSpec.ShotMode.FLAT_HIT
			else:
				mode = TableSpec.ShotMode.DRIVE

	return {
		"mode": mode,
		"topspin_input": topspin_in,
		"sidespin_input": sidespin_in,
		"stroke_speed": stroke_speed,
		"stroke_distance": stroke_distance,
		"speed_band": speed_band,
		"stripped_forbidden_spin": stripped_forbidden_spin,
		"norm_velocity": norm_vel,
	}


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
