class_name RallyReplayBuffer
extends RefCounted

const MAX_FRAMES: int = 480
const SAMPLE_INTERVAL: float = 1.0 / 60.0

var _frames: Array[Dictionary] = []
var _sample_accum: float = 0.0


func clear() -> void:
	_frames.clear()
	_sample_accum = 0.0


func size() -> int:
	return _frames.size()


func is_empty() -> bool:
	return _frames.is_empty()


func record_step(
	dt: float,
	ball: BallState,
	player_fw: PlayerFootworkState,
	player_action: StringName,
	opp_fw: PlayerFootworkState,
	opp_action: StringName,
	active_dir_z: float
) -> bool:
	_sample_accum += maxf(dt, 0.0)
	if _sample_accum < SAMPLE_INTERVAL and not _frames.is_empty():
		return false
	while _sample_accum >= SAMPLE_INTERVAL:
		_sample_accum -= SAMPLE_INTERVAL
	var snap: Dictionary = {
		"ball_pos": ball.position,
		"ball_vel": ball.velocity,
		"ball_spin": ball.spin,
		"player_pos": player_fw.position_xz,
		"player_yaw": player_fw.facing_yaw_rad,
		"player_lean": player_fw.body_lean_deg,
		"player_action": player_action,
		"opp_pos": opp_fw.position_xz,
		"opp_yaw": opp_fw.facing_yaw_rad,
		"opp_lean": opp_fw.body_lean_deg,
		"opp_action": opp_action,
		"active_dir_z": active_dir_z,
	}
	_frames.append(snap)
	if _frames.size() > MAX_FRAMES:
		_frames.pop_front()
	return true


func duration_sec() -> float:
	if _frames.size() <= 1:
		return 0.0
	return float(_frames.size() - 1) * SAMPLE_INTERVAL


func sample_at_time(t_sec: float) -> Dictionary:
	if _frames.is_empty():
		return {}
	var max_idx: int = _frames.size() - 1
	var f_pos: float = clampf(t_sec / SAMPLE_INTERVAL, 0.0, float(max_idx))
	var i0: int = int(floorf(f_pos))
	var i1: int = mini(i0 + 1, max_idx)
	var u: float = f_pos - float(i0)
	var a: Dictionary = _frames[i0]
	var b: Dictionary = _frames[i1]
	return {
		"ball_pos": (a["ball_pos"] as Vector3).lerp(b["ball_pos"] as Vector3, u),
		"ball_vel": (a["ball_vel"] as Vector3).lerp(b["ball_vel"] as Vector3, u),
		"ball_spin": (a["ball_spin"] as Vector3).lerp(b["ball_spin"] as Vector3, u),
		"player_pos": (a["player_pos"] as Vector2).lerp(b["player_pos"] as Vector2, u),
		"player_yaw": lerp_angle(float(a["player_yaw"]), float(b["player_yaw"]), u),
		"player_lean": (a["player_lean"] as Vector2).lerp(b["player_lean"] as Vector2, u),
		"player_action": a["player_action"],
		"opp_pos": (a["opp_pos"] as Vector2).lerp(b["opp_pos"] as Vector2, u),
		"opp_yaw": lerp_angle(float(a["opp_yaw"]), float(b["opp_yaw"]), u),
		"opp_lean": (a["opp_lean"] as Vector2).lerp(b["opp_lean"] as Vector2, u),
		"opp_action": a["opp_action"],
		"active_dir_z": a["active_dir_z"],
	}
