class_name ShotSolver
extends RefCounted

const _SMASH_HEIGHT_THRESHOLD: float = TableSpec.TABLE_HEIGHT + 0.35
const _BASE_CLEAN_TIMING_WINDOW: float = 0.14
const _BASE_SWEET_TIMING_WINDOW: float = 0.08
const _SWEET_SPOT_WINDOW_MULT: float = 1.45
const _SIDESTEP_WINDOW_MULT: float = 1.30
const _SOLVER_MAX_ITERS: int = 14
const _SOLVER_CONVERGENCE_M: float = 0.012
const _MAGNUS_FACTOR: float = TableSpec.MAGNUS_COEFF / TableSpec.BALL_MASS
const _DRAG_FACTOR: float = (
	0.5 * TableSpec.AIR_DENSITY * TableSpec.DRAG_COEFF * PI * TableSpec.BALL_RADIUS * TableSpec.BALL_RADIUS
) / TableSpec.BALL_MASS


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

	var profile: Dictionary = _mode_profile(
		request.mode,
		nominal_speed,
		clamped_dist,
		sidespin_in,
		topspin_in,
		request.in_sweet_spot,
		request.sidestep_tilted,
		is_smash,
		dir_z
	)

	var aim_target_xz: Vector2 = _resolve_target_xz(request.target_xz, request.mode, clamped_dist, dir_z)
	var launch_spin: Vector3 = profile["spin"]
	var desired_speed: float = profile["speed"]
	var min_clearance: float = profile["min_clearance"]

	var clean_vel: Vector3 = _solve_clean_ballistic(
		request.contact_position,
		aim_target_xz,
		launch_spin,
		desired_speed,
		min_clearance,
		dir_z
	)

	var timing_scale: float = 1.0
	if request.in_sweet_spot:
		timing_scale *= _SWEET_SPOT_WINDOW_MULT
	if request.sidestep_tilted:
		timing_scale *= _SIDESTEP_WINDOW_MULT
	if clamped_balance < 0.45:
		timing_scale *= lerpf(0.65, 1.0, clamped_balance / 0.45)

	var clean_window: float = _BASE_CLEAN_TIMING_WINDOW * timing_scale
	var sweet_window: float = _BASE_SWEET_TIMING_WINDOW * timing_scale

	var in_dir_z: float = (
		signf(request.incoming_velocity.z)
		if absf(request.incoming_velocity.z) > 0.1
		else -dir_z
	)
	var incoming_topspin: float = TableSpec.topspin_along_travel(request.incoming_spin, in_dir_z)
	var mismatch: Dictionary = _evaluate_spin_mismatch(
		incoming_topspin,
		request.mode,
		topspin_in,
		is_smash,
		absf(request.timing_error) <= clean_window
	)
	var backspin_mismatch: float = mismatch["backspin_mismatch"]
	var topspin_mismatch: float = mismatch["topspin_mismatch"]

	var final_vel: Vector3 = clean_vel
	var final_spin: Vector3 = launch_spin

	if backspin_mismatch > 0.0:
		final_vel.y -= backspin_mismatch * 2.4
		final_vel.z *= lerpf(1.0, 0.88, clampf(backspin_mismatch, 0.0, 1.0))
	if topspin_mismatch > 0.0:
		final_vel.y += topspin_mismatch * 2.2
		final_vel.z += dir_z * topspin_mismatch * 1.4

	var balance_deficit: float = maxf(0.0, 0.85 - clamped_balance) / 0.85
	if balance_deficit > 0.0:
		final_vel.y += balance_deficit * 2.6
		final_vel.z *= lerpf(1.0, 0.78, balance_deficit)
		var scatter_sign: float = -1.0 if request.contact_position.x < 0.0 else 1.0
		if absf(request.timing_error) > 0.01:
			scatter_sign = signf(request.timing_error)
		final_vel.x += scatter_sign * balance_deficit * 1.35
		final_spin *= lerpf(1.0, 0.70, balance_deficit)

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
	var sample: Dictionary = BallPhysics.simulate_until_first_bounce(verify_state, 2.2, TableSpec.FIXED_DT)
	result.expected_landing_xz = sample["landing_xz"]
	result.net_clearance = sample["net_clearance"]
	return result


static func _mode_profile(
	mode: TableSpec.ShotMode,
	nominal_speed: float,
	stroke_distance: float,
	sidespin_in: float,
	topspin_in: float,
	in_sweet_spot: bool,
	sidestep_tilted: bool,
	is_smash: bool,
	dir_z: float
) -> Dictionary:
	var speed: float = 9.0
	var topspin_rate: float = 0.0
	var sidespin_rate: float = 0.0
	var min_clearance: float = 0.07

	var sweet_attack_mult: float = 1.0
	var sweet_spin_mult: float = 1.0
	if in_sweet_spot:
		sweet_attack_mult = 1.15 + (0.06 if sidestep_tilted else 0.0)
		sweet_spin_mult = 1.22 + (0.10 if sidestep_tilted else 0.0)

	match mode:
		TableSpec.ShotMode.DRIVE:
			speed = lerpf(7.6, 13.4, nominal_speed) * lerpf(0.92, 1.06, stroke_distance) * sweet_attack_mult
			var base_top: float = lerpf(55.0, 260.0, clampf(0.25 + 0.75 * maxf(topspin_in, 0.0), 0.0, 1.0))
			if topspin_in < 0.0:
				base_top = lerpf(55.0, -70.0, -topspin_in)
			var drive_spin_mult: float = 1.0
			if in_sweet_spot:
				drive_spin_mult = 1.20 + (0.12 if sidestep_tilted else 0.0)
			topspin_rate = base_top * lerpf(0.7, 1.15, nominal_speed) * drive_spin_mult
			sidespin_rate = sidespin_in * lerpf(90.0, 210.0, nominal_speed) * drive_spin_mult
			min_clearance = 0.045 if in_sweet_spot else 0.085

		TableSpec.ShotMode.CHOP:
			speed = lerpf(5.4, 8.4, nominal_speed) * lerpf(0.92, 1.08, stroke_distance)
			var back_intensity: float = clampf(0.55 + 0.45 * maxf(-topspin_in, 0.0), 0.0, 1.0)
			topspin_rate = -lerpf(140.0, 310.0, back_intensity * lerpf(0.65, 1.0, nominal_speed)) * sweet_spin_mult
			sidespin_rate = sidespin_in * lerpf(80.0, 190.0, nominal_speed) * sweet_spin_mult
			min_clearance = 0.14

		TableSpec.ShotMode.PUSH:
			speed = lerpf(3.9, 6.7, stroke_distance)
			var spin_effort: float = clampf(nominal_speed, 0.1, 1.0)
			var push_back_bias: float = clampf(0.6 + 0.4 * maxf(-topspin_in, 0.0), 0.0, 1.0)
			topspin_rate = -lerpf(45.0, 240.0, spin_effort) * push_back_bias * (1.12 if in_sweet_spot else 1.0)
			sidespin_rate = sidespin_in * lerpf(35.0, 145.0, spin_effort)
			min_clearance = 0.085

		TableSpec.ShotMode.FLAT_HIT:
			var base_flat: float = lerpf(15.2, 20.5, nominal_speed) if is_smash else lerpf(10.8, 15.8, nominal_speed)
			speed = base_flat * sweet_attack_mult
			topspin_rate = topspin_in * 18.0
			sidespin_rate = sidespin_in * 16.0
			min_clearance = 0.04 if is_smash else 0.065

	var spin_vec: Vector3 = TableSpec.spin_for_travel_direction(topspin_rate, sidespin_rate, dir_z)
	return {
		"speed": speed,
		"spin": spin_vec,
		"min_clearance": min_clearance,
	}


static func _resolve_target_xz(
	target_xz: Vector2,
	mode: TableSpec.ShotMode,
	stroke_distance: float,
	dir_z: float
) -> Vector2:
	var resolved_x: float = clampf(target_xz.x, -TableSpec.HALF_WIDTH + 0.05, TableSpec.HALF_WIDTH - 0.05)
	if mode == TableSpec.ShotMode.PUSH:
		var push_depth: float = lerpf(0.35, 1.18, stroke_distance)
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
	var flight_t: float = clampf(dist_xz / maxf(desired_speed * 0.80, 2.2), 0.10, 0.95)
	var table_y: float = TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS

	var drag_boost: float = 1.0 + 0.5 * _DRAG_FACTOR * dist_xz
	var v_horiz_est: Vector3 = Vector3((delta_xz.x / flight_t) * drag_boost, 0.0, (delta_xz.y / flight_t) * drag_boost)
	var magnus_y: float = (_MAGNUS_FACTOR * launch_spin.cross(v_horiz_est)).y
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
		var sample: Dictionary = BallPhysics.simulate_until_first_bounce(test_state, 2.0, step_dt)
		var hit_net: bool = sample["hit_net"]
		var clearance: float = sample["net_clearance"]

		if hit_net or clearance < min_clearance:
			var t_net_actual: float = maxf(absf(start_pos.z) / maxf(absf(vel.z), 1.5), 0.06)
			var deficit: float = (
				(min_clearance - clearance)
				if clearance > -100.0
				else 0.18
			)
			vel.y += clampf((deficit + 0.015) / t_net_actual, 0.25, 3.2)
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
		vel.z += (err_xz.y / t_plane) * gain
		if vel.z * dir_z < 1.5:
			vel.z = dir_z * 1.5

	return vel


static func _evaluate_spin_mismatch(
	incoming_topspin: float,
	mode: TableSpec.ShotMode,
	topspin_in: float,
	is_smash: bool,
	within_clean_timing: bool
) -> Dictionary:
	var backspin_mismatch: float = 0.0
	var topspin_mismatch: float = 0.0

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

	return {
		"backspin_mismatch": backspin_mismatch,
		"topspin_mismatch": topspin_mismatch,
	}


static func _classify_quality(
	balance: float,
	backspin_mismatch: float,
	topspin_mismatch: float,
	timing_error: float,
	clean_window: float,
	sweet_window: float,
	in_sweet_spot: bool
) -> TableSpec.ShotQuality:
	if balance < 0.40:
		return TableSpec.ShotQuality.OFF_BALANCE_POPUP
	if backspin_mismatch >= 0.35 or topspin_mismatch >= 0.35:
		return TableSpec.ShotQuality.SPIN_MISMATCH
	if timing_error < -clean_window:
		return TableSpec.ShotQuality.EARLY
	if timing_error > clean_window:
		return TableSpec.ShotQuality.LATE
	if in_sweet_spot and absf(timing_error) <= sweet_window:
		return TableSpec.ShotQuality.SWEET_SPOT
	return TableSpec.ShotQuality.CLEAN
