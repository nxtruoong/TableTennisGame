class_name ShotSolver
extends RefCounted

const _SMASH_HEIGHT_THRESHOLD: float = TableSpec.TABLE_HEIGHT + 0.35
const _BASE_CLEAN_TIMING_WINDOW: float = 0.14
const _BASE_SWEET_TIMING_WINDOW: float = 0.08
const _SWEET_SPOT_WINDOW_MULT: float = 1.45
const _SOLVER_MAX_ITERS: int = 16
const _SOLVER_CONVERGENCE_M: float = 0.012


static func solve(request: ShotRequest) -> ShotResult:
	var result: ShotResult = ShotResult.new()
	var dir_z: float = -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var clamped_speed: float = clampf(request.stroke_speed, 0.1, 1.5)
	var nominal_speed: float = clampf(request.stroke_speed, 0.1, 1.0)
	var clamped_dist: float = clampf(request.stroke_distance, 0.0, 1.0)
	var clamped_balance: float = clampf(request.balance, 0.0, 1.0)
	var sidespin_in: float = clampf(request.sidespin_input, -1.0, 1.0)
	var topspin_in: float = clampf(request.topspin_input, -1.0, 1.0)

	var is_smash: bool = (
		request.mode == TableSpec.ShotMode.FLAT_HIT
		and request.contact_position.y >= _SMASH_HEIGHT_THRESHOLD
	)
	result.is_smash = is_smash

	var in_dir_z: float = (
		signf(request.incoming_velocity.z)
		if absf(request.incoming_velocity.z) > 0.1
		else -dir_z
	)
	var incoming_topspin: float = TableSpec.topspin_along_travel(request.incoming_spin, in_dir_z)
	var incoming_sidespin_right: float = TableSpec.sidespin_right_rate(request.incoming_spin)
	var incoming_speed: float = request.incoming_velocity.length()

	var profile: Dictionary = _mode_profile(
		request.mode,
		nominal_speed,
		clamped_dist,
		sidespin_in,
		topspin_in,
		request.in_sweet_spot,
		is_smash,
		incoming_speed,
		incoming_topspin,
		dir_z
	)

	var aim_target_xz: Vector2 = _resolve_target_xz(request.target_xz, request.mode, clamped_dist, dir_z)
	var rub: RubberProfile = request.rubber if request.rubber != null else RubberProfile.new()
	var launch_spin: Vector3 = (profile["spin"] as Vector3) * rub.spin_mult
	var desired_speed: float = float(profile["speed"]) * rub.speed_mult * clampf(request.ball_speed_mult, 0.40, 1.60)
	var min_clearance: float = maxf(0.025, float(profile["min_clearance"]) + rub.net_clearance_bias)
	result.spin_transfer_bonus = profile["spin_transfer_bonus"]

	var phase: ShotResult.ContactPhase = _classify_contact_phase(request.contact_position.y, request.incoming_velocity)
	result.contact_phase = phase
	var phase_timing_mult: float = 1.0
	if phase == ShotResult.ContactPhase.BELOW_TABLE:
		min_clearance += 0.075
		desired_speed *= 0.90
		if request.mode == TableSpec.ShotMode.DRIVE:
			launch_spin *= 1.12
		phase_timing_mult = 0.92
	elif incoming_speed > 0.1:
		if phase == ShotResult.ContactPhase.ON_THE_RISE:
			desired_speed *= 1.08
			min_clearance = maxf(0.028, min_clearance - 0.012)
			phase_timing_mult = clampf(request.early_rise_timing_mult, 0.25, 0.90)
		elif phase == ShotResult.ContactPhase.AT_APEX:
			phase_timing_mult = 1.12

	if (
		rub.spin_reversal > 0.0
		and (request.mode == TableSpec.ShotMode.CHOP or request.mode == TableSpec.ShotMode.PUSH)
		and incoming_topspin > 60.0
	):
		var rev_backspin: float = -incoming_topspin * rub.spin_reversal
		launch_spin += TableSpec.spin_for_travel_direction(rev_backspin, 0.0, dir_z)
		result.spin_transfer_bonus += rub.spin_reversal * clampf(incoming_topspin / 360.0, 0.0, 0.45)

	var clean_vel: Vector3 = _solve_clean_ballistic(
		request.contact_position,
		aim_target_xz,
		launch_spin,
		desired_speed,
		min_clearance,
		dir_z
	)

	var timing_scale: float = rub.timing_window_mult * phase_timing_mult * clampf(request.timing_window_scale, 0.40, 1.60)
	if request.in_sweet_spot:
		timing_scale *= _SWEET_SPOT_WINDOW_MULT
	if clamped_balance < 0.45:
		timing_scale *= lerpf(0.65, 1.0, clamped_balance / 0.45)

	var clean_window: float = _BASE_CLEAN_TIMING_WINDOW * timing_scale
	var sweet_window: float = _BASE_SWEET_TIMING_WINDOW * timing_scale

	var mismatch: Dictionary = _evaluate_spin_mismatch(
		incoming_topspin,
		incoming_sidespin_right,
		request.mode,
		topspin_in,
		sidespin_in,
		nominal_speed,
		is_smash,
		request.in_sweet_spot,
		absf(request.timing_error) <= clean_window
	)
	var backspin_mismatch: float = float(mismatch["backspin_mismatch"]) * rub.incoming_spin_sensitivity
	var topspin_mismatch: float = float(mismatch["topspin_mismatch"]) * rub.incoming_spin_sensitivity
	var sidespin_kick_x: float = float(mismatch["sidespin_kick_x"]) * rub.incoming_spin_sensitivity

	var final_vel: Vector3 = clean_vel
	var final_spin: Vector3 = launch_spin
	var deflection: Vector3 = Vector3.ZERO

	if backspin_mismatch > 0.0:
		deflection.y -= backspin_mismatch * 2.55
		deflection.z += final_vel.z * (lerpf(1.0, 0.86, clampf(backspin_mismatch, 0.0, 1.0)) - 1.0)
	if topspin_mismatch > 0.0:
		deflection.y += topspin_mismatch * 2.35
		deflection.z += dir_z * topspin_mismatch * 1.45
	if absf(sidespin_kick_x) > 0.001:
		deflection.x += sidespin_kick_x

	final_vel += deflection
	result.incoming_spin_deflection = deflection

	var balance_deficit: float = maxf(0.0, 0.85 - clamped_balance) / 0.85
	if balance_deficit > 0.0:
		final_vel.y += balance_deficit * 2.6
		final_vel.z *= lerpf(1.0, 0.78, balance_deficit)
		var scatter_sign: float = -1.0 if request.contact_position.x < 0.0 else 1.0
		if absf(request.timing_error) > 0.01:
			scatter_sign = signf(request.timing_error)
		final_vel.x += scatter_sign * balance_deficit * 1.35
		final_spin *= lerpf(1.0, 0.68, balance_deficit)

	var abs_timing: float = absf(request.timing_error)
	if abs_timing > clean_window:
		var excess: float = abs_timing - clean_window
		var timing_dir: float = signf(request.timing_error)
		final_vel.x += timing_dir * dir_z * (-excess * 3.2)
		final_vel.y += (0.9 * excess if timing_dir > 0.0 else -0.55 * excess)
		final_vel.z += dir_z * (excess * 1.8)

	if clamped_speed > 1.0:
		var overswing: float = clamped_speed - 1.0
		final_vel.x *= 1.0 + overswing * 0.25
		final_vel.z *= 1.0 + overswing * 0.35
		final_vel.y += overswing * 0.55

	result.quality = _classify_quality(
		clamped_balance,
		backspin_mismatch,
		topspin_mismatch,
		absf(sidespin_kick_x),
		request.timing_error,
		clean_window,
		sweet_window,
		request.in_sweet_spot
	)
	result.launch_velocity = final_vel
	result.launch_spin = final_spin

	var verify_state: BallState = BallState.new()
	verify_state.position = request.contact_position
	verify_state.velocity = final_vel
	verify_state.spin = final_spin
	verify_state.last_hit_by = request.striker
	var sample: Dictionary = BallPhysics.simulate_until_first_bounce(verify_state, 2.5, TableSpec.FIXED_DT)
	result.expected_landing_xz = sample["landing_xz"]
	result.net_clearance = sample["net_clearance"]

	var post_state: BallState = sample["final_state"] as BallState
	result.post_bounce_velocity = post_state.velocity
	if sample["bounced_on_table"]:
		var pre_v: Vector3 = sample["pre_bounce_velocity"]
		var flat_ref_state: BallState = BallState.new()
		flat_ref_state.position = Vector3(post_state.position.x, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.010, post_state.position.z)
		flat_ref_state.velocity = Vector3(pre_v.x, minf(pre_v.y, -0.5), pre_v.z)
		flat_ref_state.spin = Vector3.ZERO
		var flat_bounce: Dictionary = BallPhysics.simulate_until_first_bounce(flat_ref_state, 0.2, TableSpec.FIXED_DT)
		var flat_post: Vector3 = (flat_bounce["final_state"] as BallState).velocity
		result.post_bounce_lateral_kick = post_state.velocity.x - flat_post.x
		result.post_bounce_forward_kick = (post_state.velocity.z - flat_post.z) * dir_z

	return result


static func solve_serve(request: ShotRequest) -> ShotResult:
	var result: ShotResult = ShotResult.new()
	var dir_z: float = -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var nominal_speed: float = clampf(request.stroke_speed, 0.15, 1.0)
	var clamped_dist: float = clampf(request.stroke_distance, 0.0, 1.0)
	var topspin_in: float = clampf(request.topspin_input, -1.0, 1.0)
	var sidespin_in: float = clampf(request.sidespin_input, -1.0, 1.0)

	var target_x: float = clampf(request.target_xz.x, -TableSpec.HALF_WIDTH + 0.08, TableSpec.HALF_WIDTH - 0.08)
	var target_depth: float = clampf(absf(request.target_xz.y), 0.34, TableSpec.HALF_LENGTH - 0.10)
	if signf(request.target_xz.y) != dir_z or absf(request.target_xz.y) < 0.20:
		target_depth = lerpf(0.42, 1.18, clamped_dist)
	var target_xz: Vector2 = Vector2(target_x, dir_z * target_depth)

	var topspin_rate: float = topspin_in * lerpf(150.0, 340.0, nominal_speed)
	var sidespin_rate: float = sidespin_in * lerpf(170.0, 370.0, nominal_speed)
	var corkscrew_rate: float = sidespin_rate * 0.52
	var launch_spin: Vector3 = TableSpec.spin_for_travel_direction(topspin_rate, sidespin_rate, dir_z, corkscrew_rate)
	var speed_mult: float = clampf(request.ball_speed_mult, 0.45, 1.55)
	var min_clearance: float = lerpf(0.055, 0.040, clamped_dist)

	var start_pos: Vector3 = request.contact_position
	var table_y: float = TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS
	var dy: float = maxf(start_pos.y - table_y, 0.06)
	var total_dz: float = maxf((target_xz.y - start_pos.z) * dir_z, 1.20)
	var base_vz: float = lerpf(4.2, 7.6, clamped_dist)
	var target_vz_mag: float = clampf(base_vz * speed_mult, maxf(2.9, total_dz * 1.55), 10.2)
	var own_bounce_z: float = -dir_z * clampf(lerpf(0.75, 1.12, clamped_dist), 0.55, 1.18)
	var dz1: float = maxf((own_bounce_z - start_pos.z) * dir_z, 0.25)
	var t1: float = clampf(dz1 / target_vz_mag, 0.06, 0.32)
	var v_y0: float = (-dy + 0.5 * TableSpec.GRAVITY * t1 * t1) / t1
	var v_y_imp: float = v_y0 - TableSpec.GRAVITY * t1
	var min_imp: float = 2.35 + maxf(0.0, 1.0 - speed_mult) * 1.65
	if absf(v_y_imp) < min_imp:
		v_y0 = -sqrt(maxf(min_imp * min_imp - 2.0 * TableSpec.GRAVITY * dy, 0.25))
		v_y_imp = -sqrt(v_y0 * v_y0 + 2.0 * TableSpec.GRAVITY * dy)
		t1 = (v_y0 - v_y_imp) / TableSpec.GRAVITY
	var t2: float = maxf((2.0 * absf(v_y_imp) * TableSpec.TABLE_RESTITUTION) / TableSpec.GRAVITY, 0.30)
	var total_t: float = t1 + t2
	var vel: Vector3 = Vector3(
		(target_xz.x - start_pos.x) / total_t,
		v_y0,
		dir_z * target_vz_mag
	)

	var test_state: BallState = BallState.new()
	test_state.position = start_pos
	test_state.spin = launch_spin
	test_state.last_hit_by = request.striker
	test_state.is_serve = true

	for iter: int in range(38):
		test_state.velocity = vel
		var step_dt: float = TableSpec.FIXED_DT * 2.0 if iter < 6 else TableSpec.FIXED_DT
		var sample: Dictionary = BallPhysics.simulate_serve_trajectory(test_state, 2.6, step_dt)
		var own_bounces: int = sample["own_bounces"]
		var hit_net: bool = sample["hit_net"]
		var clearance: float = sample["net_clearance"]
		var receiver_bounced: bool = sample["receiver_bounced"]

		if own_bounces == 0:
			var miss_xz: Vector2 = sample["receiver_landing_xz"] as Vector2
			var miss_z: float = miss_xz.y
			if absf(miss_xz.x) > TableSpec.HALF_WIDTH - 0.06:
				vel.x += ((target_xz.x - miss_xz.x) / maxf(float(sample["flight_time"]), 0.28)) * 0.65
			if miss_z * (-dir_z) > TableSpec.HALF_LENGTH - 0.04:
				vel.y += 0.45
				vel.z += dir_z * 0.45
			else:
				vel.y -= 0.55
				vel.z *= 0.92
			continue

		if own_bounces >= 2:
			vel.y -= 0.40
			vel.z += dir_z * 0.32
			continue

		if hit_net or clearance < min_clearance:
			var deficit: float = (min_clearance - clearance) if clearance > -100.0 else 0.14
			var own_z_abs: float = absf((sample["own_bounce_xz"] as Vector2).y)
			if vel.y >= 0.0:
				vel.y += clampf(deficit * 3.5 + 0.12, 0.12, 0.75)
			else:
				vel.y -= clampf(deficit * 4.2 + 0.14, 0.14, 0.90)
				if own_z_abs > TableSpec.HALF_LENGTH - 0.22:
					vel.z += dir_z * 0.45
			if hit_net and sample["net_contact_type"] == TableSpec.ContactType.NET_MESH:
				vel.z += dir_z * 0.25
			continue

		if not sample["crossed_receiver_plane"]:
			vel.z += dir_z * 0.45
			continue

		var land_xz: Vector2 = sample["receiver_landing_xz"] if receiver_bounced else sample["receiver_plane_xz"]
		var err_xz: Vector2 = target_xz - land_xz
		if receiver_bounced and err_xz.length() <= 0.025 and iter >= 6:
			break

		var t_flight: float = maxf(sample["flight_time"], 0.26)
		var gain: float = 0.82 if iter < 18 else 0.65
		vel.x += (err_xz.x / t_flight) * gain
		var depth_err: float = err_xz.y * dir_z
		var own_z_ok: bool = absf((sample["own_bounce_xz"] as Vector2).y) < TableSpec.HALF_LENGTH - 0.14
		if depth_err < -0.03:
			if clearance > min_clearance + 0.030 and vel.y < -0.5:
				vel.y += clampf(-depth_err * 1.45, 0.04, 0.48)
				vel.z += dir_z * clampf((depth_err / t_flight) * 0.20, -0.40, 0.40)
			else:
				vel.z += dir_z * clampf((depth_err / t_flight) * gain, -1.10, 1.10)
		elif depth_err > 0.03:
			if own_z_ok and vel.y < -0.3 and speed_mult < 0.96:
				vel.y -= clampf(depth_err * 1.45, 0.04, 0.48)
				vel.z += dir_z * clampf((depth_err / t_flight) * 0.25, -0.45, 0.45)
			else:
				vel.z += dir_z * clampf((depth_err / t_flight) * gain, -1.20, 1.20)
				if own_z_ok and vel.y < -0.5:
					vel.y -= clampf(depth_err * 0.55, 0.03, 0.25)
		if vel.z * dir_z < 1.35:
			vel.z = dir_z * 1.35

	result.launch_velocity = vel
	result.launch_spin = launch_spin
	result.quality = TableSpec.ShotQuality.SWEET_SPOT if request.in_sweet_spot else TableSpec.ShotQuality.CLEAN

	var verify_state: BallState = BallState.new()
	verify_state.position = start_pos
	verify_state.velocity = vel
	verify_state.spin = launch_spin
	verify_state.last_hit_by = request.striker
	verify_state.is_serve = true
	var final_sample: Dictionary = BallPhysics.simulate_serve_trajectory(verify_state, 2.6, TableSpec.FIXED_DT)
	result.expected_landing_xz = final_sample["receiver_landing_xz"]
	result.net_clearance = final_sample["net_clearance"]
	result.post_bounce_velocity = (final_sample["final_state"] as BallState).velocity
	return result


static func _mode_profile(
	mode: TableSpec.ShotMode,
	nominal_speed: float,
	stroke_distance: float,
	sidespin_in: float,
	topspin_in: float,
	in_sweet_spot: bool,
	is_smash: bool,
	incoming_speed: float,
	incoming_topspin: float,
	dir_z: float
) -> Dictionary:
	var speed: float = 9.0
	var topspin_rate: float = 0.0
	var sidespin_rate: float = 0.0
	var corkscrew_rate: float = 0.0
	var min_clearance: float = 0.07
	var spin_transfer_bonus: float = 0.0

	var sweet_attack_mult: float = 1.0
	var sweet_spin_mult: float = 1.0
	if in_sweet_spot:
		sweet_attack_mult = 1.14
		sweet_spin_mult = 1.20

	var pace_borrow: float = clampf((incoming_speed - 6.5) / 10.0, 0.0, 1.0)

	match mode:
		TableSpec.ShotMode.DRIVE:
			var is_slow_spinny_loop: bool = nominal_speed < 0.50 and topspin_in >= 0.55
			speed = lerpf(6.6, 15.2, nominal_speed) * lerpf(0.90, 1.08, stroke_distance) * sweet_attack_mult
			speed += pace_borrow * lerpf(0.6, 1.8, nominal_speed)
			var base_top: float = lerpf(90.0, 390.0, clampf(0.20 + 0.80 * maxf(topspin_in, 0.0), 0.0, 1.0))
			if topspin_in < 0.0:
				base_top = lerpf(70.0, -90.0, -topspin_in)
			if is_slow_spinny_loop:
				base_top *= 1.18
			if incoming_topspin < -80.0 and topspin_in >= 0.45:
				spin_transfer_bonus = clampf((-incoming_topspin - 80.0) / 360.0, 0.0, 0.25)
			var drive_spin_mult: float = (
				(1.0 + spin_transfer_bonus + pace_borrow * 0.14)
				* (1.20 if in_sweet_spot else 1.0)
			)
			topspin_rate = base_top * lerpf(0.80, 1.15, nominal_speed) * drive_spin_mult
			sidespin_rate = sidespin_in * lerpf(110.0, 270.0, nominal_speed) * drive_spin_mult
			corkscrew_rate = sidespin_rate * 0.46
			if is_slow_spinny_loop:
				min_clearance = 0.11
			else:
				min_clearance = lerpf(0.045, 0.030, pace_borrow) if in_sweet_spot else 0.080

		TableSpec.ShotMode.CHOP:
			speed = lerpf(4.9, 8.6, nominal_speed) * lerpf(0.90, 1.08, stroke_distance)
			var back_intensity: float = clampf(0.55 + 0.45 * maxf(-topspin_in, 0.0), 0.0, 1.0)
			if incoming_topspin > 80.0:
				spin_transfer_bonus = clampf((incoming_topspin - 80.0) / 340.0, 0.0, 0.32)
			topspin_rate = -lerpf(170.0, 420.0, back_intensity * lerpf(0.65, 1.0, nominal_speed)) * sweet_spin_mult * (1.0 + spin_transfer_bonus)
			sidespin_rate = sidespin_in * lerpf(90.0, 230.0, nominal_speed) * sweet_spin_mult
			corkscrew_rate = sidespin_rate * 0.42
			min_clearance = 0.135

		TableSpec.ShotMode.PUSH:
			speed = lerpf(3.4, 7.2, stroke_distance)
			var spin_effort: float = clampf(nominal_speed, 0.1, 1.0)
			var push_back_bias: float = clampf(0.58 + 0.42 * maxf(-topspin_in, 0.0), 0.0, 1.0)
			if incoming_topspin < -70.0:
				spin_transfer_bonus = clampf((-incoming_topspin - 70.0) / 420.0, 0.0, 0.18)
			topspin_rate = -lerpf(45.0, 320.0, spin_effort) * push_back_bias * (1.12 if in_sweet_spot else 1.0) * (1.0 + spin_transfer_bonus)
			sidespin_rate = sidespin_in * lerpf(40.0, 180.0, spin_effort)
			corkscrew_rate = sidespin_rate * 0.36
			min_clearance = 0.075

		TableSpec.ShotMode.FLAT_HIT:
			var base_flat: float = lerpf(16.2, 22.0, nominal_speed) if is_smash else lerpf(10.8, 16.0, nominal_speed)
			speed = base_flat * sweet_attack_mult + pace_borrow * (2.2 if is_smash else 1.4)
			topspin_rate = topspin_in * 18.0
			sidespin_rate = sidespin_in * 16.0
			corkscrew_rate = 0.0
			min_clearance = 0.038 if is_smash else 0.062

	var spin_vec: Vector3 = TableSpec.spin_for_travel_direction(topspin_rate, sidespin_rate, dir_z, corkscrew_rate)
	return {
		"speed": speed,
		"spin": spin_vec,
		"min_clearance": min_clearance,
		"spin_transfer_bonus": spin_transfer_bonus,
	}


static func _resolve_target_xz(
	target_xz: Vector2,
	mode: TableSpec.ShotMode,
	stroke_distance: float,
	dir_z: float
) -> Vector2:
	var resolved_x: float = clampf(target_xz.x, -TableSpec.HALF_WIDTH + 0.05, TableSpec.HALF_WIDTH - 0.05)
	if mode == TableSpec.ShotMode.PUSH:
		var push_depth: float = lerpf(0.32, 1.20, stroke_distance)
		return Vector2(resolved_x, dir_z * push_depth)
	var depth: float = absf(target_xz.y)
	if signf(target_xz.y) != dir_z or depth < 0.2:
		depth = clampf(depth, 0.25, TableSpec.HALF_LENGTH - 0.06)
	return Vector2(resolved_x, dir_z * depth)


static func _solve_clean_ballistic(
	start_pos: Vector3,
	target_xz: Vector2,
	launch_spin: Vector3,
	desired_speed: float,
	min_clearance: float,
	dir_z: float
) -> Vector3:
	var delta_xz: Vector2 = target_xz - Vector2(start_pos.x, start_pos.z)
	var dist_xz: float = maxf(delta_xz.length(), 0.1)
	var flight_t: float = clampf(dist_xz / maxf(desired_speed * 0.80, 1.4), 0.09, 1.25)
	var table_y: float = TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS

	var v_horiz_raw: Vector3 = Vector3(delta_xz.x / flight_t, 0.0, delta_xz.y / flight_t)
	var aero_raw: Vector3 = BallPhysics.aerodynamic_acceleration(v_horiz_raw, launch_spin)
	var drag_along: float = absf(Vector2(aero_raw.x, aero_raw.z).dot(delta_xz / dist_xz))
	var drag_boost: float = 1.0 + 0.5 * (drag_along * flight_t) / maxf(v_horiz_raw.length(), 1.0)
	var v_horiz_est: Vector3 = v_horiz_raw * drag_boost
	var magnus_y: float = BallPhysics.aerodynamic_acceleration(v_horiz_est, launch_spin).y
	var g_eff: float = maxf(1.5, TableSpec.GRAVITY - magnus_y)

	var vel: Vector3 = Vector3(
		v_horiz_est.x,
		((table_y - start_pos.y) + 0.5 * g_eff * flight_t * flight_t) / flight_t,
		v_horiz_est.z
	)

	var total_z_span: float = maxf(absf(target_xz.y - start_pos.z), 0.1)
	var net_frac: float = clampf(absf(start_pos.z) / total_z_span, 0.05, 0.95)
	var t_net_est: float = flight_t * net_frac
	var req_net_y: float = TableSpec.NET_TOP_Y + TableSpec.BALL_RADIUS + min_clearance
	var y_net_est: float = start_pos.y + vel.y * t_net_est - 0.5 * g_eff * t_net_est * t_net_est
	if y_net_est < req_net_y:
		vel.y += (req_net_y - y_net_est) / maxf(t_net_est, 0.06)

	var test_state: BallState = BallState.new()
	test_state.position = start_pos
	test_state.spin = launch_spin

	for iter: int in range(_SOLVER_MAX_ITERS):
		test_state.velocity = vel
		var step_dt: float = TableSpec.FIXED_DT * 2.0 if iter < 4 else TableSpec.FIXED_DT
		var sample: Dictionary = BallPhysics.simulate_until_first_bounce(test_state, 2.5, step_dt)
		var hit_net: bool = sample["hit_net"]
		var clearance: float = sample["net_clearance"]

		if hit_net or clearance < min_clearance:
			var t_net_actual: float = maxf(absf(start_pos.z) / maxf(absf(vel.z), 1.5), 0.06)
			var deficit: float = (
				(min_clearance - clearance)
				if clearance > -100.0
				else 0.14
			)
			vel.y += clampf((deficit + 0.010) / t_net_actual, 0.12, 2.4)
			if hit_net and sample["net_contact_type"] == TableSpec.ContactType.NET_MESH:
				vel.z = dir_z * maxf(absf(vel.z) * 0.95, 2.5)
			continue

		if not sample["crossed_table_plane"]:
			vel.y -= 0.4
			continue

		var land_xz: Vector2 = sample["table_plane_xz"]
		var err_xz: Vector2 = target_xz - land_xz
		if err_xz.length() <= _SOLVER_CONVERGENCE_M and iter >= 4:
			break

		var t_plane: float = maxf(sample["table_plane_time"], 0.10)
		var gain: float = 0.85 if iter < 8 else 0.70
		vel.x += (err_xz.x / t_plane) * gain
		var long_overshoot: float = -err_xz.y * dir_z
		if long_overshoot > 0.03 and clearance > min_clearance + 0.025 and vel.length() < desired_speed:
			vel.y -= clampf(long_overshoot * 1.6, 0.05, 0.65)
		else:
			vel.z += (err_xz.y / t_plane) * gain
		if vel.z * dir_z < 1.15:
			vel.z = dir_z * 1.15

	return vel


static func _evaluate_spin_mismatch(
	incoming_topspin: float,
	incoming_sidespin_right: float,
	mode: TableSpec.ShotMode,
	topspin_in: float,
	sidespin_in: float,
	nominal_speed: float,
	is_smash: bool,
	in_sweet_spot: bool,
	within_clean_timing: bool
) -> Dictionary:
	var backspin_mismatch: float = 0.0
	var topspin_mismatch: float = 0.0
	var sidespin_kick_x: float = 0.0

	if incoming_topspin < -70.0:
		var severity: float = clampf((-incoming_topspin - 70.0) / 180.0, 0.0, 1.5)
		var counter: float = 0.0
		match mode:
			TableSpec.ShotMode.CHOP, TableSpec.ShotMode.PUSH:
				counter = 1.0 if within_clean_timing else 0.5
			TableSpec.ShotMode.DRIVE:
				counter = clampf((topspin_in - 0.15) / 0.55, 0.0, 1.0)
			TableSpec.ShotMode.FLAT_HIT:
				counter = 0.35 if is_smash else 0.0
		backspin_mismatch = severity * (1.0 - counter)

	elif incoming_topspin > 70.0:
		var severity: float = clampf((incoming_topspin - 70.0) / 180.0, 0.0, 1.5)
		var counter: float = 0.0
		match mode:
			TableSpec.ShotMode.DRIVE:
				counter = 1.0 if within_clean_timing else 0.35
			TableSpec.ShotMode.CHOP:
				counter = 0.85 if (topspin_in <= -0.3 and within_clean_timing) else 0.25
			TableSpec.ShotMode.PUSH:
				counter = 0.15
			TableSpec.ShotMode.FLAT_HIT:
				counter = 0.50 if is_smash else 0.15
		topspin_mismatch = severity * (1.0 - counter)

	var abs_in_side: float = absf(incoming_sidespin_right)
	if abs_in_side > 55.0:
		var side_severity: float = clampf((abs_in_side - 55.0) / 190.0, 0.0, 1.4)
		var side_sign: float = signf(incoming_sidespin_right)
		var counter_side: float = clampf((-sidespin_in * side_sign) * 0.95, 0.0, 1.0)
		var brush_override: float = (
			clampf((nominal_speed - 0.55) / 0.45, 0.0, 0.55) + (0.25 if in_sweet_spot else 0.0)
			if mode == TableSpec.ShotMode.DRIVE and within_clean_timing
			else 0.0
		)
		var residual: float = maxf(0.0, 1.0 - maxf(counter_side, brush_override))
		sidespin_kick_x = side_sign * side_severity * residual * 2.1

	return {
		"backspin_mismatch": backspin_mismatch,
		"topspin_mismatch": topspin_mismatch,
		"sidespin_kick_x": sidespin_kick_x,
	}


static func _classify_quality(
	balance: float,
	backspin_mismatch: float,
	topspin_mismatch: float,
	abs_sidespin_kick: float,
	timing_error: float,
	clean_window: float,
	sweet_window: float,
	in_sweet_spot: bool
) -> TableSpec.ShotQuality:
	if balance < 0.40:
		return TableSpec.ShotQuality.OFF_BALANCE_POPUP
	if backspin_mismatch >= 0.35 or topspin_mismatch >= 0.35 or abs_sidespin_kick >= 0.95:
		return TableSpec.ShotQuality.SPIN_MISMATCH
	if timing_error < -clean_window:
		return TableSpec.ShotQuality.EARLY
	if timing_error > clean_window:
		return TableSpec.ShotQuality.LATE
	if in_sweet_spot and absf(timing_error) <= sweet_window:
		return TableSpec.ShotQuality.SWEET_SPOT
	return TableSpec.ShotQuality.CLEAN


static func _classify_contact_phase(contact_y: float, incoming_vel: Vector3) -> ShotResult.ContactPhase:
	if contact_y < TableSpec.TABLE_HEIGHT:
		return ShotResult.ContactPhase.BELOW_TABLE
	if incoming_vel.y > 0.40:
		return ShotResult.ContactPhase.ON_THE_RISE
	if incoming_vel.y < -0.45:
		return ShotResult.ContactPhase.FALLING
	return ShotResult.ContactPhase.AT_APEX
