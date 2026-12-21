class_name StrokeGestureSolver
extends RefCounted

const DOWN_CHOP_THRESHOLD_PX: float = 42.0
const SIDE_SWIPE_THRESHOLD_PX: float = 26.0


static func solve_gesture(
	base_mode: TableSpec.ShotMode,
	base_topspin: float,
	base_sidespin: float,
	start_mouse: Vector2,
	end_mouse: Vector2,
	viewport_size: Vector2,
	charge_time_sec: float,
	peak_swipe_speed_norm: float
) -> Dictionary:
	var vp_w: float = maxf(viewport_size.x, 1.0)
	var vp_h: float = maxf(viewport_size.y, 1.0)
	var dy_up: float = start_mouse.y - end_mouse.y
	var dx_right: float = end_mouse.x - start_mouse.x

	var travel_norm: float = clampf(absf(dy_up) / (vp_h * 0.24), 0.14, 1.0)
	var swipe_vec_norm: float = Vector2(dx_right / vp_w, dy_up / vp_h).length()
	var speed_from_swipe: float = clampf(swipe_vec_norm * 1.9 + peak_swipe_speed_norm * 0.42, 0.0, 0.72)
	var stroke_speed: float = clampf(0.34 + charge_time_sec * 1.05 + speed_from_swipe, 0.28, 1.28)

	var mode: TableSpec.ShotMode = base_mode
	var topspin_in: float = base_topspin
	var sidespin_in: float = base_sidespin

	if base_mode == TableSpec.ShotMode.DRIVE:
		if dy_up < -DOWN_CHOP_THRESHOLD_PX:
			mode = TableSpec.ShotMode.CHOP
			topspin_in = -clampf(0.75 + absf(dy_up) / (vp_h * 0.35), 0.75, 1.0)
		elif dy_up > 24.0:
			var up_brush: float = clampf(dy_up / (vp_h * 0.22), 0.0, 1.0)
			topspin_in = clampf(maxf(base_topspin, 0.55) + up_brush * 0.35, -1.0, 1.0)
	elif base_mode == TableSpec.ShotMode.PUSH:
		travel_norm = clampf(absf(dy_up) / (vp_h * 0.22), 0.10, 1.0)
		if absf(dy_up) < 16.0:
			travel_norm = clampf(0.18 + charge_time_sec * 1.6, 0.12, 0.95)

	if absf(dx_right) >= SIDE_SWIPE_THRESHOLD_PX:
		var side_delta: float = clampf(dx_right / (vp_w * 0.14), -0.90, 0.90)
		sidespin_in = clampf(sidespin_in + side_delta, -1.0, 1.0)

	return {
		"mode": mode,
		"topspin_input": topspin_in,
		"sidespin_input": sidespin_in,
		"stroke_speed": stroke_speed,
		"stroke_distance": travel_norm,
	}


static func compute_timing_error(ball_z: float, player_z: float, side: TableSpec.CourtSide) -> float:
	var side_sign: float = 1.0 if side == TableSpec.CourtSide.PLAYER else -1.0
	var optimal_z: float = player_z - 0.50 * side_sign
	return clampf((ball_z - optimal_z) * side_sign * 0.22, -0.35, 0.35)
