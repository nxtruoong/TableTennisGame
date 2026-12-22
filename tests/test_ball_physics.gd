class_name TestBallPhysics
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _case_assertions: int = 0


func run_all() -> void:
	_run_case("determinism_and_immutability", _test_determinism_and_immutability)
	_run_case("gravity_and_quadratic_air_drag", _test_gravity_and_quadratic_drag)
	_run_case("topspin_magnus_dip", _test_topspin_magnus_dip)
	_run_case("backspin_magnus_float", _test_backspin_magnus_float)
	_run_case("sidespin_magnus_curve", _test_sidespin_magnus_curve)
	_run_case("spin_parameter_magnus_and_saturation", _test_spin_parameter_magnus_and_saturation)
	_run_case("airspeed_scaled_spin_decay", _test_airspeed_scaled_spin_decay)
	_run_case("spin_dependent_drag", _test_spin_dependent_drag)
	_run_case("racket_contact_restitution_and_swing_speed", _test_racket_contact_restitution_and_swing_speed)
	_run_case("racket_contact_incoming_spin_and_rubbers", _test_racket_contact_incoming_spin_and_rubbers)
	_run_case("stroke_profile_kinematics_and_errors", _test_stroke_profile_kinematics_and_errors)
	_run_case("adjustable_spin_impact", _test_adjustable_spin_impact)
	_run_case("spin_coupled_bounce_friction", _test_spin_coupled_bounce_friction)
	_run_case("swept_table_bounce_35ms_and_floor", _test_swept_table_bounce_35ms_and_floor)
	_run_case("net_mesh_and_net_cord", _test_net_mesh_and_net_cord)
	_run_case("shot_solver_assist_on_vs_off_height_and_determinism", _test_shot_solver_assist_on_vs_off_height_and_determinism)
	_run_case("shot_solver_short_vs_long_push", _test_shot_solver_short_vs_long_push)
	_run_case("low_chop_with_variable_backspin", _test_low_chop)
	_run_case("low_chop_against_amplified_topspin", _test_chop_against_amplified_topspin)
	_run_case("held_shot_depth_and_brush", _test_held_shot)
	_run_case("heavy_spin_trajectory_profiles", _test_heavy_spin_trajectory_profiles)
	_run_case("shot_solver_sweet_spot_bonus", _test_shot_solver_sweet_spot_bonus)
	_run_case("shot_solver_ball_speed_mult_scaling", _test_shot_solver_ball_speed_mult_scaling)
	_run_case("shot_solver_error_physics_and_smash", _test_shot_solver_error_physics_and_smash)
	_run_case("fast_topspin_vs_flat_vs_backspin_bounce", _test_fast_topspin_vs_flat_vs_backspin_bounce)
	_run_case("moderate_spin_table_kick", _test_moderate_spin_table_kick)
	_run_case("plastic_ball_rebound_examples", _test_plastic_bounces)
	_run_case("high_speed_lift_valley", _test_lift_valley)
	_run_case("prepared_spin_return", _test_preparation)
	_run_case("assisted_block_vs_brush", _test_assisted_block_vs_brush)
	_run_case("corkscrew_sidespin_table_bounce_kick", _test_corkscrew_sidespin_table_bounce_kick)
	_run_case("ghost_ball_heavy_short_backspin_check", _test_ghost_ball_heavy_short_backspin_check)
	_run_case("racket_incoming_sidespin_deflection_and_counter", _test_racket_incoming_sidespin_deflection_and_counter)
	_run_case("spin_continuation_pace_borrowing_and_varied_speed", _test_spin_continuation_pace_borrowing_and_varied_speed)
	_run_case("net_cord_topspin_climbs_over_while_backspin_rebounds", _test_net_cord_spin_climb_vs_rebound)
	_run_case("legal_serve_solver_own_side_then_receiver_side_and_spin_variants", _test_legal_serve_solver_variants)
	_run_case("rubber_profiles_differentiate_spin_speed_and_spin_reversal", _test_rubber_profiles)
	_run_case("around_the_net_sidespin_hook_is_legal", _test_around_the_net_sidespin_hook)
	_run_case("contact_phase_on_the_rise_apex_and_below_table_physics", _test_contact_phase_physics)
	_run_case("early_rise_timing_window_is_sharply_stricter_than_apex", _test_early_rise_strict_timing_window)


func _run_case(case_name: String, fn: Callable) -> void:
	var before_failures: int = failures.size()
	_case_assertions = 0
	var completed: Variant = fn.call()
	if completed != true:
		failures.append("Test function aborted abnormally before completion")
	elif _case_assertions == 0:
		failures.append("Test function executed zero assertions")
	if failures.size() == before_failures:
		passed += 1
		print("[PASS] %s (%d assertions)" % [case_name, _case_assertions])
	else:
		failed += 1
		print("[FAIL] %s" % case_name)
		for i: int in range(before_failures, failures.size()):
			print("       - %s" % failures[i])


func _assert_true(condition: bool, message: String) -> void:
	_case_assertions += 1
	if not condition:
		failures.append(message)


func _make_ball(pos: Vector3, vel: Vector3, spin: Vector3 = Vector3.ZERO) -> BallState:
	var s: BallState = BallState.new()
	s.position = pos
	s.velocity = vel
	s.spin = spin
	s.last_hit_by = TableSpec.CourtSide.PLAYER
	return s


func _test_heavy_spin_trajectory_profiles() -> bool:
	var target := Vector2(0, -0.95)
	var light_drive := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, Vector2.RIGHT, 0.0, target)
	var drive := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, Vector2.RIGHT, 1.0, target)
	for req: ShotRequest in [light_drive, drive]:
		req.contact_position = Vector3(0, 0.98, 1.20)
		req.incoming_velocity = Vector3(0, -0.3, 7)
		req.ball_speed_mult = GameConfig.new().ball_speed_mult_for_request(req)
	var light_loop := ShotSolver.solve(light_drive)
	var heavy_loop := ShotSolver.solve(drive)
	_assert_true(heavy_loop.net_clearance > light_loop.net_clearance + 0.045 and
		heavy_loop.launch_spin.length() > light_loop.launch_spin.length(),
		"Heavy topspin should clear higher with more spin")
	_assert_true(heavy_loop.expected_landing_xz.distance_to(drive.target_xz) < 0.06,
		"Higher topspin arc should land on target")

	var light_side := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, Vector2.DOWN, 0.0, target)
	var heavy_side := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, Vector2.DOWN, 1.0, target)
	for req: ShotRequest in [light_side, heavy_side]:
		req.contact_position = drive.contact_position
		req.incoming_velocity = drive.incoming_velocity
		req.ball_speed_mult = GameConfig.new().ball_speed_mult_for_request(req)
	var light_hook := ShotSolver.solve(light_side)
	var heavy_hook := ShotSolver.solve(heavy_side)
	_assert_true(_lateral_curve(heavy_side, heavy_hook) > _lateral_curve(light_side, light_hook) + 0.03,
		"Heavy sidespin should bend farther off the start-to-landing line")
	_assert_true(heavy_hook.net_clearance > light_hook.net_clearance + 0.02 and
		heavy_hook.expected_landing_xz.distance_to(drive.target_xz) < 0.08,
		"Wider sidespin arc should clear higher and keep the aim")

	var cut := ShotRequest.new()
	cut.mode = TableSpec.ShotMode.PUSH
	cut.contact_position = Vector3(0, 0.94, 1.05)
	cut.incoming_velocity = Vector3(0, -0.35, 5.2)
	cut.stroke_speed = 0.78
	cut.stroke_distance = 0.60
	cut.topspin_input = -0.28
	var light_push := ShotSolver.solve(cut)
	cut.topspin_input = -1.0
	var heavy_push := ShotSolver.solve(cut)
	_assert_true(heavy_push.net_clearance > 0.02 and heavy_push.net_clearance < light_push.net_clearance - 0.035 and
		heavy_push.expected_landing_xz.distance_to(light_push.expected_landing_xz) < 0.03,
		"Heavier push should pass lower while keeping push depth")

	cut.contact_position = Vector3(0.18, 1.01, 1.60)
	cut.target_xz = Vector2(-0.20, -0.48)
	cut.stroke_speed = 0.70
	cut.stroke_distance = (0.48 - 0.42) / 0.76
	cut.topspin_input = -0.28
	var light_serve := ShotSolver.solve_serve(cut)
	cut.topspin_input = -1.0
	var heavy_serve := ShotSolver.solve_serve(cut)
	var ball := _make_ball(cut.contact_position, heavy_serve.launch_velocity, heavy_serve.launch_spin)
	ball.is_serve = true
	var serve_flight := BallPhysics.simulate_serve_trajectory(ball)
	_assert_true(serve_flight["own_bounces"] == 1 and serve_flight["receiver_bounced"] and not serve_flight["hit_net"],
		"Heavy backspin serve must have both legal bounces")
	_assert_true(heavy_serve.net_clearance > 0.02 and heavy_serve.net_clearance < light_serve.net_clearance - 0.06 and
		heavy_serve.expected_landing_xz.distance_to(cut.target_xz) < 0.04,
		"Heavy backspin serve should pass low and preserve placement")
	return true


func _lateral_curve(req: ShotRequest, shot: ShotResult) -> float:
	var ball := _make_ball(req.contact_position, shot.launch_velocity, shot.launch_spin)
	var start := Vector2(ball.position.x, ball.position.z)
	var chord := (shot.expected_landing_xz - start).normalized()
	var max_curve := 0.0
	for frame in range(200):
		var step := BallPhysics.step(ball)
		if not step.events.is_empty():
			break
		ball = step.state
		var xz := Vector2(ball.position.x, ball.position.z)
		max_curve = maxf(max_curve, absf((xz - start).cross(chord)))
	return max_curve


func _test_adjustable_spin_impact() -> bool:
	var ball := _make_ball(Vector3(0, 0.781, -0.6), Vector3(0, -2.5, -8), Vector3(-400, 0, 180))
	var off := BallPhysics.step(ball, TableSpec.FIXED_DT, 0.0)
	var base := BallPhysics.step(ball, TableSpec.FIXED_DT, 1.0)
	var strong := BallPhysics.step(ball, TableSpec.FIXED_DT, 2.5)
	_assert_true(off.events.size() == 1 and strong.events.size() == 1 and base.events.size() == 1,
		"All settings should bounce once")
	if off.events.size() != 1 or strong.events.size() != 1 or base.events.size() != 1:
		return true
	var base_kick := BallPhysics.table_spin_kick(base.events[0])
	var strong_kick := BallPhysics.table_spin_kick(strong.events[0])
	_assert_true(BallPhysics.table_spin_kick(off.events[0]).length() < 0.001, "Table gain at zero ignores incoming spin at contact")
	_assert_true(base_kick.length() > 0.1 and strong_kick.length() > base_kick.length() * 2.0,
		"High table gain strengthens the rebound change")
	_assert_true(off.state.spin.length() > 100.0, "A spin-independent bounce preserves rotation in flight")

	var strike := RacketStrike.from_rubber(Vector3(0, 0.15, -1).normalized(), Vector3(0, 1, -2), Vector3.ZERO,
		RubberProfile.create(RubberProfile.Archetype.ALL_ROUND))
	var incoming := Vector3(0, -0.2, 6)
	var spin := Vector3(-200, 260, 0)
	var flat_hit := RacketContact.resolve(incoming, Vector3.ZERO, strike)
	var no_spin_hit := RacketContact.resolve(incoming, spin, strike, 0.0)
	var normal_hit := RacketContact.resolve(incoming, spin, strike, 1.0)
	var boosted_hit := RacketContact.resolve(incoming, spin, strike, 2.5)
	_assert_true(no_spin_hit.velocity.is_equal_approx(flat_hit.velocity), "Racket gain at zero ignores incoming spin")
	var base_delta := normal_hit.velocity.distance_to(flat_hit.velocity)
	_assert_true(base_delta > 0.1 and boosted_hit.velocity.distance_to(flat_hit.velocity) > 2 * base_delta,
		"Racket spin gain strengthens the deflection")
	var req := ShotRequest.new()
	req.mode = TableSpec.ShotMode.FLAT_HIT
	req.auto_racket_angle = false
	req.incoming_velocity = incoming
	req.incoming_spin = spin
	req.racket_spin_impact = 0.0
	var no_reaction := ShotSolver.solve(req)
	req.racket_spin_impact = 2.5
	var strong_reaction := ShotSolver.solve(req)
	_assert_true(no_reaction.racket_spin_delta.length() < 0.001 and strong_reaction.racket_spin_delta.length() > 0.1,
		"Shot solver must apply the configured spin impact to racket deflection")
	return true


func _test_determinism_and_immutability() -> bool:
	var initial_a: BallState = _make_ball(Vector3(0.12, 0.98, 1.15), Vector3(-0.6, 1.4, -10.5), Vector3(-180.0, 95.0, 0.0))
	var initial_b: BallState = initial_a.duplicate_state()
	var snap_pos: Vector3 = initial_a.position
	var snap_vel: Vector3 = initial_a.velocity
	var snap_spin: Vector3 = initial_a.spin

	var state_a: BallState = initial_a
	var state_b: BallState = initial_b
	for _i: int in range(240):
		var res_a: StepResult = BallPhysics.step(state_a, TableSpec.FIXED_DT)
		var res_b: StepResult = BallPhysics.step(state_b, TableSpec.FIXED_DT)
		state_a = res_a.state
		state_b = res_b.state

	_assert_true(initial_a.position == snap_pos and initial_a.velocity == snap_vel and initial_a.spin == snap_spin,
		"BallPhysics.step mutated input BallState")
	_assert_true(state_a.position == state_b.position, "Determinism mismatch in position")
	_assert_true(state_a.velocity == state_b.velocity, "Determinism mismatch in velocity")
	_assert_true(state_a.spin == state_b.spin, "Determinism mismatch in spin")
	_assert_true(state_a.bounces_opponent_side == state_b.bounces_opponent_side, "Determinism mismatch in opponent bounces")
	_assert_true(state_a.touched_net == state_b.touched_net and state_a.is_live == state_b.is_live, "Determinism mismatch in flags")
	return true


func _test_gravity_and_quadratic_drag() -> bool:
	var fast: BallState = _make_ball(Vector3(0.0, 1.5, 1.0), Vector3(0.0, 0.0, -16.0))
	var slow: BallState = _make_ball(Vector3(0.0, 1.5, 1.0), Vector3(0.0, 0.0, -8.0))

	var fast_speed_0: float = absf(fast.velocity.z)
	var slow_speed_0: float = absf(slow.velocity.z)
	var prev_y: float = fast.position.y

	for _i: int in range(24):
		fast = BallPhysics.step(fast, TableSpec.FIXED_DT).state
		slow = BallPhysics.step(slow, TableSpec.FIXED_DT).state
		_assert_true(fast.position.y < prev_y, "Ball should fall under gravity")
		prev_y = fast.position.y

	var fast_drop: float = fast_speed_0 - absf(fast.velocity.z)
	var slow_drop: float = slow_speed_0 - absf(slow.velocity.z)
	_assert_true(fast_drop > 1.5, "Expected significant air drag on fast ball, got %.4f" % fast_drop)
	_assert_true(slow_drop > 0.3, "Expected measurable air drag on slow ball, got %.4f" % slow_drop)
	_assert_true(fast_drop > slow_drop * 2.5, "Quadratic drag should decelerate 2x faster ball >2.5x more (fast=%.3f, slow=%.3f)" % [fast_drop, slow_drop])
	return true


func _test_topspin_magnus_dip() -> bool:
	var pos: Vector3 = Vector3(0.0, 1.02, 1.10)
	var vel: Vector3 = Vector3(0.0, 1.5, -10.0)
	var flat_sample: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))
	var top_sample: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(-240.0, 0.0, 0.0)))

	_assert_true(top_sample["bounced_on_table"], "Topspin shot should bounce on table")
	_assert_true(top_sample["bounced_side"] == TableSpec.CourtSide.OPPONENT, "Topspin shot should land on opponent side")
	var flat_z: float = flat_sample["table_plane_xz"].y
	var top_z: float = top_sample["table_plane_xz"].y
	_assert_true(top_z > flat_z + 0.12, "Topspin should dip and land closer to net (top_z=%.3f, flat_z=%.3f)" % [top_z, flat_z])
	return true


func _test_backspin_magnus_float() -> bool:
	var pos: Vector3 = Vector3(0.0, 1.00, 1.10)
	var vel: Vector3 = Vector3(0.0, 1.35, -8.5)
	var flat_sample: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))
	var back_sample: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(240.0, 0.0, 0.0)))

	var flat_z: float = flat_sample["table_plane_xz"].y
	var back_z: float = back_sample["table_plane_xz"].y
	_assert_true(back_z < flat_z - 0.15, "Backspin should float farther past net (back_z=%.3f, flat_z=%.3f)" % [back_z, flat_z])
	_assert_true(back_sample["apex_y"] > flat_sample["apex_y"] + 0.02, "Backspin should hold a higher apex")
	return true


func _test_sidespin_magnus_curve() -> bool:
	var pos: Vector3 = Vector3(0.0, 1.02, 1.10)
	var vel: Vector3 = Vector3(0.0, 1.45, -9.5)
	var straight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))
	var left_curve: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(0.0, 240.0, 0.0)))
	var right_curve: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(0.0, -240.0, 0.0)))

	var x_straight: float = straight["table_plane_xz"].x
	var x_left: float = left_curve["table_plane_xz"].x
	var x_right: float = right_curve["table_plane_xz"].x
	_assert_true(absf(x_straight) < 0.005, "Zero sidespin should stay straight (x=%.4f)" % x_straight)
	_assert_true(x_left < -0.06, "Left sidespin (spin.y > 0) should curve toward -X (x=%.4f)" % x_left)
	_assert_true(x_right > 0.06, "Right sidespin (spin.y < 0) should curve toward +X (x=%.4f)" % x_right)
	return true


func _test_spin_parameter_magnus_and_saturation() -> bool:
	var pos: Vector3 = Vector3(0.0, 2.0, 1.0)
	var vel: Vector3 = Vector3(0.0, 0.0, -12.0)

	var low_ball: BallState = _make_ball(pos, vel, Vector3(0.0, -120.0, 0.0))
	var mid_ball: BallState = _make_ball(pos, vel, Vector3(0.0, -360.0, 0.0))
	var high_ball: BallState = _make_ball(pos, vel, Vector3(0.0, -720.0, 0.0))

	for _i: int in range(48):
		low_ball = BallPhysics.step(low_ball, TableSpec.FIXED_DT).state
		mid_ball = BallPhysics.step(mid_ball, TableSpec.FIXED_DT).state
		high_ball = BallPhysics.step(high_ball, TableSpec.FIXED_DT).state

	_assert_true(mid_ball.position.x > low_ball.position.x + 0.04,
		"Higher SP must produce greater lateral Magnus curve (mid=%.4f, low=%.4f)" % [mid_ball.position.x, low_ball.position.x])
	_assert_true(high_ball.position.x > mid_ball.position.x + 0.02,
		"Further increasing SP must still increase Magnus curve (high=%.4f, mid=%.4f)" % [high_ball.position.x, mid_ball.position.x])
	_assert_true(high_ball.position.x < mid_ball.position.x * 1.65,
		"Saturating C_L(SP) must curve sub-linearly when doubling high spin (high=%.4f, mid=%.4f)" % [high_ball.position.x, mid_ball.position.x])
	var parallel_accel: Vector3 = BallPhysics.aerodynamic_acceleration(vel, Vector3(0.0, 0.0, -400.0))
	_assert_true(absf(parallel_accel.x) < 1e-6 and absf(parallel_accel.y) < 1e-6,
		"Spin parallel to velocity must produce zero transverse Magnus acceleration (%s)" % str(parallel_accel))
	return true


func _test_airspeed_scaled_spin_decay() -> bool:
	var init_spin: Vector3 = Vector3(-360.0, 0.0, 0.0)
	var slow_ball: BallState = _make_ball(Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, -4.0), init_spin)
	var fast_ball: BallState = _make_ball(Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, -20.0), init_spin)
	var still_ball: BallState = _make_ball(Vector3(0.0, 3.0, 0.0), Vector3.ZERO, init_spin)

	for _i: int in range(60):
		slow_ball = BallPhysics.step(slow_ball, TableSpec.FIXED_DT).state
		fast_ball = BallPhysics.step(fast_ball, TableSpec.FIXED_DT).state
		still_ball = BallPhysics.step(still_ball, TableSpec.FIXED_DT).state

	var slow_loss: float = init_spin.length() - slow_ball.spin.length()
	var fast_loss: float = init_spin.length() - fast_ball.spin.length()
	var still_loss: float = init_spin.length() - still_ball.spin.length()
	_assert_true(slow_loss > 5.0, "Slow flying ball must lose measurable spin in 0.25s (loss=%.2f)" % slow_loss)
	_assert_true(fast_loss > slow_loss * 1.8,
		"Higher airspeed must decay spin significantly faster (fast_loss=%.2f, slow_loss=%.2f)" % [fast_loss, slow_loss])
	_assert_true(still_loss > 0.5 and still_loss < slow_loss,
		"Still-air spin decay must be smaller than moving-ball decay (still=%.2f, slow=%.2f)" % [still_loss, slow_loss])
	return true


func _test_spin_dependent_drag() -> bool:
	var vel: Vector3 = Vector3(0.0, 0.0, -14.0)
	var flat_ball: BallState = _make_ball(Vector3(0.0, 3.0, 0.0), vel, Vector3.ZERO)
	var spin_ball: BallState = _make_ball(Vector3(0.0, 3.0, 0.0), vel, Vector3(0.0, 0.0, -500.0))

	for _i: int in range(48):
		flat_ball = BallPhysics.step(flat_ball, TableSpec.FIXED_DT).state
		spin_ball = BallPhysics.step(spin_ball, TableSpec.FIXED_DT).state

	var flat_drop: float = absf(vel.z) - absf(flat_ball.velocity.z)
	var spin_drop: float = absf(vel.z) - absf(spin_ball.velocity.z)
	_assert_true(spin_drop > flat_drop + 0.08,
		"Higher SP must mildly raise aerodynamic drag (spin_drop=%.3f, flat_drop=%.3f)" % [spin_drop, flat_drop])
	_assert_true(spin_drop < flat_drop * 1.45,
		"Spin drag increase must remain mild (spin_drop=%.3f, flat_drop=%.3f)" % [spin_drop, flat_drop])
	return true


func _test_racket_contact_restitution_and_swing_speed() -> bool:
	var all_round: RubberProfile = RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)
	var normal: Vector3 = Vector3(0.0, 0.0, -1.0)
	var v_in: Vector3 = Vector3(0.0, 0.0, 8.0)

	var slow_strike: RacketStrike = RacketStrike.from_rubber(normal, Vector3(0.0, 0.0, -4.0), Vector3.ZERO, all_round)
	var fast_strike: RacketStrike = RacketStrike.from_rubber(normal, Vector3(0.0, 0.0, -16.0), Vector3.ZERO, all_round)

	var slow_out: RacketContact.Outcome = RacketContact.resolve(v_in, Vector3.ZERO, slow_strike)
	var fast_out: RacketContact.Outcome = RacketContact.resolve(v_in, Vector3.ZERO, fast_strike)
	var fast_out_repeat: RacketContact.Outcome = RacketContact.resolve(v_in, Vector3.ZERO, fast_strike)

	_assert_true(slow_out.did_contact and fast_out.did_contact, "Opposing racket motion must register contact")
	_assert_true(fast_out.velocity.length() > slow_out.velocity.length() + 12.0,
		"Faster swing must launch a faster ball (fast=%.2f, slow=%.2f)" % [fast_out.velocity.length(), slow_out.velocity.length()])
	var e_slow: float = (-(slow_out.velocity.z - slow_strike.racket_velocity.z)) / slow_out.normal_impact_speed
	var e_fast: float = (-(fast_out.velocity.z - fast_strike.racket_velocity.z)) / fast_out.normal_impact_speed
	_assert_true(e_slow > 0.65 and e_slow < 0.88, "Slow normal restitution must stay in realistic range (e=%.3f)" % e_slow)
	_assert_true(e_fast < e_slow - 0.02,
		"Higher impact speed must lower effective normal restitution (e_fast=%.3f, e_slow=%.3f)" % [e_fast, e_slow])
	_assert_true(fast_out.velocity == fast_out_repeat.velocity and fast_out.spin == fast_out_repeat.spin,
		"RacketContact.resolve must be strictly deterministic")
	return true


func _test_racket_contact_incoming_spin_and_rubbers() -> bool:
	var all_round: RubberProfile = RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)
	var tacky: RubberProfile = RubberProfile.create(RubberProfile.Archetype.TACKY_LOOPER)
	var speed_rub: RubberProfile = RubberProfile.create(RubberProfile.Archetype.SPEED_SMASHER)
	var pips: RubberProfile = RubberProfile.create(RubberProfile.Archetype.LONG_PIPS_CHOPPER)

	var flat_strike: RacketStrike = RacketStrike.from_rubber(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -10.0), Vector3.ZERO, all_round)
	var v_in: Vector3 = Vector3(0.0, -0.4, 8.0)
	var in_backspin: Vector3 = TableSpec.spin_for_travel_direction(-320.0, 0.0, 1.0)
	var in_topspin: Vector3 = TableSpec.spin_for_travel_direction(320.0, 0.0, 1.0)

	var vs_dead: RacketContact.Outcome = RacketContact.resolve(v_in, Vector3.ZERO, flat_strike)
	var vs_back: RacketContact.Outcome = RacketContact.resolve(v_in, in_backspin, flat_strike)
	var vs_top: RacketContact.Outcome = RacketContact.resolve(v_in, in_topspin, flat_strike)
	_assert_true(vs_back.velocity.y < vs_dead.velocity.y - 2.0,
		"Incoming backspin into flat face must pull ball downward (back_vy=%.2f, dead_vy=%.2f)" % [vs_back.velocity.y, vs_dead.velocity.y])
	_assert_true(vs_top.velocity.y > vs_dead.velocity.y + 2.0,
		"Incoming topspin into flat face must lift ball upward (top_vy=%.2f, dead_vy=%.2f)" % [vs_top.velocity.y, vs_dead.velocity.y])

	var loop_normal: Vector3 = Vector3(0.0, -0.34, -0.94).normalized()
	var loop_vel: Vector3 = Vector3(0.0, 11.0, -11.0)
	var tacky_loop: RacketContact.Outcome = RacketContact.resolve(
		v_in, Vector3.ZERO, RacketStrike.from_rubber(loop_normal, loop_vel, Vector3.ZERO, tacky)
	)
	var speed_loop: RacketContact.Outcome = RacketContact.resolve(
		v_in, Vector3.ZERO, RacketStrike.from_rubber(loop_normal, loop_vel, Vector3.ZERO, speed_rub)
	)
	var tacky_top: float = TableSpec.topspin_along_travel(tacky_loop.spin, -1.0)
	var speed_top: float = TableSpec.topspin_along_travel(speed_loop.spin, -1.0)
	_assert_true(tacky_top > speed_top * 1.20,
		"Tacky rubber must impart more topspin than speed rubber (tacky=%.1f, speed=%.1f)" % [tacky_top, speed_top])
	_assert_true(absf(speed_loop.velocity.z) > absf(tacky_loop.velocity.z) + 0.5,
		"Speed rubber must rebound faster forward than tacky rubber (speed_vz=%.2f, tacky_vz=%.2f)" % [absf(speed_loop.velocity.z), absf(tacky_loop.velocity.z)])

	var pips_block: RacketContact.Outcome = RacketContact.resolve(
		Vector3(0.0, -0.4, 10.0),
		in_topspin,
		RacketStrike.from_rubber(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -1.0), Vector3.ZERO, pips)
	)
	var inv_block: RacketContact.Outcome = RacketContact.resolve(
		Vector3(0.0, -0.4, 10.0),
		in_topspin,
		RacketStrike.from_rubber(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -1.0), Vector3.ZERO, all_round)
	)
	var pips_out_top: float = TableSpec.topspin_along_travel(pips_block.spin, -1.0)
	var inv_out_top: float = TableSpec.topspin_along_travel(inv_block.spin, -1.0)
	_assert_true(pips_out_top < -200.0,
		"Long pips must emergently return heavy incoming topspin as heavy backspin (out_top=%.1f)" % pips_out_top)
	_assert_true(pips_out_top < inv_out_top - 100.0,
		"Long pips block must preserve far more reversed backspin than inverted rubber (pips=%.1f, inv=%.1f)" % [pips_out_top, inv_out_top])

	var in_side: Vector3 = TableSpec.spin_for_travel_direction(0.0, 280.0, 1.0)
	var pips_side: RacketContact.Outcome = RacketContact.resolve(
		v_in, in_side, RacketStrike.from_rubber(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -6.0), Vector3.ZERO, pips)
	)
	var inv_side: RacketContact.Outcome = RacketContact.resolve(
		v_in, in_side, RacketStrike.from_rubber(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -6.0), Vector3.ZERO, all_round)
	)
	_assert_true(absf(pips_side.velocity.x) < absf(inv_side.velocity.x) * 0.55,
		"Low-friction long pips must deflect far less laterally from incoming sidespin (pips_vx=%.2f, inv_vx=%.2f)" % [pips_side.velocity.x, inv_side.velocity.x])
	return true


func _test_stroke_profile_kinematics_and_errors() -> bool:
	var push_p: StrokeProfile = StrokeProfile.for_kind(StrokeProfile.StrokeKind.PUSH)
	var chop_p: StrokeProfile = StrokeProfile.for_kind(StrokeProfile.StrokeKind.CHOP)
	var drive_p: StrokeProfile = StrokeProfile.for_kind(StrokeProfile.StrokeKind.DRIVE)
	var smash_p: StrokeProfile = StrokeProfile.for_kind(StrokeProfile.StrokeKind.SMASH)

	_assert_true(push_p.min_swing_speed >= 1.8 and push_p.max_swing_speed <= 4.5,
		"Push swing speed range must match real 2-4 m/s")
	_assert_true(chop_p.min_swing_speed >= 4.5 and chop_p.max_swing_speed <= 10.5,
		"Chop swing speed range must match real 5-10 m/s")
	_assert_true(drive_p.min_swing_speed >= 9.5 and drive_p.max_swing_speed <= 23.0,
		"Drive swing speed range must match real 10-22 m/s")
	_assert_true(smash_p.min_swing_speed >= 13.5 and smash_p.max_swing_speed <= 27.0,
		"Smash swing speed range must match real 14-26 m/s")

	_assert_true(drive_p.nominal_pitch_deg(1.0) < drive_p.nominal_pitch_deg(0.0) - 8.0,
		"Topspin input must close face pitch (more negative)")
	_assert_true(chop_p.nominal_pitch_deg(-1.0) > chop_p.nominal_pitch_deg(0.0) + 6.0,
		"Backspin input must open face pitch (more positive)")

	var late_err: Vector2 = drive_p.compute_timing_face_error_deg(0.24, 0.14)
	var early_err: Vector2 = drive_p.compute_timing_face_error_deg(-0.24, 0.14)
	var clean_err: Vector2 = drive_p.compute_timing_face_error_deg(0.10, 0.14)
	_assert_true(clean_err == Vector2.ZERO, "Timing inside clean window must add zero face error")
	_assert_true(late_err.y > 3.0 and late_err.x > 2.0,
		"Late timing must open face pitch (+y) and pull wide (+x), got %s" % str(late_err))
	_assert_true(early_err.y < -3.0 and early_err.x < -2.0,
		"Early timing must close face pitch (-y) and pull across (-x), got %s" % str(early_err))

	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.20, 0.96, 1.15)
	req.target_xz = Vector2(-0.40, -1.05)
	req.mode = TableSpec.ShotMode.DRIVE
	req.topspin_input = 0.80
	req.stroke_speed = 0.65
	req.balance = 0.25

	var noise_a: Vector2 = StrokeProfile.compute_balance_face_noise_deg(req)
	var noise_b: Vector2 = StrokeProfile.compute_balance_face_noise_deg(req)
	_assert_true(noise_a == noise_b and noise_a.y > 5.0 and absf(noise_a.x) > 4.0,
		"Low balance must produce deterministic upward and lateral face noise, got %s" % str(noise_a))

	req.balance = 1.0
	var base_strike: RacketStrike = drive_p.build_strike(req, drive_p.nominal_pitch_deg(req.topspin_input))
	req.in_sweet_spot = true
	var sweet_strike: RacketStrike = drive_p.build_strike(req, drive_p.nominal_pitch_deg(req.topspin_input))
	_assert_true(sweet_strike.restitution > base_strike.restitution + 0.03,
		"Sweet spot must raise effective restitution e")
	_assert_true(base_strike.face_normal.z < -0.5 and base_strike.face_normal.x < -0.1,
		"Face normal must point outward toward opponent and aim target x (-0.40), got %s" % str(base_strike.face_normal))

	req.ball_speed_mult = 0.60
	var slow_mult_strike: RacketStrike = drive_p.build_strike(req, drive_p.nominal_pitch_deg(req.topspin_input))
	req.ball_speed_mult = 1.25
	var fast_mult_strike: RacketStrike = drive_p.build_strike(req, drive_p.nominal_pitch_deg(req.topspin_input))
	_assert_true(fast_mult_strike.racket_velocity.length() > slow_mult_strike.racket_velocity.length() * 1.9,
		"ball_speed_mult must scale racket swing speed directly")
	return true


func _test_spin_coupled_bounce_friction() -> bool:
	var pos: Vector3 = Vector3(0.0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.02, -0.5)
	var vel: Vector3 = Vector3(0.0, -3.5, -8.0)

	var top_res: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(-420.0, 0.0, 0.0)))
	var flat_res: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))
	var back_res: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(420.0, 0.0, 0.0)))

	var top_vz: float = absf((top_res["final_state"] as BallState).velocity.z)
	var flat_vz: float = absf((flat_res["final_state"] as BallState).velocity.z)
	var back_vz: float = absf((back_res["final_state"] as BallState).velocity.z)

	_assert_true(top_vz > flat_vz + 0.35, "Topspin should exit bounce faster forward than zero spin (top=%.3f, flat=%.3f)" % [top_vz, flat_vz])
	_assert_true(flat_vz > back_vz + 0.35, "Backspin should check/slow on bounce relative to zero spin (flat=%.3f, back=%.3f)" % [flat_vz, back_vz])
	return true


func _test_swept_table_bounce_35ms_and_floor() -> bool:
	var fast_state: BallState = _make_ball(Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.08, -0.40), Vector3(0.0, -28.0, -21.0))
	var saw_table_surface: bool = false
	for _i: int in range(6):
		var step_res: StepResult = BallPhysics.step(fast_state, TableSpec.FIXED_DT)
		fast_state = step_res.state
		_assert_true(fast_state.position.y >= TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS - 1e-4,
			"High-speed ball tunneled below table surface (y=%.5f)" % fast_state.position.y)
		for ev: CollisionEvent in step_res.events:
			if ev.contact_type == TableSpec.ContactType.TABLE_SURFACE:
				saw_table_surface = true
		if saw_table_surface:
			break

	_assert_true(saw_table_surface, "35 m/s ball did not emit TABLE_SURFACE")
	_assert_true(fast_state.velocity.y > 0.0, "Ball should rebound upward after table bounce")
	_assert_true(fast_state.bounces_opponent_side == 1, "Expected bounces_opponent_side == 1, got %d" % fast_state.bounces_opponent_side)

	var floor_ball: BallState = _make_ball(Vector3(0.0, 0.25, -2.0), Vector3(0.0, -4.0, -1.0))
	var floor_sample: Dictionary = BallPhysics.simulate_until_first_bounce(floor_ball)
	var floor_final: BallState = floor_sample["final_state"]
	var saw_floor: bool = false
	for ev: CollisionEvent in floor_sample["events"]:
		if ev.contact_type == TableSpec.ContactType.FLOOR:
			saw_floor = true
	_assert_true(saw_floor, "Ball dropping past table should emit FLOOR event")
	_assert_true(not floor_final.is_live, "Floor contact should mark ball is_live = false")
	_assert_true(floor_final.velocity.y > 0.0, "Floor contact should bounce ball upward")
	return true


func _test_net_mesh_and_net_cord() -> bool:
	var low_ball: BallState = _make_ball(Vector3(0.0, 0.84, 0.25), Vector3(0.0, 0.0, -10.0))
	var low_events: Array[CollisionEvent] = []
	for _i: int in range(25):
		var res: StepResult = BallPhysics.step(low_ball, TableSpec.FIXED_DT)
		low_ball = res.state
		low_events.append_array(res.events)
		if low_ball.touched_net:
			break

	var saw_mesh: bool = false
	for ev: CollisionEvent in low_events:
		if ev.contact_type == TableSpec.ContactType.NET_MESH:
			saw_mesh = true
	_assert_true(saw_mesh, "Low shot into net should emit NET_MESH")
	_assert_true(low_ball.touched_net, "Low shot into net should set touched_net = true")
	_assert_true(low_ball.position.z > 0.0 and low_ball.velocity.z > 0.0, "Net mesh should stop and rebound low shot on striker side")

	var cord_ball: BallState = _make_ball(Vector3(0.0, 0.928, 0.20), Vector3(0.0, 0.0, -10.0))
	var pre_vz: float = cord_ball.velocity.z
	var cord_events: Array[CollisionEvent] = []
	for _i: int in range(25):
		var res: StepResult = BallPhysics.step(cord_ball, TableSpec.FIXED_DT)
		cord_ball = res.state
		cord_events.append_array(res.events)
		if cord_ball.touched_net:
			break

	var saw_cord: bool = false
	for ev: CollisionEvent in cord_events:
		if ev.contact_type == TableSpec.ContactType.NET_CORD:
			saw_cord = true
	_assert_true(saw_cord, "Grazing shot at net top should emit NET_CORD")
	_assert_true(cord_ball.touched_net, "Net cord graze should set touched_net = true")
	_assert_true(absf(cord_ball.velocity.z) < absf(pre_vz) * 0.85, "Net cord graze should slow forward velocity")
	_assert_true(cord_ball.velocity.y > 0.2, "Upper net cord graze should deflect upward")
	return true


func _test_shot_solver_assist_on_vs_off_height_and_determinism() -> bool:
	var low_off: ShotRequest = ShotRequest.new()
	low_off.striker = TableSpec.CourtSide.PLAYER
	low_off.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.08, 1.95)
	low_off.incoming_velocity = Vector3(0.0, -1.35, 6.2)
	low_off.incoming_spin = TableSpec.spin_for_travel_direction(120.0, 0.0, 1.0)
	low_off.target_xz = Vector2(0.0, -1.05)
	low_off.mode = TableSpec.ShotMode.DRIVE
	low_off.topspin_input = 0.85
	low_off.stroke_speed = 0.55
	low_off.auto_racket_angle = false

	var apex_off: ShotRequest = ShotRequest.new()
	apex_off.striker = low_off.striker
	apex_off.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.24, 1.25)
	apex_off.incoming_velocity = Vector3(0.0, 0.0, 7.0)
	apex_off.incoming_spin = low_off.incoming_spin
	apex_off.target_xz = low_off.target_xz
	apex_off.mode = low_off.mode
	apex_off.topspin_input = low_off.topspin_input
	apex_off.stroke_speed = low_off.stroke_speed
	apex_off.auto_racket_angle = false

	var high_off: ShotRequest = ShotRequest.new()
	high_off.striker = low_off.striker
	high_off.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.48, 1.05)
	high_off.incoming_velocity = Vector3(0.0, 0.2, 7.0)
	high_off.incoming_spin = low_off.incoming_spin
	high_off.target_xz = low_off.target_xz
	high_off.mode = low_off.mode
	high_off.topspin_input = low_off.topspin_input
	high_off.stroke_speed = low_off.stroke_speed
	high_off.auto_racket_angle = false

	var low_on: ShotRequest = ShotRequest.new()
	low_on.striker = low_off.striker
	low_on.contact_position = low_off.contact_position
	low_on.incoming_velocity = low_off.incoming_velocity
	low_on.incoming_spin = low_off.incoming_spin
	low_on.target_xz = low_off.target_xz
	low_on.mode = low_off.mode
	low_on.topspin_input = low_off.topspin_input
	low_on.stroke_speed = low_off.stroke_speed
	low_on.auto_racket_angle = true

	var res_low_off: ShotResult = ShotSolver.solve(low_off)
	var res_apex_off: ShotResult = ShotSolver.solve(apex_off)
	var res_high_off: ShotResult = ShotSolver.solve(high_off)
	var res_low_on: ShotResult = ShotSolver.solve(low_on)
	var res_low_on_repeat: ShotResult = ShotSolver.solve(low_on)

	var fl_low_off: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(low_off.contact_position, res_low_off.launch_velocity, res_low_off.launch_spin))
	var fl_apex_off: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(apex_off.contact_position, res_apex_off.launch_velocity, res_apex_off.launch_spin))
	var fl_high_off: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(high_off.contact_position, res_high_off.launch_velocity, res_high_off.launch_spin))
	var fl_low_on: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(low_on.contact_position, res_low_on.launch_velocity, res_low_on.launch_spin))

	var low_off_missed: bool = bool(fl_low_off["hit_net"]) or not bool(fl_low_off["bounced_on_table"]) or fl_low_off["bounced_side"] != TableSpec.CourtSide.OPPONENT
	_assert_true(low_off_missed,
		"With assist OFF, closed-face drive on low falling ball must hit net or miss opponent table (clr=%.3f, land=%s)" % [float(fl_low_off["net_clearance"]), str(fl_low_off["landing_xz"])])
	_assert_true(not bool(fl_apex_off["hit_net"]) and bool(fl_apex_off["bounced_on_table"]) and fl_apex_off["bounced_side"] == TableSpec.CourtSide.OPPONENT,
		"With assist OFF, same drive at apex must clear net and land on opponent side (clr=%.3f, land=%s)" % [float(fl_apex_off["net_clearance"]), str(fl_apex_off["landing_xz"])])
	var high_depth: float = absf((fl_high_off["table_plane_xz"] as Vector2).y)
	_assert_true(high_depth > TableSpec.HALF_LENGTH,
		"With assist OFF, high-ball drive must sail long past baseline (depth=%.3f)" % high_depth)
	_assert_true(not bool(fl_low_on["hit_net"]) and bool(fl_low_on["bounced_on_table"]) and fl_low_on["bounced_side"] == TableSpec.CourtSide.OPPONENT,
		"With assist ON, same low falling ball must clear net and bounce on opponent side (clr=%.3f, land=%s)" % [float(fl_low_on["net_clearance"]), str(fl_low_on["landing_xz"])])
	_assert_true(res_low_on.applied_face_pitch_deg > res_low_off.applied_face_pitch_deg + 4.0,
		"Assist ON must open face pitch on low ball (on=%.1f, off=%.1f)" % [res_low_on.applied_face_pitch_deg, res_low_off.applied_face_pitch_deg])
	_assert_true(res_low_on.assist_used and not res_low_off.assist_used, "assist_used must reflect auto_racket_angle setting")
	_assert_true(absf(res_low_on.face_normal.length() - 1.0) < 1e-4 and res_low_on.face_normal.z < -0.3,
		"Player face_normal must be unit vector pointing toward opponent (-Z)")
	_assert_true(res_low_on.contact_point == low_on.contact_position and res_low_on.racket_velocity.length() > 8.0,
		"ShotResult must expose contact_point and physical racket_velocity")
	_assert_true(res_low_on.launch_velocity == res_low_on_repeat.launch_velocity and res_low_on.launch_spin == res_low_on_repeat.launch_spin and res_low_on.face_normal == res_low_on_repeat.face_normal,
		"ShotSolver.solve must be strictly deterministic")

	var opp_req: ShotRequest = ShotRequest.new()
	opp_req.striker = TableSpec.CourtSide.OPPONENT
	opp_req.contact_position = Vector3(-0.10, 0.96, -1.15)
	opp_req.incoming_velocity = Vector3(0.0, -0.2, -8.5)
	opp_req.target_xz = Vector2(0.28, 0.96)
	opp_req.mode = TableSpec.ShotMode.DRIVE
	opp_req.sidespin_input = -0.2
	opp_req.topspin_input = 0.75
	opp_req.stroke_speed = 0.65
	opp_req.balance = 1.0
	opp_req.auto_racket_angle = true
	var opp_res: ShotResult = ShotSolver.solve(opp_req)
	var opp_ball: BallState = _make_ball(opp_req.contact_position, opp_res.launch_velocity, opp_res.launch_spin)
	opp_ball.last_hit_by = TableSpec.CourtSide.OPPONENT
	var opp_flight: Dictionary = BallPhysics.simulate_until_first_bounce(opp_ball)
	_assert_true(opp_flight["bounced_on_table"] and opp_flight["bounced_side"] == TableSpec.CourtSide.PLAYER,
		"Opponent Drive with assist ON must bounce on player side (land=%s)" % str(opp_flight["landing_xz"]))
	_assert_true(opp_res.face_normal.z > 0.3, "Opponent face_normal must point toward player (+Z)")
	return true


func _test_low_chop() -> bool:
	var req := ShotRequest.new()
	req.mode = TableSpec.ShotMode.CHOP
	req.incoming_spin = TableSpec.spin_for_travel_direction(260.0, 0.0, 1.0)
	req.target_xz = Vector2(0.0, -0.95)
	req.stroke_speed = 0.72
	for sample: Vector3 in [Vector3(0.82, 1.85, -1.3), Vector3(0.98, 1.45, 0.0), Vector3(1.18, 1.25, 0.25)]:
		req.contact_position = Vector3(0.0, sample.x, sample.y)
		req.incoming_velocity = Vector3(0.0, sample.z, 9.0)
		req.topspin_input = 0.0
		var neutral := ShotSolver.solve(req)
		req.topspin_input = -1.0
		var cut := ShotSolver.solve(req)
		_assert_true(cut.net_clearance > 0.0 and cut.net_clearance < 0.20,
			"Chop at %.2f m cleared net by %.3f m" % [sample.x, cut.net_clearance])
		_assert_true(absf(cut.expected_landing_xz.y + 0.95) < 0.20,
			"Chop missed depth at %.2f m, landing %s" % [sample.x, cut.expected_landing_xz])
		_assert_true(TableSpec.topspin_along_travel(cut.launch_spin, -1.0) < minf(0.0, TableSpec.topspin_along_travel(neutral.launch_spin, -1.0)) - 20.0,
			"Backspin chord must add cut at %.2f m" % sample.x)
	return true


func _test_chop_against_amplified_topspin() -> bool:
	var target := Vector2(0, -0.95)
	var req := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, Vector2.LEFT, 0.96, target)
	req.racket_spin_impact = 2.0
	req.table_spin_impact = 2.5
	req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(6)
	for height: float in [0.86, 1.04, 1.30, 1.50]:
		req.contact_position = Vector3(0, height, 1.35)
		req.incoming_velocity = Vector3(0, -0.5, 13)
		req.incoming_spin = TableSpec.spin_for_travel_direction(700.0, 0.0, 1.0)
		var shot := ShotSolver.solve(req)
		var ball := _make_ball(req.contact_position, shot.launch_velocity, shot.launch_spin)
		var flight := BallPhysics.simulate_until_first_bounce(ball, 2.5, TableSpec.FIXED_DT, req.table_spin_impact)
		_assert_true(flight["bounced_side"] == TableSpec.CourtSide.OPPONENT and not flight["hit_net"]
			and shot.expected_landing_xz.distance_to(target) < 0.16,
			"Strong incoming topspin should yield a legal chop near the target at %.2f m" % height)
		_assert_true(flight["apex_y"] < maxf(1.05, height) + 0.12,
			"Chop must not balloon above its contact point at %.2f m" % height)
		_assert_true(TableSpec.topspin_along_travel(shot.launch_spin, -1.0) < -300.0,
			"Low chop against topspin should keep strong backspin")
	return true


func _test_held_shot() -> bool:
	for chord: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, 1)]:
		var previous := 0.0
		for charge: float in [0.0, 0.5, 1.0]:
			var req := StrokeGestureSolver.held_shot(TableSpec.Stance.FOREHAND, chord, charge, Vector2(0, -0.95))
			req.contact_position = Vector3(0, 0.98, 1.2)
			req.incoming_velocity = Vector3(0, -0.3, 7)
			req.ball_speed_mult = GameConfig.new().ball_speed_mult_for_request(req)
			var shot := ShotSolver.solve(req)
			var spin := -Vector2(shot.launch_spin.x, shot.launch_spin.y).dot(chord.normalized())
			_assert_true(spin > previous, "Longer hold should increase spin along %s" % chord)
			previous = spin
			if chord == Vector2.LEFT:
				_assert_true(shot.net_clearance > 0 and absf(shot.expected_landing_xz.y + 0.95) < 0.10,
					"Chop charge must preserve depth")
	for aim_depth: float in [0.4, 0.8, 1.18]:
		for charge: float in [0.0, 0.5, 1.0]:
			var req := StrokeGestureSolver.held_shot(TableSpec.Stance.PUSH, Vector2.LEFT, charge, Vector2(0, -aim_depth))
			req.contact_position = Vector3(0, 0.92, 0.95)
			req.incoming_velocity = Vector3(0, -0.35, 5.2)
			req.incoming_spin = TableSpec.spin_for_travel_direction(-180.0, 0.0, 1.0)
			var shot := ShotSolver.solve(req)
			_assert_true(shot.net_clearance > 0 and absf(-shot.expected_landing_xz.y - aim_depth) < 0.12,
				"Push at charge %.1f must land near %.2f m, got %s" % [charge, aim_depth, shot.expected_landing_xz])
	return true


func _test_shot_solver_short_vs_long_push() -> bool:
	var short_req: ShotRequest = ShotRequest.new()
	short_req.striker = TableSpec.CourtSide.PLAYER
	short_req.contact_position = Vector3(0.0, 0.92, 0.95)
	short_req.incoming_velocity = Vector3(0.0, -0.35, 5.2)
	short_req.incoming_spin = TableSpec.spin_for_travel_direction(-180.0, 0.0, 1.0)
	short_req.target_xz = Vector2(0.05, -0.80)
	short_req.mode = TableSpec.ShotMode.PUSH
	short_req.sidespin_input = 0.0
	short_req.topspin_input = -0.6
	short_req.stroke_distance = 0.15
	short_req.stroke_speed = 0.30
	short_req.balance = 1.0

	var long_req: ShotRequest = ShotRequest.new()
	long_req.striker = short_req.striker
	long_req.contact_position = short_req.contact_position
	long_req.incoming_velocity = short_req.incoming_velocity
	long_req.incoming_spin = short_req.incoming_spin
	long_req.target_xz = short_req.target_xz
	long_req.mode = TableSpec.ShotMode.PUSH
	long_req.sidespin_input = short_req.sidespin_input
	long_req.topspin_input = short_req.topspin_input
	long_req.stroke_distance = 0.90
	long_req.stroke_speed = 0.30
	long_req.balance = 1.0

	var heavy_short_req: ShotRequest = ShotRequest.new()
	heavy_short_req.striker = short_req.striker
	heavy_short_req.contact_position = short_req.contact_position
	heavy_short_req.incoming_velocity = short_req.incoming_velocity
	heavy_short_req.incoming_spin = short_req.incoming_spin
	heavy_short_req.target_xz = short_req.target_xz
	heavy_short_req.mode = TableSpec.ShotMode.PUSH
	heavy_short_req.sidespin_input = short_req.sidespin_input
	heavy_short_req.topspin_input = short_req.topspin_input
	heavy_short_req.stroke_distance = 0.15
	heavy_short_req.stroke_speed = 0.95
	heavy_short_req.balance = 1.0

	var short_res: ShotResult = ShotSolver.solve(short_req)
	var long_res: ShotResult = ShotSolver.solve(long_req)
	var heavy_res: ShotResult = ShotSolver.solve(heavy_short_req)

	var short_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(short_req.contact_position, short_res.launch_velocity, short_res.launch_spin))
	var long_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(long_req.contact_position, long_res.launch_velocity, long_res.launch_spin))

	_assert_true(short_flight["bounced_on_table"] and short_flight["bounced_side"] == TableSpec.CourtSide.OPPONENT, "Short Push should land on opponent table")
	_assert_true(long_flight["bounced_on_table"] and long_flight["bounced_side"] == TableSpec.CourtSide.OPPONENT, "Long Push should land on opponent table")

	var short_depth: float = absf((short_flight["landing_xz"] as Vector2).y)
	var long_depth: float = absf((long_flight["landing_xz"] as Vector2).y)
	_assert_true(short_depth + 0.25 < long_depth,
		"Short Push should land noticeably closer to net than Long Push (short=%.3f, long=%.3f)" % [short_depth, long_depth])
	_assert_true(heavy_res.launch_spin.length() > short_res.launch_spin.length() * 1.15,
		"Higher stroke_speed on Push should produce heavier spin (heavy=%.1f, soft=%.1f)" % [heavy_res.launch_spin.length(), short_res.launch_spin.length()])
	return true


func _test_shot_solver_sweet_spot_bonus() -> bool:
	var base_drive: ShotRequest = ShotRequest.new()
	base_drive.contact_position = Vector3(0.10, 0.98, 1.15)
	base_drive.incoming_velocity = Vector3(0.0, -0.2, 8.0)
	base_drive.target_xz = Vector2(0.0, -1.05)
	base_drive.mode = TableSpec.ShotMode.DRIVE
	base_drive.sidespin_input = 0.0
	base_drive.topspin_input = 0.65
	base_drive.stroke_speed = 0.70
	base_drive.balance = 1.0

	var sweet_drive: ShotRequest = ShotRequest.new()
	sweet_drive.contact_position = base_drive.contact_position
	sweet_drive.incoming_velocity = base_drive.incoming_velocity
	sweet_drive.target_xz = base_drive.target_xz
	sweet_drive.mode = TableSpec.ShotMode.DRIVE
	sweet_drive.sidespin_input = base_drive.sidespin_input
	sweet_drive.topspin_input = base_drive.topspin_input
	sweet_drive.stroke_speed = base_drive.stroke_speed
	sweet_drive.balance = 1.0
	sweet_drive.in_sweet_spot = true

	var base_drive_res: ShotResult = ShotSolver.solve(base_drive)
	var sweet_drive_res: ShotResult = ShotSolver.solve(sweet_drive)
	_assert_true(sweet_drive_res.launch_velocity.length() > base_drive_res.launch_velocity.length() + 0.25,
		"Sweet Spot should raise effective restitution and Drive launch speed (sweet=%.2f, base=%.2f)" % [sweet_drive_res.launch_velocity.length(), base_drive_res.launch_velocity.length()])
	_assert_true(sweet_drive_res.quality == TableSpec.ShotQuality.SWEET_SPOT, "Centered Sweet Spot Drive should report SWEET_SPOT quality")

	var base_chop: ShotRequest = ShotRequest.new()
	base_chop.contact_position = Vector3(0.0, 0.92, 1.25)
	base_chop.incoming_velocity = Vector3(0.0, -0.5, 9.5)
	base_chop.incoming_spin = TableSpec.spin_for_travel_direction(220.0, 0.0, 1.0)
	base_chop.target_xz = Vector2(0.0, -0.95)
	base_chop.mode = TableSpec.ShotMode.CHOP
	base_chop.sidespin_input = 0.1
	base_chop.topspin_input = -0.8
	base_chop.stroke_speed = 0.70
	base_chop.balance = 1.0

	var sweet_chop: ShotRequest = ShotRequest.new()
	sweet_chop.contact_position = base_chop.contact_position
	sweet_chop.incoming_velocity = base_chop.incoming_velocity
	sweet_chop.incoming_spin = base_chop.incoming_spin
	sweet_chop.target_xz = base_chop.target_xz
	sweet_chop.mode = TableSpec.ShotMode.CHOP
	sweet_chop.sidespin_input = base_chop.sidespin_input
	sweet_chop.topspin_input = base_chop.topspin_input
	sweet_chop.stroke_speed = base_chop.stroke_speed
	sweet_chop.balance = 1.0
	sweet_chop.in_sweet_spot = true

	var base_chop_res: ShotResult = ShotSolver.solve(base_chop)
	var sweet_chop_res: ShotResult = ShotSolver.solve(sweet_chop)
	_assert_true(sweet_chop_res.launch_spin.length() > base_chop_res.launch_spin.length() + 5.0,
		"Sweet Spot should raise Chop spin via tangential restitution (sweet=%.1f, base=%.1f)" % [sweet_chop_res.launch_spin.length(), base_chop_res.launch_spin.length()])

	base_drive.timing_error = 0.18
	sweet_drive.timing_error = 0.18
	var late_base: ShotResult = ShotSolver.solve(base_drive)
	var clean_sweet: ShotResult = ShotSolver.solve(sweet_drive)
	_assert_true(late_base.quality == TableSpec.ShotQuality.LATE, "Normal Drive at timing_error=0.18 should be LATE")
	_assert_true(clean_sweet.quality == TableSpec.ShotQuality.CLEAN or clean_sweet.quality == TableSpec.ShotQuality.SWEET_SPOT,
		"Sweet Spot Drive at timing_error=0.18 should stay CLEAN/SWEET_SPOT")

	sweet_drive.timing_error = 0.10
	var sweet_wide: ShotResult = ShotSolver.solve(sweet_drive)
	_assert_true(sweet_wide.quality == TableSpec.ShotQuality.SWEET_SPOT,
		"Sweet Spot Drive at timing_error=0.10 should stay SWEET_SPOT")
	return true


func _test_shot_solver_ball_speed_mult_scaling() -> bool:
	var calm_top_req: ShotRequest = ShotRequest.new()
	calm_top_req.contact_position = Vector3(0.0, 0.98, 1.15)
	calm_top_req.incoming_velocity = Vector3(0.0, -0.2, 7.0)
	calm_top_req.target_xz = Vector2(0.0, -1.15)
	calm_top_req.mode = TableSpec.ShotMode.DRIVE
	calm_top_req.topspin_input = 0.90
	calm_top_req.stroke_speed = 0.72
	calm_top_req.in_sweet_spot = true
	calm_top_req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(4)

	var fast_top_req: ShotRequest = ShotRequest.new()
	fast_top_req.contact_position = calm_top_req.contact_position
	fast_top_req.incoming_velocity = calm_top_req.incoming_velocity
	fast_top_req.target_xz = calm_top_req.target_xz
	fast_top_req.mode = calm_top_req.mode
	fast_top_req.topspin_input = calm_top_req.topspin_input
	fast_top_req.stroke_speed = calm_top_req.stroke_speed
	fast_top_req.in_sweet_spot = true
	fast_top_req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(10)

	var slow_top_req: ShotRequest = ShotRequest.new()
	slow_top_req.contact_position = calm_top_req.contact_position
	slow_top_req.incoming_velocity = calm_top_req.incoming_velocity
	slow_top_req.target_xz = calm_top_req.target_xz
	slow_top_req.mode = calm_top_req.mode
	slow_top_req.topspin_input = calm_top_req.topspin_input
	slow_top_req.stroke_speed = calm_top_req.stroke_speed
	slow_top_req.in_sweet_spot = true
	slow_top_req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(1)

	var slow_res: ShotResult = ShotSolver.solve(slow_top_req)
	var calm_res: ShotResult = ShotSolver.solve(calm_top_req)
	var fast_res: ShotResult = ShotSolver.solve(fast_top_req)

	_assert_true(slow_res.launch_velocity.length() < calm_res.launch_velocity.length() - 1.0,
		"Level 1 topspin must launch slower than Level 4 (slow=%.2f, calm=%.2f)" % [slow_res.launch_velocity.length(), calm_res.launch_velocity.length()])
	_assert_true(calm_res.launch_velocity.length() < fast_res.launch_velocity.length() - 2.0,
		"Level 4 topspin must launch noticeably slower than Level 10 (calm=%.2f, fast=%.2f)" % [calm_res.launch_velocity.length(), fast_res.launch_velocity.length()])

	for label_req: Dictionary in [
		{"name": "slow_top", "req": slow_top_req, "res": slow_res},
		{"name": "calm_top", "req": calm_top_req, "res": calm_res},
		{"name": "fast_top", "req": fast_top_req, "res": fast_res},
	]:
		var r_req: ShotRequest = label_req["req"] as ShotRequest
		var r_res: ShotResult = label_req["res"] as ShotResult
		var fl: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(r_req.contact_position, r_res.launch_velocity, r_res.launch_spin), 2.5, TableSpec.FIXED_DT)
		_assert_true(fl["bounced_on_table"] and not fl["hit_net"] and fl["bounced_side"] == TableSpec.CourtSide.OPPONENT,
			"%s must clear net and land on opponent table (bounced=%s, hit_net=%s, land=%s)" % [label_req["name"], str(fl["bounced_on_table"]), str(fl["hit_net"]), str(fl["landing_xz"])])

	var overswing_req: ShotRequest = ShotRequest.new()
	overswing_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.14, 1.15)
	overswing_req.incoming_velocity = Vector3(0.0, 0.0, 12.0)
	overswing_req.target_xz = Vector2(0.0, -1.00)
	overswing_req.mode = TableSpec.ShotMode.FLAT_HIT
	overswing_req.stroke_speed = 1.45
	overswing_req.ball_speed_mult = 1.35
	overswing_req.auto_racket_angle = true
	var over_res: ShotResult = ShotSolver.solve(overswing_req)
	var over_fl: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(overswing_req.contact_position, over_res.launch_velocity, over_res.launch_spin))
	var over_missed: bool = bool(over_fl["hit_net"]) or not bool(over_fl["bounced_on_table"])
	_assert_true(over_missed,
		"Overswinging flat shot from net height must still miss even with assist ON (hit_net=%s, land=%s)" % [str(over_fl["hit_net"]), str(over_fl["landing_xz"])])

	var slow_serve_req: ShotRequest = ShotRequest.new()
	slow_serve_req.striker = TableSpec.CourtSide.PLAYER
	slow_serve_req.contact_position = Vector3(0.24, TableSpec.TABLE_HEIGHT + 0.24, 1.48)
	slow_serve_req.target_xz = Vector2(-0.26, -0.78)
	slow_serve_req.mode = TableSpec.ShotMode.DRIVE
	slow_serve_req.topspin_input = 0.25
	slow_serve_req.sidespin_input = 0.85
	slow_serve_req.stroke_speed = 0.82
	slow_serve_req.stroke_distance = 0.45
	slow_serve_req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(1)

	var fast_serve_req: ShotRequest = ShotRequest.new()
	fast_serve_req.striker = slow_serve_req.striker
	fast_serve_req.contact_position = slow_serve_req.contact_position
	fast_serve_req.target_xz = slow_serve_req.target_xz
	fast_serve_req.mode = slow_serve_req.mode
	fast_serve_req.topspin_input = slow_serve_req.topspin_input
	fast_serve_req.sidespin_input = slow_serve_req.sidespin_input
	fast_serve_req.stroke_speed = slow_serve_req.stroke_speed
	fast_serve_req.stroke_distance = slow_serve_req.stroke_distance
	fast_serve_req.ball_speed_mult = GameConfig.shot_speed_scale_for_level(10)

	var slow_srv: ShotResult = ShotSolver.solve_serve(slow_serve_req)
	var fast_srv: ShotResult = ShotSolver.solve_serve(fast_serve_req)
	var slow_b: BallState = _make_ball(slow_serve_req.contact_position, slow_srv.launch_velocity, slow_srv.launch_spin)
	slow_b.is_serve = true
	var fast_b: BallState = _make_ball(fast_serve_req.contact_position, fast_srv.launch_velocity, fast_srv.launch_spin)
	fast_b.is_serve = true
	var slow_traj: Dictionary = BallPhysics.simulate_serve_trajectory(slow_b, 2.6, TableSpec.FIXED_DT)
	var fast_traj: Dictionary = BallPhysics.simulate_serve_trajectory(fast_b, 2.6, TableSpec.FIXED_DT)

	_assert_true(slow_traj["own_bounces"] == 1 and slow_traj["receiver_bounced"] and not slow_traj["hit_net"],
		"Slow Level 1 serve must remain legally valid (own=%d, recv=%s, net=%s)" % [slow_traj["own_bounces"], str(slow_traj["receiver_bounced"]), str(slow_traj["hit_net"])])
	_assert_true(fast_traj["own_bounces"] == 1 and fast_traj["receiver_bounced"] and not fast_traj["hit_net"],
		"Fast Level 10 serve must remain legally valid (own=%d, recv=%s, net=%s)" % [fast_traj["own_bounces"], str(fast_traj["receiver_bounced"]), str(fast_traj["hit_net"])])
	_assert_true(float(slow_traj["flight_time"]) > float(fast_traj["flight_time"]) + 0.05,
		"Slow Level 1 serve must take longer to cross table than Level 10 serve (slow=%.3fs, fast=%.3fs)" % [float(slow_traj["flight_time"]), float(fast_traj["flight_time"])])
	return true


func _test_shot_solver_error_physics_and_smash() -> bool:
	var balanced_req: ShotRequest = ShotRequest.new()
	balanced_req.contact_position = Vector3(0.20, 0.94, 1.15)
	balanced_req.incoming_velocity = Vector3(0.0, -0.2, 7.5)
	balanced_req.target_xz = Vector2(0.0, -1.00)
	balanced_req.mode = TableSpec.ShotMode.DRIVE
	balanced_req.sidespin_input = 0.0
	balanced_req.topspin_input = 0.65
	balanced_req.stroke_speed = 0.65
	balanced_req.balance = 1.0

	var off_balance_req: ShotRequest = ShotRequest.new()
	off_balance_req.contact_position = balanced_req.contact_position
	off_balance_req.incoming_velocity = balanced_req.incoming_velocity
	off_balance_req.target_xz = balanced_req.target_xz
	off_balance_req.mode = balanced_req.mode
	off_balance_req.sidespin_input = balanced_req.sidespin_input
	off_balance_req.topspin_input = balanced_req.topspin_input
	off_balance_req.stroke_speed = balanced_req.stroke_speed
	off_balance_req.balance = 0.20

	var bal_res: ShotResult = ShotSolver.solve(balanced_req)
	var off_res: ShotResult = ShotSolver.solve(off_balance_req)
	var bal_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(balanced_req.contact_position, bal_res.launch_velocity, bal_res.launch_spin))
	var off_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(off_balance_req.contact_position, off_res.launch_velocity, off_res.launch_spin))

	_assert_true(off_res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP, "Low balance should classify as OFF_BALANCE_POPUP")
	_assert_true(off_flight["apex_y"] > bal_flight["apex_y"] + 0.10,
		"Low balance should open racket face and cause higher pop-up apex (off=%.3f, bal=%.3f)" % [off_flight["apex_y"], bal_flight["apex_y"]])
	var bal_err: float = (bal_flight["landing_xz"] as Vector2).distance_to(balanced_req.target_xz)
	var off_err: float = (off_flight["landing_xz"] as Vector2).distance_to(off_balance_req.target_xz)
	_assert_true(off_err > bal_err + 0.18, "Low balance should degrade accuracy (off_err=%.3f, bal_err=%.3f)" % [off_err, bal_err])

	var early_req: ShotRequest = ShotRequest.new()
	early_req.contact_position = balanced_req.contact_position
	early_req.incoming_velocity = balanced_req.incoming_velocity
	early_req.target_xz = balanced_req.target_xz
	early_req.mode = balanced_req.mode
	early_req.topspin_input = balanced_req.topspin_input
	early_req.stroke_speed = balanced_req.stroke_speed
	early_req.timing_error = -0.28
	var late_req: ShotRequest = ShotRequest.new()
	late_req.contact_position = balanced_req.contact_position
	late_req.incoming_velocity = balanced_req.incoming_velocity
	late_req.target_xz = balanced_req.target_xz
	late_req.mode = balanced_req.mode
	late_req.topspin_input = balanced_req.topspin_input
	late_req.stroke_speed = balanced_req.stroke_speed
	late_req.timing_error = 0.28

	var early_res: ShotResult = ShotSolver.solve(early_req)
	var late_res: ShotResult = ShotSolver.solve(late_req)
	_assert_true(early_res.applied_face_pitch_deg < bal_res.applied_face_pitch_deg - 4.0,
		"Early timing must close face pitch (early=%.1f, clean=%.1f)" % [early_res.applied_face_pitch_deg, bal_res.applied_face_pitch_deg])
	_assert_true(late_res.applied_face_pitch_deg > bal_res.applied_face_pitch_deg + 4.0,
		"Late timing must open face pitch (late=%.1f, clean=%.1f)" % [late_res.applied_face_pitch_deg, bal_res.applied_face_pitch_deg])

	var flat_no_spin: ShotRequest = ShotRequest.new()
	flat_no_spin.striker = TableSpec.CourtSide.PLAYER
	flat_no_spin.contact_position = Vector3(0.0, 0.96, 1.10)
	flat_no_spin.incoming_velocity = Vector3(0.0, -0.4, 8.0)
	flat_no_spin.incoming_spin = Vector3.ZERO
	flat_no_spin.target_xz = Vector2(0.0, -1.00)
	flat_no_spin.mode = TableSpec.ShotMode.FLAT_HIT
	flat_no_spin.stroke_speed = 0.55
	flat_no_spin.auto_racket_angle = false

	var flat_vs_back: ShotRequest = ShotRequest.new()
	flat_vs_back.striker = flat_no_spin.striker
	flat_vs_back.contact_position = flat_no_spin.contact_position
	flat_vs_back.incoming_velocity = flat_no_spin.incoming_velocity
	flat_vs_back.incoming_spin = TableSpec.spin_for_travel_direction(-300.0, 0.0, 1.0)
	flat_vs_back.target_xz = flat_no_spin.target_xz
	flat_vs_back.mode = TableSpec.ShotMode.FLAT_HIT
	flat_vs_back.stroke_speed = flat_no_spin.stroke_speed
	flat_vs_back.auto_racket_angle = false

	var countered_req: ShotRequest = ShotRequest.new()
	countered_req.striker = flat_vs_back.striker
	countered_req.contact_position = flat_vs_back.contact_position
	countered_req.incoming_velocity = flat_vs_back.incoming_velocity
	countered_req.incoming_spin = flat_vs_back.incoming_spin
	countered_req.target_xz = flat_vs_back.target_xz
	countered_req.mode = TableSpec.ShotMode.DRIVE
	countered_req.topspin_input = 0.90
	countered_req.stroke_speed = 0.68
	countered_req.auto_racket_angle = true

	var flat_dead_res: ShotResult = ShotSolver.solve(flat_no_spin)
	var flat_back_res: ShotResult = ShotSolver.solve(flat_vs_back)
	var countered_res: ShotResult = ShotSolver.solve(countered_req)
	var flat_back_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(flat_vs_back.contact_position, flat_back_res.launch_velocity, flat_back_res.launch_spin))
	var countered_flight: Dictionary = BallPhysics.simulate_until_first_bounce(_make_ball(countered_req.contact_position, countered_res.launch_velocity, countered_res.launch_spin))

	_assert_true(flat_back_res.quality == TableSpec.ShotQuality.SPIN_MISMATCH, "Uncountered heavy backspin into flat face must classify as SPIN_MISMATCH")
	_assert_true(flat_back_res.launch_velocity.y < flat_dead_res.launch_velocity.y - 1.5,
		"Incoming backspin into flat face must drop ball vertically vs zero spin (back_vy=%.2f, dead_vy=%.2f)" % [flat_back_res.launch_velocity.y, flat_dead_res.launch_velocity.y])
	_assert_true(flat_back_flight["net_clearance"] < countered_flight["net_clearance"] - 0.08,
		"Uncountered backspin must pull shot lower toward net (mismatch=%.4f, countered=%.4f)" % [flat_back_flight["net_clearance"], countered_flight["net_clearance"]])
	_assert_true(countered_res.quality == TableSpec.ShotQuality.CLEAN and not countered_flight["hit_net"],
		"Heavy topspin Drive must counter incoming backspin cleanly")

	var smash_req: ShotRequest = ShotRequest.new()
	smash_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.42, 0.95)
	smash_req.incoming_velocity = Vector3(0.0, -0.3, 6.0)
	smash_req.target_xz = Vector2(0.15, -1.05)
	smash_req.mode = TableSpec.ShotMode.FLAT_HIT
	smash_req.sidespin_input = 0.0
	smash_req.topspin_input = 0.0
	smash_req.stroke_speed = 0.85
	smash_req.balance = 1.0

	var low_flat_req: ShotRequest = ShotRequest.new()
	low_flat_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.16, 1.05)
	low_flat_req.incoming_velocity = Vector3(0.0, -0.3, 6.0)
	low_flat_req.target_xz = Vector2(0.15, -0.95)
	low_flat_req.mode = TableSpec.ShotMode.FLAT_HIT
	low_flat_req.sidespin_input = 0.0
	low_flat_req.topspin_input = 0.0
	low_flat_req.stroke_speed = 0.85
	low_flat_req.balance = 1.0

	var smash_res: ShotResult = ShotSolver.solve(smash_req)
	var low_flat_res: ShotResult = ShotSolver.solve(low_flat_req)
	_assert_true(smash_res.is_smash, "High-ball FLAT_HIT should set is_smash = true")
	_assert_true(not low_flat_res.is_smash, "Low-ball FLAT_HIT should keep is_smash = false")
	_assert_true(smash_res.launch_spin.length() < 120.0, "FLAT_HIT Smash should have relatively low spin (got %.2f)" % smash_res.launch_spin.length())
	_assert_true(smash_res.launch_velocity.length() > low_flat_res.launch_velocity.length() + 4.0,
		"Smash should launch faster than standard low FLAT_HIT (smash=%.2f, low=%.2f)" % [smash_res.launch_velocity.length(), low_flat_res.launch_velocity.length()])
	return true


func _test_plastic_bounces() -> bool:
	# Inaba et al. (2017), Fig. 3. Input speeds, spin in rps, predicted output speeds in km/h.
	for case in [[21, 8, -60, 16.3, 7.7], [77, 28, 60, 61.2, 23.5], [42, 24, 100, 43.4, 20.7], [42, 24, 170, 51.9, 20.7]]:
		var ball := _make_ball(Vector3(0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS, -0.5),
			Vector3(0, -case[1], -case[0]) / 3.6, TableSpec.spin_for_travel_direction(case[2] * TAU, 0, -1))
		var out := BallPhysics.step(ball).events[0].table_velocity_out * 3.6
		_assert_true(absf(-out.z - case[3]) < 0.65 and absf(out.y - case[4]) < 0.35,
			"Unexpected rebound for %s, got %s km/h" % [case, out])
	return true


func _test_lift_valley() -> bool:
	var velocity := Vector3(0, 0, -33.75)
	var omega := velocity.length() / TableSpec.BALL_RADIUS
	var mid := BallPhysics.aerodynamic_acceleration(velocity, Vector3(0.5 * omega, 0, 0))
	for ratio: float in [0.3, 0.7]:
		var other := BallPhysics.aerodynamic_acceleration(velocity, Vector3(ratio * omega, 0, 0))
		_assert_true(mid.y > 0 and mid.y < 0.15 * other.y, "Fast ball lift must dip around SP 0.5")
	return true


func _test_preparation() -> bool:
	var req := ShotRequest.new()
	req.incoming_velocity = Vector3(0, 0, 7)
	req.incoming_spin = TableSpec.spin_for_travel_direction(240, 0, 1)
	req.contact_position = Vector3(0, 0.98, 1.2)
	req.topspin_input = 0.9
	req.stroke_speed = 0.55
	req.timing_error = 0.18
	var rushed := ShotSolver.solve(req)
	req.preparation = 1.0
	var ready := ShotSolver.solve(req)
	_assert_true(rushed.quality == TableSpec.ShotQuality.LATE and ready.quality == TableSpec.ShotQuality.CLEAN,
		"Preparing a matching topspin stroke should widen the timing window")
	req.incoming_spin = -req.incoming_spin
	_assert_true(ShotSolver.solve(req).quality == TableSpec.ShotQuality.LATE, "Different spin should retain its timing requirement")
	req.incoming_spin = -req.incoming_spin
	req.timing_error = 0.0
	var prepared := ShotSolver.solve(req)
	req.preparation = 0.0
	var quick := ShotSolver.solve(req)
	_assert_true(prepared.launch_spin.length() > quick.launch_spin.length() and prepared.launch_velocity.length() > quick.launch_velocity.length(),
		"At equal clean timing, preparation should add drive spin and pace")
	return true


func _test_moderate_spin_table_kick() -> bool:
	for direction: float in [-1.0, 1.0]:
		for rate: float in [-200.0, 0.0, 200.0]:
			var ball := _make_ball(Vector3(0, 0.781, 0.5 * direction), Vector3(0, -2.5, 8 * direction),
				TableSpec.spin_for_travel_direction(rate, 0, direction))
			var step := BallPhysics.step(ball)
			var kick := BallPhysics.table_spin_kick(step.events[0])
			if rate == 0.0:
				_assert_true(kick.is_zero_approx(), "Normal table friction must not register as a spin kick")
			else:
				_assert_true(kick.z * direction * signf(rate) > 0.35, "Moderate spin must visibly affect pace on either half")
				_assert_true(kick.y * signf(rate) < 0.0, "Topspin should skid lower and backspin bounce higher")
	return true


func _test_assisted_block_vs_brush() -> bool:
	var req := ShotRequest.new()
	req.mode = TableSpec.ShotMode.FLAT_HIT
	req.contact_position = Vector3(0, 0.98, 1.2)
	req.incoming_velocity = Vector3(0, -0.3, 7)
	req.target_xz = Vector2(0, -0.95)
	var dead := ShotSolver.solve(req)
	_assert_true(dead.net_clearance > 0 and -dead.expected_landing_xz.y > 0.0 and -dead.expected_landing_xz.y < TableSpec.HALF_LENGTH,
		"A compact flat counter should land against a dead ball")
	for rate: float in [-250.0, 250.0]:
		req.incoming_spin = TableSpec.spin_for_travel_direction(rate, 0, 1)
		req.mode = TableSpec.ShotMode.FLAT_HIT
		req.topspin_input = 0
		var block := ShotSolver.solve(req)
		_assert_true((block.launch_velocity.y - dead.launch_velocity.y) * signf(rate) > 0.4,
			"Auto pitch must still let incoming spin lift or drop a block")
		req.mode = TableSpec.ShotMode.DRIVE
		req.topspin_input = 0.9
		var drive := ShotSolver.solve(req)
		_assert_true(drive.net_clearance > 0 and -drive.expected_landing_xz.y > 0.0 and -drive.expected_landing_xz.y < TableSpec.HALF_LENGTH,
			"An active topspin brush should handle the same incoming spin")
	return true


func _test_fast_topspin_vs_flat_vs_backspin_bounce() -> bool:
	var pos: Vector3 = Vector3(0.0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.02, -0.5)
	var vel: Vector3 = Vector3(0.0, -3.8, -12.0)

	var top_state: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(-420.0, 0.0, 0.0)))["final_state"]
	var flat_state: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))["final_state"]
	var back_state: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3(420.0, 0.0, 0.0)))["final_state"]

	_assert_true(absf(top_state.velocity.z) > absf(flat_state.velocity.z) + 0.6,
		"Fast 12 m/s topspin must exit table faster forward than flat (top=%.3f, flat=%.3f)" % [absf(top_state.velocity.z), absf(flat_state.velocity.z)])
	_assert_true(absf(flat_state.velocity.z) > absf(back_state.velocity.z) + 0.15,
		"Fast backspin must slow more than flat on bounce (flat=%.3f, back=%.3f)" % [absf(flat_state.velocity.z), absf(back_state.velocity.z)])
	_assert_true(top_state.velocity.y < back_state.velocity.y - 0.12,
		"Topspin must skid lower vertically than backspin on bounce (top_vy=%.3f, back_vy=%.3f)" % [top_state.velocity.y, back_state.velocity.y])
	return true


func _test_corkscrew_sidespin_table_bounce_kick() -> bool:
	var pos: Vector3 = Vector3(0.0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.02, -0.6)
	var vel: Vector3 = Vector3(0.0, -3.6, -8.5)
	var right_hook: Vector3 = TableSpec.spin_for_travel_direction(180.0, 220.0, -1.0, 140.0)
	var left_hook: Vector3 = TableSpec.spin_for_travel_direction(180.0, -220.0, -1.0, -140.0)

	var right_post: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, right_hook))["final_state"]
	var left_post: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, left_hook))["final_state"]
	var flat_post: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))["final_state"]

	_assert_true(right_post.velocity.x > flat_post.velocity.x + 0.7,
		"Right corkscrew sidespin must kick +X off table bounce (right_vx=%.3f, flat_vx=%.3f)" % [right_post.velocity.x, flat_post.velocity.x])
	_assert_true(left_post.velocity.x < flat_post.velocity.x - 0.7,
		"Left corkscrew sidespin must kick -X off table bounce (left_vx=%.3f, flat_vx=%.3f)" % [left_post.velocity.x, flat_post.velocity.x])

	var req: ShotRequest = ShotRequest.new()
	req.contact_position = Vector3(0.0, 0.98, 1.15)
	req.incoming_velocity = Vector3(0.0, -0.2, 7.0)
	req.target_xz = Vector2(0.45, -1.05)
	req.mode = TableSpec.ShotMode.DRIVE
	req.sidespin_input = 1.0
	req.topspin_input = 0.65
	req.stroke_speed = 0.68
	var res: ShotResult = ShotSolver.solve(req)
	_assert_true(absf(TableSpec.sidespin_right_rate(res.launch_spin)) > 90.0,
		"Sidespin Drive must impart strong physical sidespin (got %.1f)" % TableSpec.sidespin_right_rate(res.launch_spin))
	_assert_true(TableSpec.corkscrew_right_rate(res.launch_spin) > 40.0,
		"Cross-court sidespin Drive must naturally impart positive corkscrew spin (got %.1f)" % TableSpec.corkscrew_right_rate(res.launch_spin))
	# Isolate corkscrew at the same impact. A diagonal drive also loses lateral speed to friction.
	var flight := BallPhysics.simulate_until_first_bounce(_make_ball(req.contact_position, res.launch_velocity, res.launch_spin))
	var event: CollisionEvent = flight["table_event"]
	var impact_spin: Vector3 = event.table_spin_in
	impact_spin.z = 0.0
	var no_hook := _make_ball(event.position, event.table_velocity_in, impact_spin)
	var reference := BallPhysics.step(no_hook).events[0]
	_assert_true(event.table_velocity_out.x > reference.table_velocity_out.x + 0.08,
		"Right corkscrew must push the rebound right relative to the same drive without corkscrew")
	_assert_true(is_equal_approx(res.post_bounce_lateral_kick, BallPhysics.table_spin_kick(event).x),
		"The HUD must report the combined spin effect relative to a spinless impact")
	return true


func _test_ghost_ball_heavy_short_backspin_check() -> bool:
	var pos: Vector3 = Vector3(0.0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.02, -0.35)
	var vel: Vector3 = Vector3(0.0, -3.4, -2.0)
	var heavy_back: Vector3 = TableSpec.spin_for_travel_direction(-460.0, 0.0, -1.0, 0.0)
	var flat_post: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, Vector3.ZERO))["final_state"]
	var ghost_post: BallState = BallPhysics.simulate_until_first_bounce(_make_ball(pos, vel, heavy_back))["final_state"]

	_assert_true(ghost_post.velocity.z > flat_post.velocity.z + 1.5,
		"Heavy short backspin must aggressively brake forward travel on bounce (ghost_vz=%.3f, flat_vz=%.3f)" % [ghost_post.velocity.z, flat_post.velocity.z])
	_assert_true(ghost_post.velocity.z > 0.0,
		"Ultra-heavy short backspin should reverse toward net on bounce (ghost_vz=%.3f)" % ghost_post.velocity.z)
	return true


func _test_racket_incoming_sidespin_deflection_and_counter() -> bool:
	var in_spin: Vector3 = TableSpec.spin_for_travel_direction(40.0, 260.0, 1.0, 110.0)

	var passive_dead: ShotRequest = ShotRequest.new()
	passive_dead.striker = TableSpec.CourtSide.PLAYER
	passive_dead.contact_position = Vector3(0.0, 0.94, 1.10)
	passive_dead.incoming_velocity = Vector3(0.0, -0.4, 8.0)
	passive_dead.incoming_spin = Vector3.ZERO
	passive_dead.target_xz = Vector2(0.0, -0.95)
	passive_dead.mode = TableSpec.ShotMode.FLAT_HIT
	passive_dead.stroke_speed = 0.45
	passive_dead.balance = 1.0

	var passive_req: ShotRequest = ShotRequest.new()
	passive_req.striker = passive_dead.striker
	passive_req.contact_position = passive_dead.contact_position
	passive_req.incoming_velocity = passive_dead.incoming_velocity
	passive_req.incoming_spin = in_spin
	passive_req.target_xz = passive_dead.target_xz
	passive_req.mode = TableSpec.ShotMode.FLAT_HIT
	passive_req.stroke_speed = 0.45
	passive_req.balance = 1.0

	var countered_req: ShotRequest = ShotRequest.new()
	countered_req.striker = passive_req.striker
	countered_req.contact_position = passive_req.contact_position
	countered_req.incoming_velocity = passive_req.incoming_velocity
	countered_req.incoming_spin = in_spin
	countered_req.target_xz = passive_req.target_xz
	countered_req.mode = TableSpec.ShotMode.DRIVE
	countered_req.sidespin_input = -0.95
	countered_req.topspin_input = 0.50
	countered_req.stroke_speed = 0.70
	countered_req.balance = 1.0

	var dead_res: ShotResult = ShotSolver.solve(passive_dead)
	var passive_res: ShotResult = ShotSolver.solve(passive_req)
	var countered_res: ShotResult = ShotSolver.solve(countered_req)

	var side_shift: float = absf(passive_res.launch_velocity.x - dead_res.launch_velocity.x)
	_assert_true(side_shift > 1.2,
		"Uncompensated block against heavy incoming right sidespin must deflect laterally (shift=%.3f)" % side_shift)
	_assert_true(passive_res.quality == TableSpec.ShotQuality.SPIN_MISMATCH,
		"Uncompensated sidespin block must classify as SPIN_MISMATCH")
	_assert_true(countered_res.quality == TableSpec.ShotQuality.CLEAN,
		"Counter-sidespin drive must stay CLEAN")
	return true


func _test_spin_continuation_pace_borrowing_and_varied_speed() -> bool:
	var chop_dead: ShotRequest = ShotRequest.new()
	chop_dead.mode = TableSpec.ShotMode.CHOP
	chop_dead.topspin_input = -0.90
	chop_dead.stroke_speed = 0.75
	chop_dead.incoming_velocity = Vector3(0.0, -0.5, 10.5)
	chop_dead.incoming_spin = Vector3.ZERO

	var chop_vs_top: ShotRequest = ShotRequest.new()
	chop_vs_top.mode = TableSpec.ShotMode.CHOP
	chop_vs_top.topspin_input = -0.90
	chop_vs_top.stroke_speed = 0.75
	chop_vs_top.incoming_velocity = chop_dead.incoming_velocity
	chop_vs_top.incoming_spin = TableSpec.spin_for_travel_direction(320.0, 0.0, 1.0)

	var chop_dead_res: ShotResult = ShotSolver.solve(chop_dead)
	var chop_top_res: ShotResult = ShotSolver.solve(chop_vs_top)
	var dead_back: float = -TableSpec.topspin_along_travel(chop_dead_res.launch_spin, -1.0)
	var top_back: float = -TableSpec.topspin_along_travel(chop_top_res.launch_spin, -1.0)
	_assert_true(top_back > dead_back + 40.0,
		"Chopping heavy incoming topspin must produce heavier backspin than chopping dead ball (vs_top=%.1f, vs_dead=%.1f)" % [top_back, dead_back])

	var slow_loop: ShotRequest = ShotRequest.new()
	slow_loop.contact_position = Vector3(0.0, 0.98, 1.15)
	slow_loop.incoming_velocity = Vector3(0.0, -0.3, 6.5)
	slow_loop.target_xz = Vector2(0.0, -1.15)
	slow_loop.mode = TableSpec.ShotMode.DRIVE
	slow_loop.topspin_input = 1.0
	slow_loop.stroke_speed = 0.25
	slow_loop.stroke_distance = 0.70

	var power_drive: ShotRequest = ShotRequest.new()
	power_drive.contact_position = slow_loop.contact_position
	power_drive.incoming_velocity = slow_loop.incoming_velocity
	power_drive.target_xz = slow_loop.target_xz
	power_drive.mode = TableSpec.ShotMode.DRIVE
	power_drive.topspin_input = 0.80
	power_drive.stroke_speed = 0.85
	power_drive.stroke_distance = 0.85
	power_drive.in_sweet_spot = true

	var borrowed_drive: ShotRequest = ShotRequest.new()
	borrowed_drive.contact_position = slow_loop.contact_position
	borrowed_drive.target_xz = slow_loop.target_xz
	borrowed_drive.mode = TableSpec.ShotMode.DRIVE
	borrowed_drive.topspin_input = 0.80
	borrowed_drive.stroke_speed = 0.85
	borrowed_drive.stroke_distance = 0.85
	borrowed_drive.in_sweet_spot = true
	borrowed_drive.incoming_velocity = Vector3(0.0, -0.3, 14.0)

	var slow_res: ShotResult = ShotSolver.solve(slow_loop)
	var power_res: ShotResult = ShotSolver.solve(power_drive)
	var borrow_res: ShotResult = ShotSolver.solve(borrowed_drive)

	_assert_true(slow_res.launch_velocity.length() < power_res.launch_velocity.length() - 3.5,
		"Faster swing must launch a faster ball (slow=%.2f, power=%.2f)" % [slow_res.launch_velocity.length(), power_res.launch_velocity.length()])
	_assert_true(TableSpec.topspin_along_travel(slow_res.launch_spin, -1.0) > 220.0,
		"Slow spinny loop must still generate strong topspin (> 220 rad/s, got %.1f)" % TableSpec.topspin_along_travel(slow_res.launch_spin, -1.0))
	_assert_true(borrow_res.launch_velocity.length() > power_res.launch_velocity.length() + 1.5,
		"Faster incoming ball must emergently rebound faster via restitution (borrow=%.2f, power=%.2f)" % [borrow_res.launch_velocity.length(), power_res.launch_velocity.length()])
	return true


func _test_net_cord_spin_climb_vs_rebound() -> bool:
	var cord_y: float = TableSpec.NET_TOP_Y - TableSpec.NET_CORD_RADIUS - 0.0025
	var top_ball: BallState = _make_ball(
		Vector3(0.0, cord_y, 0.08),
		Vector3(0.0, 0.05, -8.5),
		TableSpec.spin_for_travel_direction(380.0, 180.0, -1.0)
	)
	var back_ball: BallState = _make_ball(
		Vector3(0.0, cord_y + 0.004, 0.08),
		Vector3(0.0, 0.05, -8.5),
		TableSpec.spin_for_travel_direction(-380.0, 0.0, -1.0)
	)

	var top_res: StepResult = BallPhysics.step(top_ball, 0.015)
	var back_res: StepResult = BallPhysics.step(back_ball, 0.015)

	_assert_true(top_res.state.touched_net and top_res.state.velocity.z < -1.0,
		"Heavy topspin grazing mid-cord must grip and climb OVER net (vz=%.2f)" % top_res.state.velocity.z)
	_assert_true(absf(top_res.state.velocity.x) > 0.15,
		"Sidespin touching net cord must impart lateral cord skitter (vx=%.2f)" % top_res.state.velocity.x)
	_assert_true(back_res.state.touched_net and back_res.state.velocity.z > 0.5,
		"Heavy backspin touching mid-cord must bite and rebound BACKWARD (vz=%.2f)" % back_res.state.velocity.z)
	return true


func _test_legal_serve_solver_variants() -> bool:
	var cases: Array[Dictionary] = [
		{
			"name": "player_pendulum_sidespin",
			"striker": TableSpec.CourtSide.PLAYER,
			"contact": Vector3(0.28, TableSpec.TABLE_HEIGHT + 0.24, 1.48),
			"target": Vector2(-0.28, -0.58),
			"top": 0.15,
			"side": 0.95,
			"speed": 0.82,
			"dist": 0.30,
		},
		{
			"name": "player_short_backspin",
			"striker": TableSpec.CourtSide.PLAYER,
			"contact": Vector3(0.22, TableSpec.TABLE_HEIGHT + 0.22, 1.46),
			"target": Vector2(0.18, -0.46),
			"top": -0.95,
			"side": 0.30,
			"speed": 0.85,
			"dist": 0.15,
		},
		{
			"name": "player_fast_long_topspin",
			"striker": TableSpec.CourtSide.PLAYER,
			"contact": Vector3(0.32, TableSpec.TABLE_HEIGHT + 0.25, 1.50),
			"target": Vector2(-0.36, -1.16),
			"top": 0.90,
			"side": -0.50,
			"speed": 0.95,
			"dist": 0.92,
		},
		{
			"name": "ai_pendulum_sidespin",
			"striker": TableSpec.CourtSide.OPPONENT,
			"contact": Vector3(-0.26, TableSpec.TABLE_HEIGHT + 0.24, -1.48),
			"target": Vector2(0.30, 0.62),
			"top": 0.20,
			"side": -0.90,
			"speed": 0.80,
			"dist": 0.35,
		},
	]

	for c: Dictionary in cases:
		var req: ShotRequest = ShotRequest.new()
		req.striker = c["striker"]
		req.contact_position = c["contact"]
		req.target_xz = c["target"]
		req.topspin_input = c["top"]
		req.sidespin_input = c["side"]
		req.stroke_speed = c["speed"]
		req.stroke_distance = c["dist"]
		req.in_sweet_spot = true

		var res: ShotResult = ShotSolver.solve_serve(req)
		var b: BallState = BallState.new()
		b.position = req.contact_position
		b.velocity = res.launch_velocity
		b.spin = res.launch_spin
		b.last_hit_by = req.striker
		b.is_serve = true

		var traj: Dictionary = BallPhysics.simulate_serve_trajectory(b, 2.2, TableSpec.FIXED_DT)
		var err: float = (traj["receiver_landing_xz"] as Vector2).distance_to(req.target_xz)
		_assert_true(traj["own_bounces"] == 1,
			"%s must bounce exactly once on server side first (got %d)" % [c["name"], traj["own_bounces"]])
		_assert_true(traj["receiver_bounced"] and not traj["hit_net"],
			"%s must clear net cleanly and land on receiver side (hit_net=%s, clear=%.3f)" % [c["name"], str(traj["hit_net"]), traj["net_clearance"]])
		_assert_true(err <= 0.08,
			"%s must land within 8cm of target (err=%.3f m, target=%s, land=%s)" % [c["name"], err, str(req.target_xz), str(traj["receiver_landing_xz"])])

	return true


func _test_rubber_profiles() -> bool:
	var tacky: RubberProfile = RubberProfile.create(RubberProfile.Archetype.TACKY_LOOPER)
	var speed_p: RubberProfile = RubberProfile.create(RubberProfile.Archetype.SPEED_SMASHER)
	var pips: RubberProfile = RubberProfile.create(RubberProfile.Archetype.LONG_PIPS_CHOPPER)
	var all_round: RubberProfile = RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)

	var base_drive: ShotRequest = ShotRequest.new()
	base_drive.contact_position = Vector3(0.0, 0.98, 1.15)
	base_drive.incoming_velocity = Vector3(0.0, -0.2, 7.5)
	base_drive.target_xz = Vector2(0.0, -1.05)
	base_drive.mode = TableSpec.ShotMode.DRIVE
	base_drive.topspin_input = 0.95
	base_drive.stroke_speed = 0.78
	base_drive.rubber = all_round

	var tacky_req: ShotRequest = ShotRequest.new()
	tacky_req.contact_position = base_drive.contact_position
	tacky_req.incoming_velocity = base_drive.incoming_velocity
	tacky_req.target_xz = base_drive.target_xz
	tacky_req.mode = base_drive.mode
	tacky_req.topspin_input = base_drive.topspin_input
	tacky_req.stroke_speed = base_drive.stroke_speed
	tacky_req.rubber = tacky

	var speed_drive_req: ShotRequest = ShotRequest.new()
	speed_drive_req.contact_position = base_drive.contact_position
	speed_drive_req.incoming_velocity = base_drive.incoming_velocity
	speed_drive_req.target_xz = base_drive.target_xz
	speed_drive_req.mode = base_drive.mode
	speed_drive_req.topspin_input = base_drive.topspin_input
	speed_drive_req.stroke_speed = base_drive.stroke_speed
	speed_drive_req.rubber = speed_p

	var speed_req: ShotRequest = ShotRequest.new()
	speed_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, 0.95)
	speed_req.incoming_velocity = Vector3(0.0, -0.3, 6.0)
	speed_req.target_xz = base_drive.target_xz
	speed_req.mode = TableSpec.ShotMode.FLAT_HIT
	speed_req.stroke_speed = 0.85
	speed_req.rubber = speed_p
	var base_flat: ShotRequest = ShotRequest.new()
	base_flat.contact_position = speed_req.contact_position
	base_flat.incoming_velocity = speed_req.incoming_velocity
	base_flat.target_xz = base_drive.target_xz
	base_flat.mode = TableSpec.ShotMode.FLAT_HIT
	base_flat.stroke_speed = 0.85
	base_flat.rubber = all_round

	var base_drive_res: ShotResult = ShotSolver.solve(base_drive)
	var tacky_res: ShotResult = ShotSolver.solve(tacky_req)
	var speed_drive_res: ShotResult = ShotSolver.solve(speed_drive_req)
	var base_flat_res: ShotResult = ShotSolver.solve(base_flat)
	var speed_res: ShotResult = ShotSolver.solve(speed_req)

	_assert_true(tacky_res.launch_spin.length() > speed_drive_res.launch_spin.length() * 1.25,
		"Tacky Looper must generate more outgoing spin than Speed Smasher (tacky=%.1f, speed=%.1f)" % [tacky_res.launch_spin.length(), speed_drive_res.launch_spin.length()])
	_assert_true(tacky_res.launch_spin.length() > base_drive_res.launch_spin.length() * 1.12,
		"Tacky Looper must generate higher topspin than All-Round (tacky=%.1f, all=%.1f)" % [tacky_res.launch_spin.length(), base_drive_res.launch_spin.length()])
	_assert_true(speed_res.launch_velocity.length() > base_flat_res.launch_velocity.length() + 0.5,
		"Carbon Speed Smasher must launch faster flat smash than All-Round (speed=%.2f, all=%.2f)" % [speed_res.launch_velocity.length(), base_flat_res.launch_velocity.length()])

	var chop_pips: ShotRequest = ShotRequest.new()
	chop_pips.contact_position = Vector3(0.0, 0.94, 1.25)
	chop_pips.mode = TableSpec.ShotMode.CHOP
	chop_pips.topspin_input = -0.90
	chop_pips.stroke_speed = 0.65
	chop_pips.incoming_velocity = Vector3(0.0, -0.5, 11.5)
	chop_pips.incoming_spin = TableSpec.spin_for_travel_direction(340.0, 0.0, 1.0)
	chop_pips.rubber = pips

	var chop_pips_res: ShotResult = ShotSolver.solve(chop_pips)
	var pips_backspin: float = -TableSpec.topspin_along_travel(chop_pips_res.launch_spin, -1.0)
	_assert_true(pips_backspin > 210.0,
		"Long-Pips Chopper must emergently return a large share of heavy incoming topspin as backspin (got %.1f rad/s)" % pips_backspin)

	var side_all_dead: ShotRequest = ShotRequest.new()
	side_all_dead.mode = TableSpec.ShotMode.FLAT_HIT
	side_all_dead.incoming_velocity = Vector3(0.0, -0.3, 9.0)
	side_all_dead.rubber = all_round
	side_all_dead.auto_racket_angle = false
	var side_all_spin: ShotRequest = ShotRequest.new()
	side_all_spin.mode = TableSpec.ShotMode.FLAT_HIT
	side_all_spin.incoming_velocity = Vector3(0.0, -0.3, 9.0)
	side_all_spin.incoming_spin = TableSpec.spin_for_travel_direction(0.0, 260.0, 1.0)
	side_all_spin.rubber = all_round
	side_all_spin.auto_racket_angle = false

	var side_pips_dead: ShotRequest = ShotRequest.new()
	side_pips_dead.mode = TableSpec.ShotMode.FLAT_HIT
	side_pips_dead.incoming_velocity = Vector3(0.0, -0.3, 9.0)
	side_pips_dead.rubber = pips
	side_pips_dead.auto_racket_angle = false
	var side_pips_spin: ShotRequest = ShotRequest.new()
	side_pips_spin.mode = TableSpec.ShotMode.FLAT_HIT
	side_pips_spin.incoming_velocity = Vector3(0.0, -0.3, 9.0)
	side_pips_spin.incoming_spin = TableSpec.spin_for_travel_direction(0.0, 260.0, 1.0)
	side_pips_spin.rubber = pips
	side_pips_spin.auto_racket_angle = false

	var all_shift: float = absf(ShotSolver.solve(side_all_spin).launch_velocity.x - ShotSolver.solve(side_all_dead).launch_velocity.x)
	var pips_shift: float = absf(ShotSolver.solve(side_pips_spin).launch_velocity.x - ShotSolver.solve(side_pips_dead).launch_velocity.x)
	_assert_true(pips_shift < all_shift * 0.40,
		"Long-Pips Chopper must deflect far less laterally from incoming sidespin (pips=%.3f, all=%.3f)" % [pips_shift, all_shift])
	return true


func _test_around_the_net_sidespin_hook() -> bool:
	var wide_hook: BallState = _make_ball(
		Vector3(1.22, TableSpec.TABLE_HEIGHT + 0.06, 0.48),
		Vector3(-1.30, 1.85, -5.6),
		TableSpec.spin_for_travel_direction(140.0, -480.0, -1.0, -140.0)
	)
	var flight: Dictionary = BallPhysics.simulate_until_first_bounce(wide_hook, 1.5, TableSpec.FIXED_DT)
	_assert_true(not flight["hit_net"] and flight["crossed_net"],
		"Wide low sidespin hook passing outside net post must legally clear net without net hit")
	_assert_true(flight["bounced_on_table"] and flight["bounced_side"] == TableSpec.CourtSide.OPPONENT,
		"Around-the-net sidespin hook must curve back in and bounce legally on opponent side (land=%s)" % str(flight["landing_xz"]))
	return true


func _test_contact_phase_physics() -> bool:
	var rise_req: ShotRequest = ShotRequest.new()
	rise_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.24, 1.12)
	rise_req.target_xz = Vector2(0.0, -1.05)
	rise_req.incoming_velocity = Vector3(0.0, 1.25, 8.5)
	rise_req.mode = TableSpec.ShotMode.DRIVE
	rise_req.topspin_input = 0.85
	rise_req.stroke_speed = 0.82
	rise_req.in_sweet_spot = true

	var apex_req: ShotRequest = ShotRequest.new()
	apex_req.contact_position = rise_req.contact_position
	apex_req.target_xz = rise_req.target_xz
	apex_req.incoming_velocity = Vector3(0.0, 0.05, 8.5)
	apex_req.mode = rise_req.mode
	apex_req.topspin_input = rise_req.topspin_input
	apex_req.stroke_speed = rise_req.stroke_speed
	apex_req.in_sweet_spot = true

	var low_req: ShotRequest = ShotRequest.new()
	low_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT - 0.14, 1.38)
	low_req.target_xz = rise_req.target_xz
	low_req.incoming_velocity = Vector3(0.0, -1.40, 7.5)
	low_req.mode = rise_req.mode
	low_req.topspin_input = 0.90
	low_req.stroke_speed = 0.82
	low_req.in_sweet_spot = true

	var rise_res: ShotResult = ShotSolver.solve(rise_req)
	var apex_res: ShotResult = ShotSolver.solve(apex_req)
	var low_res: ShotResult = ShotSolver.solve(low_req)

	_assert_true(rise_res.contact_phase == ShotResult.ContactPhase.ON_THE_RISE, "Upward incoming ball must classify ON_THE_RISE")
	_assert_true(apex_res.contact_phase == ShotResult.ContactPhase.AT_APEX, "Flat peak incoming ball must classify AT_APEX")
	_assert_true(low_res.contact_phase == ShotResult.ContactPhase.BELOW_TABLE, "Sub-table contact must classify BELOW_TABLE")
	_assert_true(rise_res.applied_face_pitch_deg < apex_res.applied_face_pitch_deg - 1.5,
		"On-the-rise counter must close face pitch more than apex hit (rise=%.1f, apex=%.1f)" % [rise_res.applied_face_pitch_deg, apex_res.applied_face_pitch_deg])
	_assert_true(low_res.applied_face_pitch_deg > apex_res.applied_face_pitch_deg + 4.0,
		"Below-table under-loop must open face pitch relative to apex to lift ball over net (low=%.1f, apex=%.1f)" % [low_res.applied_face_pitch_deg, apex_res.applied_face_pitch_deg])
	_assert_true(low_res.net_clearance > 0.02,
		"Below-table under-loop with assist ON must still clear net (low=%.3f)" % low_res.net_clearance)
	_assert_true(rise_res.post_bounce_forward_kick > 0.35,
		"Heavy topspin drive must report positive pre-bounce-relative forward kick (got %+.2f)" % rise_res.post_bounce_forward_kick)
	return true


func _test_early_rise_strict_timing_window() -> bool:
	var cfg: GameConfig = GameConfig.new()
	cfg.set_timing_strictness_level(6)
	var apex_req: ShotRequest = ShotRequest.new()
	apex_req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.24, 1.12)
	apex_req.target_xz = Vector2(0.0, -1.00)
	apex_req.incoming_velocity = Vector3(0.0, 0.05, 8.5)
	apex_req.mode = TableSpec.ShotMode.DRIVE
	apex_req.topspin_input = 0.85
	apex_req.stroke_speed = 0.80
	apex_req.in_sweet_spot = true
	apex_req.timing_window_scale = cfg.timing_window_scale()
	apex_req.early_rise_timing_mult = cfg.early_rise_timing_mult()
	apex_req.timing_error = -0.105

	var rise_early_req: ShotRequest = ShotRequest.new()
	rise_early_req.contact_position = apex_req.contact_position
	rise_early_req.target_xz = apex_req.target_xz
	rise_early_req.incoming_velocity = Vector3(0.0, 1.45, 8.5)
	rise_early_req.mode = apex_req.mode
	rise_early_req.topspin_input = apex_req.topspin_input
	rise_early_req.stroke_speed = apex_req.stroke_speed
	rise_early_req.in_sweet_spot = true
	rise_early_req.timing_window_scale = cfg.timing_window_scale()
	rise_early_req.early_rise_timing_mult = cfg.early_rise_timing_mult()
	rise_early_req.timing_error = -0.105

	var rise_clean_req: ShotRequest = ShotRequest.new()
	rise_clean_req.contact_position = apex_req.contact_position
	rise_clean_req.target_xz = apex_req.target_xz
	rise_clean_req.incoming_velocity = Vector3(0.0, 1.45, 8.5)
	rise_clean_req.mode = apex_req.mode
	rise_clean_req.topspin_input = apex_req.topspin_input
	rise_clean_req.stroke_speed = apex_req.stroke_speed
	rise_clean_req.in_sweet_spot = true
	rise_clean_req.timing_window_scale = cfg.timing_window_scale()
	rise_clean_req.early_rise_timing_mult = cfg.early_rise_timing_mult()
	rise_clean_req.timing_error = -0.068

	var rise_exact_req: ShotRequest = ShotRequest.new()
	rise_exact_req.contact_position = apex_req.contact_position
	rise_exact_req.target_xz = apex_req.target_xz
	rise_exact_req.incoming_velocity = Vector3(0.0, 1.45, 8.5)
	rise_exact_req.mode = apex_req.mode
	rise_exact_req.topspin_input = apex_req.topspin_input
	rise_exact_req.stroke_speed = apex_req.stroke_speed
	rise_exact_req.in_sweet_spot = true
	rise_exact_req.timing_window_scale = cfg.timing_window_scale()
	rise_exact_req.early_rise_timing_mult = cfg.early_rise_timing_mult()
	rise_exact_req.timing_error = -0.02

	var apex_res: ShotResult = ShotSolver.solve(apex_req)
	var rise_early_res: ShotResult = ShotSolver.solve(rise_early_req)
	var rise_clean_res: ShotResult = ShotSolver.solve(rise_clean_req)
	var rise_exact_res: ShotResult = ShotSolver.solve(rise_exact_req)

	_assert_true(apex_res.quality == TableSpec.ShotQuality.SWEET_SPOT,
		"Moderate timing error (-0.105) at AT_APEX should still score SWEET_SPOT, got %s" % TableSpec.ShotQuality.keys()[apex_res.quality])
	_assert_true(rise_early_res.quality == TableSpec.ShotQuality.EARLY,
		"Same -0.105 timing error ON_THE_RISE must degrade to EARLY, got %s" % TableSpec.ShotQuality.keys()[rise_early_res.quality])
	_assert_true(rise_clean_res.quality == TableSpec.ShotQuality.CLEAN,
		"Tighter -0.068 error ON_THE_RISE should degrade from SWEET_SPOT to CLEAN, got %s" % TableSpec.ShotQuality.keys()[rise_clean_res.quality])
	_assert_true(rise_exact_res.quality == TableSpec.ShotQuality.SWEET_SPOT,
		"Precise -0.02 timing ON_THE_RISE must still reward SWEET_SPOT, got %s" % TableSpec.ShotQuality.keys()[rise_exact_res.quality])
	return true
