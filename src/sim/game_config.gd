class_name GameConfig
extends RefCounted

const MIN_SPEED_LEVEL: int = 1
const MAX_SPEED_LEVEL: int = 10
const DEFAULT_SPEED_LEVEL: int = 6
const MIN_TIME_SCALE: float = 0.28
const MAX_TIME_SCALE: float = 1.00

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

var speed_level: int = DEFAULT_SPEED_LEVEL
var swipe_sensitivity_level: int = DEFAULT_SWIPE_SENSITIVITY_LEVEL
var timing_strictness_level: int = DEFAULT_TIMING_STRICTNESS_LEVEL


static func time_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	var t: float = float(clamped - MIN_SPEED_LEVEL) / float(MAX_SPEED_LEVEL - MIN_SPEED_LEVEL)
	return lerpf(MIN_TIME_SCALE, MAX_TIME_SCALE, t)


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


func set_speed_level(level: int) -> int:
	speed_level = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	return speed_level


func adjust_speed_level(delta: int) -> int:
	return set_speed_level(speed_level + delta)


func time_scale() -> float:
	return time_scale_for_level(speed_level)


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
