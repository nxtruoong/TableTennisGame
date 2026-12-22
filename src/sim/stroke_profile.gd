class_name StrokeProfile
extends RefCounted

enum StrokeKind {
	DRIVE,
	CHOP,
	PUSH,
	FLAT_HIT,
	SMASH,
}

const SMASH_HEIGHT_THRESHOLD: float = TableSpec.TABLE_HEIGHT + 0.35
const BASE_CLEAN_TIMING_WINDOW: float = 0.14
const BASE_SWEET_TIMING_WINDOW: float = 0.08
const SWEET_SPOT_WINDOW_MULT: float = 1.45
const SWEET_SPOT_RESTITUTION_BONUS: float = 0.045
const SWEET_SPOT_TANGENTIAL_BONUS: float = 0.05

var kind: StrokeKind = StrokeKind.DRIVE
var nominal_face_pitch_deg: float = -12.0
var spin_chord_pitch_gain_deg: float = 14.0
var swing_forward: float = 0.66
var swing_up: float = 0.75
var min_swing_speed: float = 10.0
var max_swing_speed: float = 22.0
var ideal_contact_height: float = TableSpec.TABLE_HEIGHT + 0.22
var ideal_phase: ShotResult.ContactPhase = ShotResult.ContactPhase.AT_APEX
var min_net_clearance: float = 0.055
var pitch_search_min_deg: float = -42.0
var pitch_search_max_deg: float = 36.0
var timing_pitch_gain_deg: float = 55.0
var timing_yaw_gain_deg: float = 42.0
var sidespin_brush_ratio: float = 0.36
var sidespin_yaw_comp_deg: float = 9.0


static func for_kind(stroke_kind: StrokeKind) -> StrokeProfile:
	var p: StrokeProfile = StrokeProfile.new()
	p.kind = stroke_kind
	match stroke_kind:
		StrokeKind.DRIVE:
			p.nominal_face_pitch_deg = -11.5
			p.spin_chord_pitch_gain_deg = 11.5
			var d_dir: Vector2 = Vector2(0.695, 0.719).normalized()
			p.swing_forward = d_dir.x
			p.swing_up = d_dir.y
			p.min_swing_speed = 10.0
			p.max_swing_speed = 22.0
			p.ideal_contact_height = TableSpec.TABLE_HEIGHT + 0.22
			p.ideal_phase = ShotResult.ContactPhase.AT_APEX
			p.min_net_clearance = 0.030
			p.pitch_search_min_deg = -38.0
			p.pitch_search_max_deg = 22.0
			p.timing_pitch_gain_deg = 58.0
			p.timing_yaw_gain_deg = 44.0
			p.sidespin_brush_ratio = 0.42
			p.sidespin_yaw_comp_deg = 19.5
		StrokeKind.CHOP:
			p.nominal_face_pitch_deg = 14.0
			p.spin_chord_pitch_gain_deg = 8.0
			var c_dir: Vector2 = Vector2(0.500, -0.866).normalized()
			p.swing_forward = c_dir.x
			p.swing_up = c_dir.y
			p.min_swing_speed = 5.0
			p.max_swing_speed = 10.0
			p.ideal_contact_height = TableSpec.TABLE_HEIGHT + 0.14
			p.ideal_phase = ShotResult.ContactPhase.FALLING
			p.min_net_clearance = 0.045
			p.pitch_search_min_deg = -6.0
			p.pitch_search_max_deg = 38.0
			p.timing_pitch_gain_deg = 50.0
			p.timing_yaw_gain_deg = 36.0
			p.sidespin_brush_ratio = 0.34
			p.sidespin_yaw_comp_deg = 10.0
		StrokeKind.PUSH:
			p.nominal_face_pitch_deg = 24.0
			p.spin_chord_pitch_gain_deg = 10.0
			var p_dir: Vector2 = Vector2(0.788, -0.616).normalized()
			p.swing_forward = p_dir.x
			p.swing_up = p_dir.y
			p.min_swing_speed = 2.0
			p.max_swing_speed = 4.4
			p.ideal_contact_height = TableSpec.TABLE_HEIGHT + 0.16
			p.ideal_phase = ShotResult.ContactPhase.AT_APEX
			p.min_net_clearance = 0.042
			p.pitch_search_min_deg = 4.0
			p.pitch_search_max_deg = 50.0
			p.timing_pitch_gain_deg = 42.0
			p.timing_yaw_gain_deg = 32.0
			p.sidespin_brush_ratio = 0.30
			p.sidespin_yaw_comp_deg = 5.5
		StrokeKind.FLAT_HIT:
			p.nominal_face_pitch_deg = -4.0
			p.spin_chord_pitch_gain_deg = 8.0
			var f_dir: Vector2 = Vector2(0.951, 0.309).normalized()
			p.swing_forward = f_dir.x
			p.swing_up = f_dir.y
			p.min_swing_speed = 4.5
			p.max_swing_speed = 10.5
			p.ideal_contact_height = TableSpec.TABLE_HEIGHT + 0.24
			p.ideal_phase = ShotResult.ContactPhase.AT_APEX
			p.min_net_clearance = 0.030
			p.pitch_search_min_deg = -28.0
			p.pitch_search_max_deg = 24.0
			p.timing_pitch_gain_deg = 54.0
			p.timing_yaw_gain_deg = 40.0
			p.sidespin_brush_ratio = 0.10
			p.sidespin_yaw_comp_deg = 2.5
		StrokeKind.SMASH:
			p.nominal_face_pitch_deg = -13.0
			p.spin_chord_pitch_gain_deg = 6.0
			var s_dir: Vector2 = Vector2(0.978, -0.208).normalized()
			p.swing_forward = s_dir.x
			p.swing_up = s_dir.y
			p.min_swing_speed = 14.0
			p.max_swing_speed = 24.0
			p.ideal_contact_height = TableSpec.TABLE_HEIGHT + 0.42
			p.ideal_phase = ShotResult.ContactPhase.AT_APEX
			p.min_net_clearance = 0.025
			p.pitch_search_min_deg = -34.0
			p.pitch_search_max_deg = 16.0
			p.timing_pitch_gain_deg = 52.0
			p.timing_yaw_gain_deg = 40.0
			p.sidespin_brush_ratio = 0.06
			p.sidespin_yaw_comp_deg = 1.5
	return p


static func kind_for_request(req: ShotRequest) -> StrokeKind:
	match req.mode:
		TableSpec.ShotMode.CHOP:
			return StrokeKind.CHOP
		TableSpec.ShotMode.PUSH:
			return StrokeKind.PUSH
		TableSpec.ShotMode.FLAT_HIT:
			if req.contact_position.y >= SMASH_HEIGHT_THRESHOLD:
				return StrokeKind.SMASH
			return StrokeKind.FLAT_HIT
		_:
			return StrokeKind.DRIVE


static func for_request(req: ShotRequest) -> StrokeProfile:
	return for_kind(kind_for_request(req))


func nominal_pitch_deg(topspin_input: float) -> float:
	var top: float = clampf(topspin_input, -1.0, 1.0)
	return clampf(nominal_face_pitch_deg - spin_chord_pitch_gain_deg * top, -52.0, 58.0)


func compute_swing_speed(req: ShotRequest) -> float:
	var clamped_speed: float = clampf(req.stroke_speed, 0.1, 1.5)
	var nominal_t: float = clampf((clamped_speed - 0.1) / 0.9, 0.0, 1.0)
	var speed: float = lerpf(min_swing_speed, max_swing_speed, nominal_t)
	if clamped_speed > 1.0:
		speed *= 1.0 + (clamped_speed - 1.0) * 0.55
	if kind == StrokeKind.PUSH:
		var dist_t: float = clampf(req.stroke_distance, 0.0, 1.0)
		speed *= lerpf(0.76, 1.16, dist_t)
	var clamped_balance: float = clampf(req.balance, 0.0, 1.0)
	var balance_deficit: float = maxf(0.0, 0.85 - clamped_balance) / 0.85
	if balance_deficit > 0.0:
		speed *= lerpf(1.0, 0.82, balance_deficit)
	speed *= clampf(req.ball_speed_mult, 0.40, 1.60)
	return speed


static func resolve_target_xz(req: ShotRequest) -> Vector2:
	var dir_z: float = -1.0 if req.striker == TableSpec.CourtSide.PLAYER else 1.0
	var resolved_x: float = clampf(req.target_xz.x, -TableSpec.HALF_WIDTH + 0.05, TableSpec.HALF_WIDTH - 0.05)
	if req.mode == TableSpec.ShotMode.PUSH:
		var push_depth: float = lerpf(0.36, 1.18, clampf(req.stroke_distance, 0.0, 1.0))
		return Vector2(resolved_x, dir_z * push_depth)
	var depth: float = absf(req.target_xz.y)
	if signf(req.target_xz.y) != dir_z or depth < 0.20:
		depth = clampf(depth, 0.35, TableSpec.HALF_LENGTH - 0.06)
	return Vector2(resolved_x, dir_z * depth)


static func compute_timing_windows(req: ShotRequest, phase: ShotResult.ContactPhase, rubber: RubberProfile) -> Vector2:
	var phase_mult: float = 1.0
	var incoming_speed: float = req.incoming_velocity.length()
	if phase == ShotResult.ContactPhase.BELOW_TABLE:
		phase_mult = 0.92
	elif incoming_speed > 0.1:
		if phase == ShotResult.ContactPhase.ON_THE_RISE:
			phase_mult = clampf(req.early_rise_timing_mult, 0.25, 0.90)
		elif phase == ShotResult.ContactPhase.AT_APEX:
			phase_mult = 1.12
	var clamped_balance: float = clampf(req.balance, 0.0, 1.0)
	var timing_scale: float = rubber.timing_window_mult * phase_mult * clampf(req.timing_window_scale, 0.40, 1.60)
	if req.in_sweet_spot:
		timing_scale *= SWEET_SPOT_WINDOW_MULT
	if clamped_balance < 0.45:
		timing_scale *= lerpf(0.65, 1.0, clamped_balance / 0.45)
	return Vector2(BASE_CLEAN_TIMING_WINDOW * timing_scale, BASE_SWEET_TIMING_WINDOW * timing_scale)


func compute_timing_face_error_deg(timing_error: float, clean_window: float) -> Vector2:
	var abs_t: float = absf(timing_error)
	if abs_t <= clean_window:
		return Vector2.ZERO
	var excess: float = abs_t - clean_window
	var sign_t: float = signf(timing_error)
	return Vector2(sign_t * excess * timing_yaw_gain_deg, sign_t * excess * timing_pitch_gain_deg)


static func compute_balance_face_noise_deg(req: ShotRequest) -> Vector2:
	var clamped_balance: float = clampf(req.balance, 0.0, 1.0)
	var deficit: float = maxf(0.0, 0.70 - clamped_balance) / 0.70
	if deficit <= 0.0:
		return Vector2.ZERO
	var phase_seed: float = (
		req.contact_position.x * 13.7
		+ req.contact_position.y * 9.3
		+ req.contact_position.z * 7.1
		+ req.target_xz.x * 5.3
		+ req.stroke_speed * 3.7
	)
	var yaw_wave: float = sin(phase_seed)
	var yaw_sign: float = -1.0 if yaw_wave < 0.0 else 1.0
	if absf(req.timing_error) > 0.01:
		yaw_sign = signf(req.timing_error)
	var yaw_mag: float = deficit * (10.0 + 5.0 * absf(yaw_wave))
	var pitch_mag: float = deficit * (12.0 + 5.0 * absf(cos(phase_seed * 1.3)))
	return Vector2(yaw_sign * yaw_mag, pitch_mag)


func build_strike(
	req: ShotRequest,
	pitch_deg: float,
	extra_yaw_deg: float = 0.0,
	extra_pitch_deg: float = 0.0
) -> RacketStrike:
	var dir_z: float = -1.0 if req.striker == TableSpec.CourtSide.PLAYER else 1.0
	var target_xz: Vector2 = resolve_target_xz(req)
	var delta_xz: Vector2 = target_xz - Vector2(req.contact_position.x, req.contact_position.z)
	if delta_xz.y * dir_z <= 0.10:
		delta_xz = Vector2(0.0, dir_z)
	var aim_fwd: Vector3 = Vector3(delta_xz.x, 0.0, delta_xz.y).normalized()
	var aim_right: Vector3 = aim_fwd.cross(Vector3.UP).normalized()

	var swing_speed: float = compute_swing_speed(req)
	var sidespin_in: float = clampf(req.sidespin_input, -1.0, 1.0)
	var rub: RubberProfile = req.rubber if req.rubber != null else RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)

	var swing_vec_dir: Vector3 = (
		aim_fwd * swing_forward
		+ Vector3.UP * swing_up
		+ aim_right * (-sidespin_in * sidespin_brush_ratio)
	).normalized()
	var racket_vel: Vector3 = swing_vec_dir * swing_speed

	var in_lat: float = req.incoming_velocity.dot(aim_right)
	var closing_est: float = maxf(swing_speed * swing_forward + absf(req.incoming_velocity.dot(aim_fwd)), 5.0)
	var redirect_yaw_deg: float = rad_to_deg(atan2(-in_lat * 0.42, closing_est))
	var side_comp_scale: float = clampf(rub.friction, 0.0, 1.15)
	var side_comp_yaw_deg: float = sidespin_in * sidespin_yaw_comp_deg * side_comp_scale
	var total_yaw_rad: float = deg_to_rad(redirect_yaw_deg + side_comp_yaw_deg + extra_yaw_deg)

	var horiz_normal: Vector3 = (aim_fwd * cos(total_yaw_rad) + aim_right * sin(total_yaw_rad)).normalized()
	var total_pitch_rad: float = deg_to_rad(clampf(pitch_deg + extra_pitch_deg, -65.0, 72.0))
	var face_normal: Vector3 = (horiz_normal * cos(total_pitch_rad) + Vector3.UP * sin(total_pitch_rad)).normalized()

	var e_bonus: float = SWEET_SPOT_RESTITUTION_BONUS if req.in_sweet_spot else 0.0
	var et_bonus: float = SWEET_SPOT_TANGENTIAL_BONUS if req.in_sweet_spot else 0.0
	return RacketStrike.from_rubber(face_normal, racket_vel, req.contact_position, rub, e_bonus, et_bonus)
