class_name GameConfig
extends RefCounted

const MIN_SPEED_LEVEL: int = 1
const MAX_SPEED_LEVEL: int = 10
const DEFAULT_SPEED_LEVEL: int = 6
const MIN_TIME_SCALE: float = 0.28
const MAX_TIME_SCALE: float = 1.00

var speed_level: int = DEFAULT_SPEED_LEVEL


static func time_scale_for_level(level: int) -> float:
	var clamped: int = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	var t: float = float(clamped - MIN_SPEED_LEVEL) / float(MAX_SPEED_LEVEL - MIN_SPEED_LEVEL)
	return lerpf(MIN_TIME_SCALE, MAX_TIME_SCALE, t)


func set_speed_level(level: int) -> int:
	speed_level = clampi(level, MIN_SPEED_LEVEL, MAX_SPEED_LEVEL)
	return speed_level


func adjust_speed_level(delta: int) -> int:
	return set_speed_level(speed_level + delta)


func time_scale() -> float:
	return time_scale_for_level(speed_level)
