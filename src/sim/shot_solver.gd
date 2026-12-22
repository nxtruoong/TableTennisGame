class_name ShotSolver
extends RefCounted

const _PITCH_COARSE_SAMPLES: int = 37
const _PITCH_REFINE_ITERS: int = 10
const _GOLDEN_RATIO_INV: float = 0.6180339887498949


static func solve(request: ShotRequest) -> ShotResult:
	var result: ShotResult = ShotResult.new()
	var dir_z: float = -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var clamped_balance: float = clampf(request.balance, 0.0, 1.0)
	var rub: RubberProfile = request.rubber if request.rubber != null else RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)

	var stroke_kind: StrokeProfile.StrokeKind = StrokeProfile.kind_for_request(request)
	var profile: StrokeProfile = StrokeProfile.for_kind(stroke_kind)
	var is_smash: bool = stroke_kind == StrokeProfile.StrokeKind.SMASH
	result.is_smash = is_smash

	var phase: ShotResult.ContactPhase = _classify_contact_phase(request.contact_position.y, request.incoming_velocity)
	result.contact_phase = phase

	var windows: Vector2 = StrokeProfile.compute_timing_windows(request, phase, rub)
	var clean_window: float = windows.x
	var sweet_window: float = windows.y

	var nominal_pitch: float = profile.nominal_pitch_deg(request.topspin_input)
	var target_xz: Vector2 = StrokeProfile.resolve_target_xz(request)
	var base_pitch: float = nominal_pitch
	var aim_yaw := 0.0
	if request.auto_racket_angle and (target_xz.y - request.contact_position.z) * dir_z > 0.10:
		base_pitch = _solve_auto_face_pitch(request, profile, target_xz, nominal_pitch)
		if profile.kind == StrokeProfile.StrokeKind.DRIVE and absf(request.sidespin_input) > 0.83:
			var hook_angles := _solve_hook_face_angles(request, profile, target_xz, base_pitch)
			base_pitch = hook_angles.x
			aim_yaw = hook_angles.y
		result.assist_used = true
	else:
		result.assist_used = false

	var timing_err_deg: Vector2 = profile.compute_timing_face_error_deg(request.timing_error, clean_window)
	var balance_err_deg: Vector2 = StrokeProfile.compute_balance_face_noise_deg(request)
	var extra_yaw_deg: float = aim_yaw + timing_err_deg.x + balance_err_deg.x + request.face_angle_error_deg.x
	var extra_pitch_deg: float = timing_err_deg.y + balance_err_deg.y + request.face_angle_error_deg.y

	var strike: RacketStrike = profile.build_strike(request, base_pitch, extra_yaw_deg, extra_pitch_deg)
	var outcome: RacketContact.Outcome = RacketContact.resolve(request.incoming_velocity, request.incoming_spin, strike, request.racket_spin_impact)
	var zero_spin_outcome: RacketContact.Outcome = RacketContact.resolve(request.incoming_velocity, Vector3.ZERO, strike)
	var spin_delta_v: Vector3 = outcome.velocity - zero_spin_outcome.velocity
	result.racket_spin_delta = spin_delta_v

	var in_dir_z: float = (
		signf(request.incoming_velocity.z)
		if absf(request.incoming_velocity.z) > 0.1
		else -dir_z
	)
	var incoming_topspin: float = TableSpec.topspin_along_travel(request.incoming_spin, in_dir_z)
	var incoming_sidespin_right: float = TableSpec.sidespin_right_rate(request.incoming_spin)
	var spin_mismatch: bool = _is_spin_mismatch(
		incoming_topspin,
		incoming_sidespin_right,
		request.mode,
		clampf(request.topspin_input, -1.0, 1.0),
		clampf(request.sidespin_input, -1.0, 1.0),
		is_smash,
		rub,
		spin_delta_v
	)

	result.quality = _classify_quality(
		clamped_balance,
		spin_mismatch,
		request.timing_error,
		clean_window,
		sweet_window,
		request.in_sweet_spot
	)
	result.launch_velocity = outcome.velocity
	result.launch_spin = outcome.spin
	result.face_normal = strike.face_normal
	result.racket_velocity = strike.racket_velocity
	result.contact_point = strike.contact_point
	result.applied_face_pitch_deg = rad_to_deg(asin(clampf(strike.face_normal.y, -1.0, 1.0)))

	var verify_state: BallState = BallState.new()
	verify_state.position = request.contact_position
	verify_state.velocity = outcome.velocity
	verify_state.spin = outcome.spin
	verify_state.last_hit_by = request.striker
	var sample: Dictionary = BallPhysics.simulate_until_first_bounce(verify_state, 2.5, TableSpec.FIXED_DT, request.table_spin_impact)
	result.expected_landing_xz = sample["landing_xz"]
	result.net_clearance = sample["net_clearance"]

	var post_state: BallState = sample["final_state"] as BallState
	result.post_bounce_velocity = post_state.velocity
	if sample["bounced_on_table"]:
		var impact: CollisionEvent = sample["table_event"]
		var kick := BallPhysics.table_spin_kick(impact)
		result.post_bounce_lateral_kick = kick.x
		result.post_bounce_forward_kick = kick.z * dir_z

	return result


static func solve_serve(request: ShotRequest) -> ShotResult:
	var result: ShotResult = ShotResult.new()
	var dir_z: float = -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var nominal_speed: float = clampf(request.stroke_speed, 0.15, 1.0)
	var clamped_dist: float = clampf(request.stroke_distance, 0.0, 1.0)
	var topspin_in: float = clampf(request.topspin_input, -1.0, 1.0)
	var backspin_weight := smoothstep(0.35, 0.95, -topspin_in)
	var sidespin_in: float = clampf(request.sidespin_input, -1.0, 1.0) * lerpf(1.0, 0.55, backspin_weight)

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
		var sample: Dictionary = BallPhysics.simulate_serve_trajectory(test_state, 2.6, step_dt, request.table_spin_impact)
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

	if backspin_weight > 0.0:
		test_state.velocity = vel
		var clearance_target := lerpf(min_clearance, 0.028, backspin_weight)
		vel = _lower_backspin_serve(test_state, target_xz, clearance_target, dir_z, request.table_spin_impact)

	result.launch_velocity = vel
	result.launch_spin = launch_spin
	result.quality = TableSpec.ShotQuality.SWEET_SPOT if request.in_sweet_spot else TableSpec.ShotQuality.CLEAN
	result.contact_point = start_pos
	result.face_normal = vel.normalized() if vel.length_squared() > 1e-6 else Vector3(0.0, 0.0, dir_z)
	result.racket_velocity = vel * 0.65
	result.applied_face_pitch_deg = rad_to_deg(asin(clampf(result.face_normal.y, -1.0, 1.0)))
	result.assist_used = true

	var verify_state: BallState = BallState.new()
	verify_state.position = start_pos
	verify_state.velocity = vel
	verify_state.spin = launch_spin
	verify_state.last_hit_by = request.striker
	verify_state.is_serve = true
	var final_sample: Dictionary = BallPhysics.simulate_serve_trajectory(verify_state, 2.6, TableSpec.FIXED_DT, request.table_spin_impact)
	result.expected_landing_xz = final_sample["receiver_landing_xz"]
	result.net_clearance = final_sample["net_clearance"]
	result.post_bounce_velocity = (final_sample["final_state"] as BallState).velocity
	return result


static func _lower_backspin_serve(
	serve: BallState, target: Vector2, clearance_target: float, travel: float, table_spin_impact: float
) -> Vector3:
	var dt := TableSpec.FIXED_DT
	var best_vel := serve.velocity
	var best_score := INF
	var sample := BallPhysics.simulate_serve_trajectory(serve, 2.6, dt, table_spin_impact)
	for iteration in range(10):
		if sample["own_bounces"] != 1 or sample["hit_net"] or not sample["crossed_receiver_plane"]:
			break
		var landing: Vector2 = sample["receiver_plane_xz"]
		var clearance: float = sample["net_clearance"]
		var current_err := Vector2(clearance - clearance_target, (landing.y - target.y) * travel)
		if sample["receiver_bounced"] and clearance > 0.015:
			var score := landing.distance_to(target) + absf(current_err.x) * 2.0
			if score < best_score:
				best_score = score
				best_vel = serve.velocity
			if score < 0.008:
				break

		# The launch height and speed both move the two bounce points.
		# Measure their local influence so reducing clearance keeps the return depth.
		var dy := Vector3(0.0, 0.08, 0.0)
		var dz := Vector3(0.0, 0.0, 0.10 * travel)
		var next_errors: Array[Vector2] = []
		# Probe away from the net if a lower candidate is near the cord.
		for offset: Vector3 in [dy, dz]:
			serve.velocity += offset
			var probe := BallPhysics.simulate_serve_trajectory(serve, 2.6, dt, table_spin_impact)
			serve.velocity -= offset
			if probe["own_bounces"] != 1 or probe["hit_net"] or not probe["crossed_receiver_plane"]:
				break
			var depth: float = (probe["receiver_plane_xz"] as Vector2).y
			next_errors.append(Vector2(probe["net_clearance"] - clearance, (depth - landing.y) * travel))
		if next_errors.size() != 2:
			break
		var determinant := next_errors[0].cross(next_errors[1])
		if absf(determinant) < 1e-6:
			break
		var y_step := clampf(-current_err.cross(next_errors[1]) / determinant * dy.y, -0.60, 0.60)
		var z_step := clampf(-next_errors[0].cross(current_err) / determinant * dz.z, -0.80, 0.80)
		var x_step := clampf((target.x - landing.x) / maxf(sample["flight_time"], 0.25), -0.28, 0.28)
		var correction := Vector3(x_step, y_step, z_step)
		var prior := serve.velocity
		for fraction: float in [1.0, 0.5, 0.25]:
			serve.velocity = prior + correction * fraction
			var candidate := BallPhysics.simulate_serve_trajectory(serve, 2.6, dt, table_spin_impact)
			if candidate["own_bounces"] == 1 and not candidate["hit_net"] and candidate["crossed_receiver_plane"]:
				sample = candidate
				break
			serve.velocity = prior
		if serve.velocity == prior:
			break
	return best_vel


static func _solve_hook_face_angles(
	request: ShotRequest, profile: StrokeProfile, target: Vector2, pitch: float
) -> Vector2:
	var yaw := 0.0
	var best_angles := Vector2(pitch, yaw)
	var best_score := INF
	var nominal_pitch := profile.nominal_pitch_deg(request.topspin_input)
	var travel := -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var distance := maxf(absf(target.y - request.contact_position.z), 0.50)
	for iteration in range(3):
		var strike := profile.build_strike(request, pitch, yaw)
		var impact := RacketContact.resolve(request.incoming_velocity, request.incoming_spin, strike, request.racket_spin_impact)
		if not impact.did_contact or impact.velocity.z * travel <= 0.45:
			break
		var ball := BallState.new()
		ball.position = request.contact_position
		ball.velocity = impact.velocity
		ball.spin = impact.spin
		ball.last_hit_by = request.striker
		var sample := BallPhysics.simulate_until_first_bounce(ball, 2.4, TableSpec.FIXED_DT, request.table_spin_impact)
		if sample["hit_net"] or not sample["crossed_table_plane"]:
			break
		var landing: Vector2 = sample["table_plane_xz"]
		var score := landing.distance_to(target)
		if not sample["bounced_on_table"] or landing.y * travel <= 0.0:
			score += 2.0
		if score < best_score:
			best_score = score
			best_angles = Vector2(pitch, yaw)
		if absf(landing.x - target.x) < 0.025:
			break
		var next_yaw := clampf(yaw - travel * rad_to_deg(atan2(target.x - landing.x, distance)) * 0.85, -20.0, 20.0)
		if absf(next_yaw - yaw) < 0.2:
			break
		yaw = next_yaw
		pitch = _solve_auto_face_pitch(request, profile, target, nominal_pitch, yaw)
	return best_angles


static func _solve_auto_face_pitch(
	request: ShotRequest,
	profile: StrokeProfile,
	target_xz: Vector2,
	nominal_pitch: float,
	yaw: float = 0.0
) -> float:
	var p_min: float = profile.pitch_search_min_deg
	var p_max: float = profile.pitch_search_max_deg
	var coarse_dt: float = TableSpec.FIXED_DT * 2.0

	var best_idx: int = 0
	var best_score: float = INF
	var coarse_pitches: PackedFloat32Array = PackedFloat32Array()
	coarse_pitches.resize(_PITCH_COARSE_SAMPLES)

	for i: int in range(_PITCH_COARSE_SAMPLES):
		var t: float = float(i) / float(_PITCH_COARSE_SAMPLES - 1)
		var p: float = lerpf(p_min, p_max, t)
		coarse_pitches[i] = p
		var score: float = _evaluate_pitch_score(request, profile, target_xz, nominal_pitch, p, coarse_dt, yaw)
		if score < best_score:
			best_score = score
			best_idx = i

	var lo: float = coarse_pitches[maxi(0, best_idx - 1)]
	var hi: float = coarse_pitches[mini(_PITCH_COARSE_SAMPLES - 1, best_idx + 1)]
	var fine_dt: float = TableSpec.FIXED_DT

	var x1: float = hi - _GOLDEN_RATIO_INV * (hi - lo)
	var x2: float = lo + _GOLDEN_RATIO_INV * (hi - lo)
	var f1: float = _evaluate_pitch_score(request, profile, target_xz, nominal_pitch, x1, fine_dt, yaw)
	var f2: float = _evaluate_pitch_score(request, profile, target_xz, nominal_pitch, x2, fine_dt, yaw)

	for _iter: int in range(_PITCH_REFINE_ITERS):
		if f1 < f2:
			hi = x2
			x2 = x1
			f2 = f1
			x1 = hi - _GOLDEN_RATIO_INV * (hi - lo)
			f1 = _evaluate_pitch_score(request, profile, target_xz, nominal_pitch, x1, fine_dt, yaw)
		else:
			lo = x1
			x1 = x2
			f1 = f2
			x2 = lo + _GOLDEN_RATIO_INV * (hi - lo)
			f2 = _evaluate_pitch_score(request, profile, target_xz, nominal_pitch, x2, fine_dt, yaw)

	return x1 if f1 <= f2 else x2


static func _evaluate_pitch_score(
	request: ShotRequest,
	profile: StrokeProfile,
	target_xz: Vector2,
	nominal_pitch: float,
	pitch_deg: float,
	dt: float,
	yaw: float
) -> float:
	var dir_z: float = -1.0 if request.striker == TableSpec.CourtSide.PLAYER else 1.0
	var opp_side: TableSpec.CourtSide = (
		TableSpec.CourtSide.OPPONENT
		if request.striker == TableSpec.CourtSide.PLAYER
		else TableSpec.CourtSide.PLAYER
	)
	var target_depth: float = absf(target_xz.y)
	var strike: RacketStrike = profile.build_strike(request, pitch_deg, yaw)
	# Partial spin compensation during pitch selection only. Actual impact uses the full spin.
	var read_spin := request.incoming_spin
	var heavy := smoothstep(70.0, 240.0, absf(read_spin.x))
	match profile.kind:
		StrokeProfile.StrokeKind.FLAT_HIT:
			read_spin.x *= 1.0 - 0.28 * heavy
		StrokeProfile.StrokeKind.PUSH:
			if read_spin.x * dir_z < 0.0:
				read_spin.x *= 1.0 - 0.15 * heavy
		StrokeProfile.StrokeKind.DRIVE:
			var brush := clampf(request.topspin_input / 0.75, 0.0, 1.0)
			read_spin.x *= 1.0 - 0.20 * heavy * (1.0 - brush)
	var outcome: RacketContact.Outcome = RacketContact.resolve(request.incoming_velocity, read_spin, strike, request.racket_spin_impact)
	if not outcome.did_contact or outcome.velocity.z * dir_z <= 0.45:
		return 1000.0 + absf(pitch_deg - nominal_pitch)

	var probe: BallState = BallState.new()
	probe.position = request.contact_position
	probe.velocity = outcome.velocity
	probe.spin = outcome.spin
	probe.last_hit_by = request.striker
	var fl: Dictionary = BallPhysics.simulate_until_first_bounce(probe, 2.4, dt, request.table_spin_impact)

	var hit_net: bool = bool(fl["hit_net"])
	var clearance: float = float(fl["net_clearance"])
	var bounced: bool = bool(fl["bounced_on_table"])
	var bounced_side: TableSpec.CourtSide = fl["bounced_side"]
	var min_clr: float = minf(profile.min_net_clearance, profile.preferred_net_clearance(request))

	var arc_penalty: float = maxf(0.0, clearance - 0.30) * 0.45
	if profile.kind == StrokeProfile.StrokeKind.CHOP:
		var travel_depth := absf(request.contact_position.z) + target_depth
		var height := request.contact_position.y - TableSpec.TABLE_HEIGHT - TableSpec.BALL_RADIUS
		var line_clearance := height * target_depth / travel_depth - TableSpec.NET_HEIGHT
		var safe_clearance := maxf(0.08, line_clearance + 0.055)
		var safe_apex := maxf(request.contact_position.y, TableSpec.NET_TOP_Y + TableSpec.BALL_RADIUS + 0.08)
		var excess_rise := maxf(0.0, float(fl["apex_y"]) - safe_apex - 0.08)
		# A chop that balloons is a poor candidate even when its first bounce is legal.
		if excess_rise > 0.35:
			return 200.0 + excess_rise * 10.0
		arc_penalty += maxf(0.0, clearance - safe_clearance) * 2.5 + excess_rise * 3.0

	if not hit_net and clearance >= min_clr and bounced and bounced_side == opp_side:
		var land_xz: Vector2 = fl["landing_xz"] as Vector2
		var depth_err: float = absf(absf(land_xz.y) - target_depth)
		if profile.kind == StrokeProfile.StrokeKind.DRIVE and profile.drive_arc_strength(request) > 0.0:
			var preferred := profile.preferred_net_clearance(request)
			arc_penalty += maxf(0.0, preferred - clearance) * 2.5
		elif profile.kind == StrokeProfile.StrokeKind.PUSH:
			arc_penalty += maxf(0.0, clearance - 0.045) * smoothstep(0.35, 1.0, -request.topspin_input)
		return depth_err + arc_penalty + absf(pitch_deg - nominal_pitch) * 0.0015

	if not hit_net and clearance >= min_clr:
		var plane_xz: Vector2 = (
			fl["table_plane_xz"] as Vector2
			if bool(fl["crossed_table_plane"])
			else fl["landing_xz"] as Vector2
		)
		var depth_signed: float = plane_xz.y * dir_z
		var chop_penalty := arc_penalty if profile.kind == StrokeProfile.StrokeKind.CHOP else 0.0
		return 10.0 + absf(depth_signed - target_depth) + chop_penalty + absf(pitch_deg - nominal_pitch) * 0.002

	var clr_deficit: float = (min_clr - clearance) if clearance > -10.0 else 3.0
	return 100.0 + maxf(0.0, clr_deficit) * 10.0 + absf(pitch_deg - nominal_pitch) * 0.01


static func _is_spin_mismatch(
	incoming_topspin: float,
	incoming_sidespin_right: float,
	mode: TableSpec.ShotMode,
	topspin_in: float,
	sidespin_in: float,
	is_smash: bool,
	rubber: RubberProfile,
	spin_delta_v: Vector3
) -> bool:
	if rubber.friction < 0.30:
		return false
	if incoming_topspin < -110.0 and spin_delta_v.y < -0.75:
		if mode == TableSpec.ShotMode.FLAT_HIT and not is_smash:
			return true
		if mode == TableSpec.ShotMode.DRIVE and topspin_in < 0.25:
			return true
	if incoming_topspin > 130.0 and spin_delta_v.y > 0.75:
		if mode == TableSpec.ShotMode.PUSH:
			return true
		if mode == TableSpec.ShotMode.FLAT_HIT and not is_smash:
			return true
	var abs_in_side: float = absf(incoming_sidespin_right)
	if abs_in_side > 110.0 and absf(spin_delta_v.x) > 0.90:
		var side_sign: float = signf(incoming_sidespin_right)
		var counter_side: float = -sidespin_in * side_sign
		if counter_side < 0.30:
			return true
	return false


static func _classify_quality(
	balance: float,
	spin_mismatch: bool,
	timing_error: float,
	clean_window: float,
	sweet_window: float,
	in_sweet_spot: bool
) -> TableSpec.ShotQuality:
	if balance < 0.40:
		return TableSpec.ShotQuality.OFF_BALANCE_POPUP
	if spin_mismatch:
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
