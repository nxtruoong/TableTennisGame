class_name TestFootwork
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _case_assertions: int = 0


func run_all() -> void:
	_run_case("footwork_normal_step_and_table_exclusion", _test_normal_step_and_table_exclusion)
	_run_case("footwork_faster_normal_movement_and_move_speed_scale", _test_faster_normal_movement_and_move_speed_scale)
	_run_case("footwork_dive_extends_reach_with_balance_and_recovery_lag", _test_dive_extends_reach_with_balance_and_recovery_lag)
	_run_case("footwork_wrong_footing_and_overreach_trigger_off_balance_stumble", _test_wrong_footing_and_overreach_trigger_off_balance_stumble)
	_run_case("footwork_split_step_burst_and_stamina_fatigue", _test_split_step_and_stamina)
	_run_case("footwork_per_stance_strike_zones_and_push_dual_wing", _test_per_stance_strike_zones)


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


func _test_normal_step_and_table_exclusion() -> bool:
	var s: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var start_pos: Vector2 = s.position_xz

	var inp: FootworkInput = FootworkInput.new()
	inp.move_dir_xz = Vector2(0.0, -1.0)
	for _i: int in range(60):
		s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)

	_assert_true(s.position_xz.y >= PlayerFootworkSim.TABLE_KEEP_OUT_Z - 1e-4,
		"Player stepping forward behind table must stop outside baseline keep-out (z=%.3f)" % s.position_xz.y)
	_assert_true(s.recommended_action == &"walk_forward",
		"Forward stepping should select walk_forward, got %s" % String(s.recommended_action))
	_assert_true(s.balance >= 0.99, "Normal stepping should maintain full balance")

	inp.move_dir_xz = Vector2(1.0, 0.0)
	for _i: int in range(45):
		s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)
	_assert_true(s.position_xz.x > start_pos.x + 0.8, "Lateral stepping right should move +X smoothly")
	_assert_true(s.recommended_action == &"walk_right", "Right stepping should select walk_right")

	inp.move_dir_xz = Vector2(0.0, -1.0)
	for _i: int in range(45):
		s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)
	_assert_true(s.position_xz.y < TableSpec.HALF_LENGTH,
		"Outside table sideline, player should be allowed to step forward beside the table (z=%.3f)" % s.position_xz.y)
	return true


func _test_faster_normal_movement_and_move_speed_scale() -> bool:
	_assert_true(PlayerFootworkState.Tier.size() == 5 and not PlayerFootworkState.Tier.keys().has("SIDESTEP"),
		"Footwork tiers must exclude SIDESTEP and keep only 5 tiers, got %s" % str(PlayerFootworkState.Tier.keys()))
	_assert_true(PlayerFootworkSim.NORMAL_MAX_SPEED >= 3.80,
		"Base normal footwork speed must be crisp (>= 3.80 m/s), got %.2f" % PlayerFootworkSim.NORMAL_MAX_SPEED)

	var s_slow: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var s_base: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var s_fast: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var inp: FootworkInput = FootworkInput.new()
	inp.move_dir_xz = Vector2(1.0, 0.0)

	var slow_scale: float = GameConfig.move_speed_scale_for_level(1)
	var fast_scale: float = GameConfig.move_speed_scale_for_level(10)
	for _i: int in range(18):
		s_slow = PlayerFootworkSim.step(s_slow, inp, 1.0 / 60.0, slow_scale)
		s_base = PlayerFootworkSim.step(s_base, inp, 1.0 / 60.0, 1.0)
		s_fast = PlayerFootworkSim.step(s_fast, inp, 1.0 / 60.0, fast_scale)

	_assert_true(s_slow.velocity_xz.length() < s_base.velocity_xz.length() - 0.8,
		"Move Speed level 1 must be slower than 1.0x base (slow=%.2f, base=%.2f)" % [s_slow.velocity_xz.length(), s_base.velocity_xz.length()])
	_assert_true(s_fast.velocity_xz.length() > s_base.velocity_xz.length() + 1.0,
		"Move Speed level 10 must be faster than 1.0x base (fast=%.2f, base=%.2f)" % [s_fast.velocity_xz.length(), s_base.velocity_xz.length()])
	_assert_true(s_fast.position_xz.x > s_base.position_xz.x and s_base.position_xz.x > s_slow.position_xz.x,
		"Higher move_speed_scale must cover strictly more lateral distance (slow=%.2f, base=%.2f, fast=%.2f)" % [s_slow.position_xz.x, s_base.position_xz.x, s_fast.position_xz.x])
	return true


func _test_dive_extends_reach_with_balance_and_recovery_lag() -> bool:
	var s: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var desperate_ball: Vector3 = Vector3(s.position_xz.x + 1.12, 0.85, s.position_xz.y - 0.42)
	var normal_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, desperate_ball)
	_assert_true(not normal_eval.reachable, "1.12 m wide ball must be out of normal standing Forehand Strike Zone")

	var inp: FootworkInput = FootworkInput.new()
	inp.move_dir_xz = Vector2(1.0, 0.0)
	inp.trigger_dive = true
	s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)

	_assert_true(s.tier == PlayerFootworkState.Tier.DIVE, "Dive trigger must enter DIVE tier")
	_assert_true(s.recommended_action == &"dive_right", "Right dive must select dive_right")
	_assert_true(s.balance < 0.50, "Dive must incur heavy balance drop (bal=%.2f)" % s.balance)

	var dive_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, desperate_ball)
	_assert_true(dive_eval.reachable, "DIVE tier must expand ellipse 1.48x to save wide 1.12 m ball")
	_assert_true(dive_eval.effective_balance < PlayerFootworkSim.OFF_BALANCE_THRESHOLD,
		"Diving stretch contact must drop effective balance into off-balance pop-up territory (eff=%.2f)" % dive_eval.effective_balance)

	inp.trigger_dive = false
	for _i: int in range(20):
		s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)
	_assert_true(s.tier == PlayerFootworkState.Tier.RECOVERY,
		"Dive completion must enter RECOVERY lag state")
	_assert_true(s.velocity_xz.length() < PlayerFootworkSim.NORMAL_MAX_SPEED,
		"Recovery lag must throttle player speed while regaining footing")
	return true


func _test_wrong_footing_and_overreach_trigger_off_balance_stumble() -> bool:
	var s: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var inp: FootworkInput = FootworkInput.new()
	inp.move_dir_xz = Vector2(-1.0, 0.0)
	for _i: int in range(18):
		s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)

	var bal_before_cut: float = s.balance
	inp.move_dir_xz = Vector2(1.0, 0.0)
	s = PlayerFootworkSim.step(s, inp, 1.0 / 60.0)
	_assert_true(s.wrong_footed_timer > 0.10, "Abrupt high-speed direction reversal must trigger wrong-footing")
	_assert_true(s.balance < bal_before_cut - 0.12,
		"Wrong-footing must drain balance (before=%.2f, after=%.2f)" % [bal_before_cut, s.balance])

	var overreach_ball: Vector3 = Vector3(s.position_xz.x + 0.87, 0.88, s.position_xz.y - 0.42)
	var reach_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, overreach_ball)
	_assert_true(reach_eval.reachable and reach_eval.stretch_balance_cost > 0.20,
		"Over-reaching into outer rim of Strike Zone must apply stretch balance cost (reach=%s, cost=%.2f)" % [str(reach_eval.reachable), reach_eval.stretch_balance_cost])
	_assert_true(reach_eval.triggers_stumble, "Wrong-footed outer-rim stretch must trigger off-balance stumble")

	var post_contact: PlayerFootworkState = PlayerFootworkSim.apply_contact_result(s, reach_eval)
	_assert_true(post_contact.tier == PlayerFootworkState.Tier.STUMBLE,
		"apply_contact_result must transition off-balance player into STUMBLE")
	_assert_true(post_contact.recommended_action == &"off_balance_stumble",
		"STUMBLE must recommend off_balance_stumble animation")

	var shot_req: ShotRequest = ShotRequest.new()
	shot_req.contact_position = overreach_ball
	shot_req.target_xz = Vector2(0.0, -0.90)
	shot_req.mode = TableSpec.ShotMode.DRIVE
	shot_req.balance = reach_eval.effective_balance
	var shot_res: ShotResult = ShotSolver.solve(shot_req)
	_assert_true(shot_res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP,
		"Off-balance reach passed into ShotSolver must yield OFF_BALANCE_POPUP")
	return true


func _test_split_step_and_stamina() -> bool:
	var s_normal: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var s_split: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)

	var prep_cmd: FootworkInput = FootworkInput.new()
	prep_cmd.trigger_split_step = true
	s_split = PlayerFootworkSim.step(s_split, prep_cmd, 1.0 / 60.0)
	_assert_true(s_split.split_step_timer > 0.25 and s_split.foot_plant_hop_y > 0.03,
		"Split-step from balanced stance must activate timer and micro-hop")

	var cut_cmd: FootworkInput = FootworkInput.new()
	cut_cmd.move_dir_xz = Vector2(1.0, 0.0)
	for _i: int in range(6):
		s_normal = PlayerFootworkSim.step(s_normal, cut_cmd, 1.0 / 60.0)
		s_split = PlayerFootworkSim.step(s_split, cut_cmd, 1.0 / 60.0)
	_assert_true(s_split.velocity_xz.length() > s_normal.velocity_xz.length() + 0.35,
		"Split-step must boost first-step acceleration (split=%.2f, normal=%.2f)" % [s_split.velocity_xz.length(), s_normal.velocity_xz.length()])

	var fatigued: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var dive_cmd: FootworkInput = FootworkInput.new()
	dive_cmd.move_dir_xz = Vector2(1.0, 0.0)
	for _burst: int in range(3):
		fatigued.dive_cooldown = 0.0
		fatigued.tier = PlayerFootworkState.Tier.IDLE
		dive_cmd.trigger_dive = true
		fatigued = PlayerFootworkSim.step(fatigued, dive_cmd, 1.0 / 60.0)
	_assert_true(fatigued.stamina < PlayerFootworkSim.LOW_STAMINA_THRESHOLD,
		"Repeated dives must drain stamina below fatigue threshold (stam=%.2f)" % fatigued.stamina)

	var fresh_bal_start: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	fresh_bal_start.balance = 0.45
	var tired_bal_start: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	tired_bal_start.balance = 0.45
	tired_bal_start.stamina = 0.15
	var idle_cmd: FootworkInput = FootworkInput.new()
	for _i: int in range(20):
		fresh_bal_start = PlayerFootworkSim.step(fresh_bal_start, idle_cmd, 1.0 / 60.0)
		tired_bal_start = PlayerFootworkSim.step(tired_bal_start, idle_cmd, 1.0 / 60.0)
	_assert_true(tired_bal_start.balance < fresh_bal_start.balance - 0.06,
		"Low stamina must visibly slow balance recovery (tired=%.2f, fresh=%.2f)" % [tired_bal_start.balance, fresh_bal_start.balance])
	return true


func _test_per_stance_strike_zones() -> bool:
	var s: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var ball_fh_wing: Vector3 = Vector3(s.position_xz.x + 0.50, 0.94, s.position_xz.y - 0.48)
	var ball_bh_wing: Vector3 = Vector3(s.position_xz.x - 0.50, 0.94, s.position_xz.y - 0.48)
	var ball_center: Vector3 = Vector3(s.position_xz.x + 0.02, 0.94, s.position_xz.y - 0.48)

	s.stance = TableSpec.Stance.FOREHAND
	var fh_right: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_fh_wing)
	var fh_left: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_bh_wing)
	var fh_mid: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_center)
	_assert_true(fh_right.reachable and fh_right.in_sweet_spot and not fh_right.is_backhand,
		"FOREHAND stance must capture right-wing ball in sweet spot as forehand")
	_assert_true(not fh_left.reachable,
		"FOREHAND stance must reject deep backhand-wing ball outside shifted ellipse")
	_assert_true(fh_mid.reachable and not fh_mid.is_backhand,
		"FOREHAND stance must cover small center overlap")

	s.stance = TableSpec.Stance.BACKHAND
	var bh_left: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_bh_wing)
	var bh_right: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_fh_wing)
	var bh_mid: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_center)
	_assert_true(bh_left.reachable and bh_left.in_sweet_spot and bh_left.is_backhand,
		"BACKHAND stance must capture left-wing ball in sweet spot as backhand")
	_assert_true(not bh_right.reachable,
		"BACKHAND stance must reject deep forehand-wing ball outside shifted ellipse")
	_assert_true(bh_mid.reachable and bh_mid.is_backhand,
		"BACKHAND stance must cover small center overlap as backhand")

	s.stance = TableSpec.Stance.PUSH
	var push_right: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_fh_wing)
	var push_left: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, ball_bh_wing)
	var push_wide_right: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, Vector3(s.position_xz.x + 0.80, 0.94, s.position_xz.y - 0.52))
	var push_wide_left: StrikeReachEval = PlayerFootworkSim.evaluate_contact(s, Vector3(s.position_xz.x - 0.80, 0.94, s.position_xz.y - 0.52))
	_assert_true(push_right.reachable and not push_right.is_backhand,
		"PUSH stance must reach right wing and auto-select forehand push")
	_assert_true(push_left.reachable and push_left.is_backhand,
		"PUSH stance must reach left wing and auto-select backhand push")
	_assert_true(push_wide_right.reachable and push_wide_left.reachable,
		"PUSH stance must project a wider dual-side Strike Zone covering both wide wings")
	_assert_true(push_right.strike_zone_radius_xz.x > fh_right.strike_zone_radius_xz.x + 0.30,
		"PUSH strike zone horizontal radius must be clearly wider than Forehand")
	return true
