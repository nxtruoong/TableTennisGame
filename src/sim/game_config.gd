class_name GameConfig
extends RefCounted

enum ShotSpeedCategory {
	TOPSPIN,
	SIDESPIN,
	CHOP,
	PUSH,
	FLAT_SMASH,
	SERVE,
}

const MIN_SPEED_LEVEL: int = 1
const MAX_SPEED_LEVEL: int = 10
const DEFAULT_SPEED_LEVEL: int = 6
const MIN_TIME_SCALE: float = 0.28
const MAX_TIME_SCALE: float = 1.00

const MIN_BALL_PACE_LEVEL: int = 1
const MAX_BALL_PACE_LEVEL: int = 10
const DEFAULT_BALL_PACE_LEVEL: int = 5
const MIN_BALL_PACE_SCALE: float = 0.40
const MAX_BALL_PACE_SCALE: float = 1.00
const DEFAULT_AUTO_RACKET_ANGLE: bool = true

const MIN_MOVE_SPEED_LEVEL: int = 1
const MAX_MOVE_SPEED_LEVEL: int = 10
const DEFAULT_MOVE_SPEED_LEVEL: int = 6
const MIN_MOVE_SPEED_SCALE: float = 0.60
const MAX_MOVE_SPEED_SCALE: float = 1.50

const MIN_SWIPE_SENSITIVITY_LEVEL: int = 1
const MAX_SWIPE_SENSITIVITY_LEVEL: int = 10
const DEFAULT_SWIPE_SENSITIVITY_LEVEL: int = 5
const MIN_SWIPE_SENSITIVITY_SCALE: float = 0.45
const MAX_SWIPE_SENSITIVITY_SCALE: float = 1.80

const MIN_TIMING_STRICTNESS_LEVEL: int = 1
const MAX_TIMING_STRICTNESS_LEVEL: int = 10
const DEFAULT_TIMING_STRICTNESS_LEVEL: int = 6
const MAX_TIMING_WINDOW_SCALE: float = 1.35
const MIN_TIMING_WINDOW_SCALE: float = 0.55
const MAX_EARLY_RISE_TIMING_MULT: float = 0.64
const MIN_EARLY_RISE_TIMING_MULT: float = 0.32

const MIN_SHOT_BALL_SPEED_LEVEL: int = 1
const MAX_SHOT_BALL_SPEED_LEVEL: int = 10
const MIN_SHOT_BALL_SPEED_SCALE: float = 0.52
const MAX_SHOT_BALL_SPEED_SCALE: float = 1.24

const DEFAULT_TOPSPIN_SPEED_LEVEL: int = 4
const DEFAULT_SIDESPIN_SPEED_LEVEL: int = 5
const DEFAULT_CHOP_SPEED_LEVEL: int = 6
const DEFAULT_PUSH_SPEED_LEVEL: int = 6
const DEFAULT_FLAT_SMASH_SPEED_LEVEL: int = 5
const DEFAULT_SERVE_SPEED_LEVEL: int = 6

var speed_level: int = DEFAULT_SPEED_LEVEL
var ball_pace_level: int = DEFAULT_BALL_PACE_LEVEL
var auto_racket_angle: bool = DEFAULT_AUTO_RACKET_ANGLE
var move_speed_level: int = DEFAULT_MOVE_SPEED_LEVEL
var swipe_sensitivity_level: int = DEFAULT_SWIPE_SENSITIVITY_LEVEL
var timing_strictness_level: int = DEFAULT_TIMING_STRICTNESS_LEVEL

var topspin_speed_level: int = DEFAULT_TOPSPIN_SPEED_LEVEL
var sidespin_speed_level: int = DEFAULT_SIDESPIN_SPEED_LEVEL
var chop_speed_level: int = DEFAULT_CHOP_SPEED_LEVEL
var push_speed_level: int = DEFAULT_PUSH_SPEED_LEVEL
var flat_smash_speed_level: int = DEFAULT_FLAT_SMASH_SPEED_LEVEL
var serve_speed_level: int = DEFAULT_SERVE_SPEED_LEVEL


static func time_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	var t: float = float(clamped - MIN_SPEED_LEVEL) / float(MAX_SPEED_LEVEL - MIN_SPEED_LEVEL)
	return lerpf(MIN_TIME_SCALE, MAX_TIME_SCALE, t)


static func ball_pace_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_BALL_PACE_LEVEL, MAX_BALL_PACE_LEVEL)
	var t: float = float(clamped - MIN_BALL_PACE_LEVEL) / float(MAX_BALL_PACE_LEVEL - MIN_BALL_PACE_LEVEL)
	return lerpf(MIN_BALL_PACE_SCALE, MAX_BALL_PACE_SCALE, t)


static func move_speed_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_MOVE_SPEED_LEVEL, MAX_MOVE_SPEED_LEVEL)
	var t: float = float(clamped - MIN_MOVE_SPEED_LEVEL) / float(MAX_MOVE_SPEED_LEVEL - MIN_MOVE_SPEED_LEVEL)
	return lerpf(MIN_MOVE_SPEED_SCALE, MAX_MOVE_SPEED_SCALE, t)


static func swipe_sensitivity_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_SWIPE_SENSITIVITY_LEVEL, MAX_SWIPE_SENSITIVITY_LEVEL)
	var t: float = float(clamped - MIN_SWIPE_SENSITIVITY_LEVEL) / float(MAX_SWIPE_SENSITIVITY_LEVEL - MIN_SWIPE_SENSITIVITY_LEVEL)
	return lerpf(MIN_SWIPE_SENSITIVITY_SCALE, MAX_SWIPE_SENSITIVITY_SCALE, t)


static func timing_window_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_TIMING_STRICTNESS_LEVEL, MAX_TIMING_STRICTNESS_LEVEL)
	var t: float = float(clamped - MIN_TIMING_STRICTNESS_LEVEL) / float(MAX_TIMING_STRICTNESS_LEVEL - MIN_TIMING_STRICTNESS_LEVEL)
	return lerpf(MAX_TIMING_WINDOW_SCALE, MIN_TIMING_WINDOW_SCALE, t)


static func early_rise_timing_mult_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_TIMING_STRICTNESS_LEVEL, MAX_TIMING_STRICTNESS_LEVEL)
	var t: float = float(clamped - MIN_TIMING_STRICTNESS_LEVEL) / float(MAX_TIMING_STRICTNESS_LEVEL - MIN_TIMING_STRICTNESS_LEVEL)
	return lerpf(MAX_EARLY_RISE_TIMING_MULT, MIN_EARLY_RISE_TIMING_MULT, t)


static func shot_speed_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_SHOT_BALL_SPEED_LEVEL, MAX_SHOT_BALL_SPEED_LEVEL)
	var t: float = float(clamped - MIN_SHOT_BALL_SPEED_LEVEL) / float(MAX_SHOT_BALL_SPEED_LEVEL - MIN_SHOT_BALL_SPEED_LEVEL)
	return lerpf(MIN_SHOT_BALL_SPEED_SCALE, MAX_SHOT_BALL_SPEED_SCALE, t)


func reset_defaults() -> void:
	speed_level = DEFAULT_SPEED_LEVEL
	ball_pace_level = DEFAULT_BALL_PACE_LEVEL
	auto_racket_angle = DEFAULT_AUTO_RACKET_ANGLE
	move_speed_level = DEFAULT_MOVE_SPEED_LEVEL
	swipe_sensitivity_level = DEFAULT_SWIPE_SENSITIVITY_LEVEL
	timing_strictness_level = DEFAULT_TIMING_STRICTNESS_LEVEL
	topspin_speed_level = DEFAULT_TOPSPIN_SPEED_LEVEL
	sidespin_speed_level = DEFAULT_SIDESPIN_SPEED_LEVEL
	chop_speed_level = DEFAULT_CHOP_SPEED_LEVEL
	push_speed_level = DEFAULT_PUSH_SPEED_LEVEL
	flat_smash_speed_level = DEFAULT_FLAT_SMASH_SPEED_LEVEL
	serve_speed_level = DEFAULT_SERVE_SPEED_LEVEL


func set_speed_level(level: int) -> int:
	speed_level = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	return speed_level


func adjust_speed_level(delta: int) -> int:
	return set_speed_level(speed_level + delta)


func time_scale() -> float:
	return time_scale_for_level(speed_level)


func set_ball_pace_level(level: int) -> int:
	ball_pace_level = clampi(level, MIN_BALL_PACE_LEVEL, MAX_BALL_PACE_LEVEL)
	return ball_pace_level


func adjust_ball_pace_level(delta: int) -> int:
	return set_ball_pace_level(ball_pace_level + delta)


func ball_pace_scale() -> float:
	return ball_pace_scale_for_level(ball_pace_level)


func set_auto_racket_angle(enabled: bool) -> bool:
	auto_racket_angle = enabled
	return auto_racket_angle


func set_move_speed_level(level: int) -> int:
	move_speed_level = clampi(level, MIN_MOVE_SPEED_LEVEL, MAX_MOVE_SPEED_LEVEL)
	return move_speed_level


func adjust_move_speed_level(delta: int) -> int:
	return set_move_speed_level(move_speed_level + delta)


func move_speed_scale() -> float:
	return move_speed_scale_for_level(move_speed_level)


func set_swipe_sensitivity_level(level: int) -> int:
	swipe_sensitivity_level = clampi(level, MIN_SWIPE_SENSITIVITY_LEVEL, MAX_SWIPE_SENSITIVITY_LEVEL)
	return swipe_sensitivity_level


func adjust_swipe_sensitivity_level(delta: int) -> int:
	return set_swipe_sensitivity_level(swipe_sensitivity_level + delta)


func swipe_sensitivity_scale() -> float:
	return swipe_sensitivity_scale_for_level(swipe_sensitivity_level)


func set_timing_strictness_level(level: int) -> int:
	timing_strictness_level = clampi(level, MIN_TIMING_STRICTNESS_LEVEL, MAX_TIMING_STRICTNESS_LEVEL)
	return timing_strictness_level


func adjust_timing_strictness_level(delta: int) -> int:
	return set_timing_strictness_level(timing_strictness_level + delta)


func timing_window_scale() -> float:
	return timing_window_scale_for_level(timing_strictness_level)


func early_rise_timing_mult() -> float:
	return early_rise_timing_mult_for_level(timing_strictness_level)


func get_shot_speed_level(cat: ShotSpeedCategory) -> int:
	match cat:
		ShotSpeedCategory.TOPSPIN:
			return topspin_speed_level
		ShotSpeedCategory.SIDESPIN:
			return sidespin_speed_level
		ShotSpeedCategory.CHOP:
			return chop_speed_level
		ShotSpeedCategory.PUSH:
			return push_speed_level
		ShotSpeedCategory.FLAT_SMASH:
			return flat_smash_speed_level
		ShotSpeedCategory.SERVE:
			return serve_speed_level
	return DEFAULT_TOPSPIN_SPEED_LEVEL


func set_shot_speed_level(cat: ShotSpeedCategory, level: int) -> int:
	var clamped: int = clampi(level, MIN_SHOT_BALL_SPEED_LEVEL, MAX_SHOT_BALL_SPEED_LEVEL)
	match cat:
		ShotSpeedCategory.TOPSPIN:
			topspin_speed_level = clamped
		ShotSpeedCategory.SIDESPIN:
			sidespin_speed_level = clamped
		ShotSpeedCategory.CHOP:
			chop_speed_level = clamped
		ShotSpeedCategory.PUSH:
			push_speed_level = clamped
		ShotSpeedCategory.FLAT_SMASH:
			flat_smash_speed_level = clamped
		ShotSpeedCategory.SERVE:
			serve_speed_level = clamped
	return clamped


func adjust_shot_speed_level(cat: ShotSpeedCategory, delta: int) -> int:
	return set_shot_speed_level(cat, get_shot_speed_level(cat) + delta)


func shot_speed_scale(cat: ShotSpeedCategory) -> float:
	return shot_speed_scale_for_level(get_shot_speed_level(cat))


func ball_speed_mult_for_request(req: ShotRequest, is_serve: bool = false) -> float:
	if is_serve:
		return shot_speed_scale(ShotSpeedCategory.SERVE)
	match req.mode:
		TableSpec.ShotMode.CHOP:
			return shot_speed_scale(ShotSpeedCategory.CHOP)
		TableSpec.ShotMode.PUSH:
			return shot_speed_scale(ShotSpeedCategory.PUSH)
		TableSpec.ShotMode.FLAT_HIT:
			return shot_speed_scale(ShotSpeedCategory.FLAT_SMASH)
		TableSpec.ShotMode.DRIVE:
			if absf(req.sidespin_input) > maxf(req.topspin_input, 0.25):
				return shot_speed_scale(ShotSpeedCategory.SIDESPIN)
			return shot_speed_scale(ShotSpeedCategory.TOPSPIN)
	return shot_speed_scale(ShotSpeedCategory.TOPSPIN)
