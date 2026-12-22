class_name AiOpponentSim
extends RefCounted

const HOME_DEPTH_Z: float = 1.76
const INTERCEPT_DEPTH_Z: float = 1.52
const DIVE_TRIGGER_DIST: float = 1.18

enum ReturnPattern { LOOP, SIDE_LOOP, BLOCK, SMASH, CHOP, SHORT_PUSH, DEEP_PUSH }


static func decide(
	ai_state: PlayerFootworkState,
	ball: BallState,
	rally_hits: int,
	difficulty: float = 0.75,
	opponent_pos_xz: Vector2 = Vector2.ZERO,
	ai_rubber: RubberProfile = null,
	table_spin_impact: float = 1.0,
	point_index: int = 0,
	racket_spin_impact: float = 1.0
) -> Dictionary:
	var my_side: TableSpec.CourtSide = ai_state.side
	var other_side: TableSpec.CourtSide = (
		TableSpec.CourtSide.OPPONENT
		if my_side == TableSpec.CourtSide.PLAYER
		else TableSpec.CourtSide.PLAYER
	)
	var side_sign: float = 1.0 if my_side == TableSpec.CourtSide.PLAYER else -1.0
	var out_dir_z: float = -side_sign
	var my_bounces: int = (
		ball.bounces_player_side
		if my_side == TableSpec.CourtSide.PLAYER
		else ball.bounces_opponent_side
	)
	var other_bounces: int = (
		ball.bounces_opponent_side
		if my_side == TableSpec.CourtSide.PLAYER
		else ball.bounces_player_side
	)

	var style: RubberProfile.Archetype = ai_rubber.archetype if ai_rubber != null else RubberProfile.Archetype.ALL_ROUND
	var home_depth: float = HOME_DEPTH_Z
	match style:
		RubberProfile.Archetype.TACKY_LOOPER:
			home_depth = 1.88
		RubberProfile.Archetype.SPEED_SMASHER:
			home_depth = 1.56
		RubberProfile.Archetype.LONG_PIPS_CHOPPER:
			home_depth = 2.06

	var cmd: FootworkInput = FootworkInput.new()
	cmd.aim_target_xz = Vector2(0.0, out_dir_z * 0.90)

	var ball_heading_to_me: bool = (
		ball.is_live
		and ball.last_hit_by == other_side
		and (ball.velocity.z * side_sign > 0.5 or ball.position.z * side_sign > 0.0)
	)

	var target_pos_xz: Vector2 = Vector2(0.12 * side_sign, home_depth * side_sign)
	if ball_heading_to_me:
		target_pos_xz = _predict_intercept_xz(ball, side_sign, my_bounces, other_bounces, style, table_spin_impact)
	var to_target: Vector2 = target_pos_xz - ai_state.position_xz
	var dist: float = to_target.length()

	if dist > 0.09:
		cmd.move_dir_xz = to_target.limit_length(0.32) / 0.32
		if ball_heading_to_me and dist >= DIVE_TRIGGER_DIST and ball.position.z * side_sign > 0.55 and ai_state.dive_cooldown <= 0.0:
			cmd.trigger_dive = true

	var incoming_top: float = TableSpec.topspin_along_travel(ball.spin, side_sign)
	var short_receive: bool = ball.position.z * side_sign < 1.24 and (
		incoming_top < -75.0 or (my_bounces == 1 and ball.velocity.z * side_sign < 2.8)
	)
	var desired_stance: TableSpec.Stance = TableSpec.Stance.FOREHAND
	var right_x: float = 1.0 if my_side == TableSpec.CourtSide.PLAYER else -1.0
	if ball_heading_to_me:
		var local_ball_x: float = (ball.position.x - ai_state.position_xz.x) * right_x
		if short_receive:
			desired_stance = TableSpec.Stance.PUSH
		elif local_ball_x < -0.06:
			desired_stance = TableSpec.Stance.BACKHAND
		else:
			desired_stance = TableSpec.Stance.FOREHAND

	var should_strike: bool = false
	var shot_req: ShotRequest = null
	var reach_eval: StrikeReachEval = null

	if ball_heading_to_me and my_bounces == 1 and ball.position.z * side_sign > 0.0:
		var eval_state := ai_state.duplicate_state()
		eval_state.stance = desired_stance
		reach_eval = PlayerFootworkSim.evaluate_contact(eval_state, ball.position)
		var reach_depth := 1.12 if short_receive else 0.68
		var ball_near_strike_depth: bool = (ai_state.position_xz.y - ball.position.z) * side_sign <= reach_depth
		var rising_ok: bool = style == RubberProfile.Archetype.SPEED_SMASHER and ball.position.y >= TableSpec.TABLE_HEIGHT + 0.16
		var falling_or_apex: bool = rising_ok or ball.velocity.y <= 0.65 or ball.position.y >= TableSpec.TABLE_HEIGHT + 0.28
		if reach_eval.reachable and ball_near_strike_depth and falling_or_apex:
			should_strike = true
			var variation := posmod(rally_hits + point_index * 3, 7)
			shot_req = _build_return_request(eval_state, ball, reach_eval, variation, difficulty, side_sign, opponent_pos_xz, ai_rubber)
			shot_req.table_spin_impact = table_spin_impact
			shot_req.racket_spin_impact = racket_spin_impact

	return {
		"footwork_input": cmd,
		"should_strike": should_strike,
		"shot_request": shot_req,
		"reach_eval": reach_eval,
		"desired_stance": desired_stance,
	}


static func _predict_intercept_xz(
	ball: BallState,
	side_sign: float,
	my_bounces: int,
	other_bounces: int,
	style: RubberProfile.Archetype,
	table_spin_impact: float
) -> Vector2:
	var depth_bias: float = 0.0
	if style == RubberProfile.Archetype.SPEED_SMASHER:
		depth_bias = -0.14
	elif style == RubberProfile.Archetype.LONG_PIPS_CHOPPER:
		depth_bias = 0.26
	elif style == RubberProfile.Archetype.TACKY_LOOPER:
		depth_bias = 0.10

	if my_bounces >= 1:
		var approach_speed := ball.velocity.z * side_sign
		if approach_speed < 2.8 and ball.position.z * side_sign < 1.18:
			return Vector2(ball.position.x + ball.velocity.x * 0.12, PlayerFootworkSim.TABLE_KEEP_OUT_Z * side_sign)
		var vz_toward: float = maxf(approach_speed, 1.0)
		var depth_left: float = (INTERCEPT_DEPTH_Z + depth_bias) - ball.position.z * side_sign
		var t_to_line: float = clampf(depth_left / vz_toward, 0.0, 0.45)
		var est_x: float = clampf(ball.position.x + ball.velocity.x * t_to_line, -1.65, 1.65)
		var est_depth: float = clampf(ball.position.z * side_sign + vz_toward * t_to_line + 0.35 + depth_bias * 0.5, 1.50, 2.75)
		return Vector2(est_x, est_depth * side_sign)

	var post_state: BallState = null
	var land_xz: Vector2 = Vector2.ZERO
	if ball.is_serve and other_bounces == 0:
		var serve_sample: Dictionary = BallPhysics.simulate_serve_trajectory(ball, 1.8, TableSpec.FIXED_DT * 2.0, table_spin_impact)
		post_state = serve_sample["final_state"] as BallState
		land_xz = serve_sample["receiver_landing_xz"]
	else:
		var sample: Dictionary = BallPhysics.simulate_until_first_bounce(ball, 1.4, TableSpec.FIXED_DT * 2.0, table_spin_impact)
		post_state = sample["final_state"] as BallState
		land_xz = sample["landing_xz"]
	var post_vx: float = post_state.velocity.x
	var approach_speed := post_state.velocity.z * side_sign
	if approach_speed < 2.8 and land_xz.y * side_sign < 1.18:
		return Vector2(land_xz.x + post_vx * 0.12, PlayerFootworkSim.TABLE_KEEP_OUT_Z * side_sign)
	var post_vz_toward: float = maxf(approach_speed, 1.5)
	var lookahead: float = clampf((1.45 + depth_bias - land_xz.y * side_sign) / post_vz_toward, 0.06, 0.38)
	var intercept_x: float = clampf(land_xz.x + post_vx * lookahead, -1.65, 1.65)
	var intercept_depth: float = clampf(land_xz.y * side_sign + post_vz_toward * lookahead + 0.38 + depth_bias * 0.4, 1.50, 2.70)
	return Vector2(intercept_x, intercept_depth * side_sign)


static func build_serve_request(ai_state: PlayerFootworkState, point_index: int, difficulty: float = 0.75) -> ShotRequest:
	var side_sign: float = 1.0 if ai_state.side == TableSpec.CourtSide.PLAYER else -1.0
	var out_dir_z: float = -side_sign
	var req: ShotRequest = ShotRequest.new()
	req.striker = ai_state.side
	req.contact_position = Vector3(clampf(ai_state.position_xz.x + 0.14 * side_sign, -0.65, 0.65), TableSpec.TABLE_HEIGHT + 0.24, 1.48 * side_sign)
	req.in_sweet_spot = true
	req.balance = 1.0
	req.auto_racket_angle = true
	var variant: int = posmod(point_index, 3)
	match variant:
		0:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.20
			req.sidespin_input = 0.90 * side_sign
			req.stroke_speed = lerpf(0.60, 0.88, difficulty)
			req.stroke_distance = 0.35
			req.target_xz = Vector2(-0.30 * side_sign, out_dir_z * 0.62)
		1:
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.92
			req.sidespin_input = -0.35 * side_sign
			req.stroke_speed = lerpf(0.55, 0.85, difficulty)
			req.stroke_distance = 0.18
			req.target_xz = Vector2(0.24 * side_sign, out_dir_z * 0.52)
		_:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = -0.55 * side_sign
			req.stroke_speed = lerpf(0.68, 0.94, difficulty)
			req.stroke_distance = 0.88
			req.target_xz = Vector2(-0.38 * side_sign, out_dir_z * 1.12)
	return req


static func _build_return_request(
	ai_state: PlayerFootworkState,
	ball: BallState,
	reach: StrikeReachEval,
	variation: int,
	difficulty: float,
	side_sign: float,
	opponent_pos_xz: Vector2 = Vector2.ZERO,
	ai_rubber: RubberProfile = null
) -> ShotRequest:
	var out_dir_z: float = -side_sign
	var style: RubberProfile.Archetype = ai_rubber.archetype if ai_rubber != null else RubberProfile.Archetype.ALL_ROUND
	var req: ShotRequest = ShotRequest.new()
	req.striker = ai_state.side
	req.contact_position = ball.position
	req.incoming_velocity = ball.velocity
	req.incoming_spin = ball.spin
	req.balance = reach.effective_balance
	req.in_sweet_spot = reach.in_sweet_spot
	req.rubber = ai_rubber
	req.auto_racket_angle = true

	var incoming_top := TableSpec.topspin_along_travel(ball.spin, side_sign)
	var incoming_side := TableSpec.sidespin_right_rate(ball.spin)
	var pattern := _choose_pattern(ball, reach.effective_balance, ai_state.stance, style, incoming_top, variation)
	var open_x := lerpf(0.32, 0.52, difficulty)
	var aim_x := open_x if variation % 2 == 0 else -open_x
	var aim_depth := 0.88
	if absf(opponent_pos_xz.x) > 0.30:
		aim_x = -signf(opponent_pos_xz.x) * open_x
	elif variation == 3:
		aim_x = clampf(opponent_pos_xz.x + 0.08 * side_sign, -0.38, 0.38)

	var counter_side := clampf(-incoming_side / 420.0, -0.38, 0.38)
	match pattern:
		ReturnPattern.CHOP:
			req.mode = TableSpec.ShotMode.CHOP
			req.topspin_input = -0.92
			req.sidespin_input = counter_side * 0.65
			req.stroke_speed = lerpf(0.50, 0.80, difficulty)
			aim_depth = 0.98
		ReturnPattern.SHORT_PUSH, ReturnPattern.DEEP_PUSH:
			var short := pattern == ReturnPattern.SHORT_PUSH or absf(opponent_pos_xz.y) > 2.05
			req.mode = TableSpec.ShotMode.PUSH
			req.stroke_distance = 0.18 if short else 0.82
			req.topspin_input = -0.87 if short else -0.96
			req.sidespin_input = counter_side * 0.35
			req.stroke_speed = lerpf(0.42, 0.76, difficulty)
			aim_depth = StrokeProfile.push_depth(req.stroke_distance)
			aim_x *= 0.85
		ReturnPattern.BLOCK, ReturnPattern.SMASH:
			req.mode = TableSpec.ShotMode.FLAT_HIT
			req.stroke_speed = lerpf(0.68, 0.86, difficulty) if pattern == ReturnPattern.SMASH else lerpf(0.29, 0.46, difficulty)
			aim_depth = 0.94 if pattern == ReturnPattern.SMASH else 0.72
			aim_x *= 0.82
		_:
			req.mode = TableSpec.ShotMode.DRIVE
			var tacky := style == RubberProfile.Archetype.TACKY_LOOPER
			req.topspin_input = lerpf(0.78, 1.0, difficulty) if tacky else lerpf(0.54, 0.86, difficulty)
			req.stroke_speed = lerpf(0.40, 0.63, difficulty)
			if pattern == ReturnPattern.SIDE_LOOP:
				req.sidespin_input = clampf(counter_side + signf(aim_x) * 0.70, -0.88, 0.88)
				req.topspin_input *= 0.75
				req.stroke_speed *= 0.90
				aim_x *= 0.72
				aim_depth = 0.76
			else:
				req.sidespin_input = counter_side
				aim_depth = 0.98
	req.target_xz = Vector2(aim_x, aim_depth * out_dir_z)

	var clamped_diff := clampf(difficulty, 0.2, 1.0)
	var err_scale := (1.0 - clamped_diff) / 0.8
	var timing_sign := 1.0 if variation % 2 == 0 else -1.0
	var yaw_sign := 1.0 if variation % 3 == 0 else -1.0
	var pitch_sign := 1.0 if variation % 4 < 2 else -1.0
	req.timing_error = err_scale * 0.14 * timing_sign
	req.face_angle_error_deg = Vector2(yaw_sign * err_scale * 5.2, pitch_sign * err_scale * 2.4)
	return req


static func _choose_pattern(
	ball: BallState,
	balance: float,
	stance: TableSpec.Stance,
	style: RubberProfile.Archetype,
	incoming_top: float,
	variation: int
) -> ReturnPattern:
	var height := ball.position.y - TableSpec.TABLE_HEIGHT
	if stance == TableSpec.Stance.PUSH:
		return ReturnPattern.SHORT_PUSH if variation % 2 == 0 else ReturnPattern.DEEP_PUSH
	if style == RubberProfile.Archetype.LONG_PIPS_CHOPPER and incoming_top > 90.0:
		return ReturnPattern.CHOP
	if balance >= 0.62 and height >= 0.35:
		return ReturnPattern.SMASH
	if style == RubberProfile.Archetype.SPEED_SMASHER and height >= 0.20 and incoming_top >= -90.0:
		return ReturnPattern.SMASH
	if incoming_top > 180.0 and (balance < 0.68 or variation == 4):
		return ReturnPattern.CHOP
	if style == RubberProfile.Archetype.LONG_PIPS_CHOPPER and incoming_top >= 0.0 and variation <= 3:
		return ReturnPattern.CHOP
	if incoming_top > -55.0 and height >= 0.14 and balance >= 0.62 and variation in [0, 3]:
		return ReturnPattern.BLOCK
	if variation in [1, 5] and balance >= 0.58:
		return ReturnPattern.SIDE_LOOP
	return ReturnPattern.LOOP


static func solve_return(req: ShotRequest, difficulty: float, config: GameConfig = null) -> ShotResult:
	if config != null:
		req.ball_speed_mult = config.ball_speed_mult_for_request(req)
	var planned := ShotSolver.solve(req)
	if difficulty < 0.65 or _lands_on_receiver_side(req, planned):
		return planned

	var mode := req.mode
	var topspin := req.topspin_input
	var sidespin := req.sidespin_input
	var speed := req.stroke_speed
	var distance := req.stroke_distance
	var target := req.target_xz
	var speed_mult := req.ball_speed_mult

	var out_sign := -1.0 if req.striker == TableSpec.CourtSide.PLAYER else 1.0
	var incoming_top := TableSpec.topspin_along_travel(req.incoming_spin, -out_sign)
	if mode == TableSpec.ShotMode.CHOP or (mode != TableSpec.ShotMode.PUSH and incoming_top < -90.0):
		req.mode = TableSpec.ShotMode.DRIVE
		req.topspin_input = 0.74
		req.stroke_speed = 0.44
	else:
		req.mode = TableSpec.ShotMode.PUSH if mode == TableSpec.ShotMode.PUSH else TableSpec.ShotMode.CHOP
		req.topspin_input = -0.78
		req.stroke_speed = 0.48
	req.sidespin_input = 0.0
	req.stroke_distance = 0.56
	req.target_xz = Vector2(target.x * 0.42, out_sign * 0.82)
	if config != null:
		req.ball_speed_mult = config.ball_speed_mult_for_request(req)
	var safer := ShotSolver.solve(req)
	if _lands_on_receiver_side(req, safer):
		return safer

	req.mode = mode
	req.topspin_input = topspin
	req.sidespin_input = sidespin
	req.stroke_speed = speed
	req.stroke_distance = distance
	req.target_xz = target
	req.ball_speed_mult = speed_mult
	return planned


static func _lands_on_receiver_side(req: ShotRequest, res: ShotResult) -> bool:
	var out_sign := -1.0 if req.striker == TableSpec.CourtSide.PLAYER else 1.0
	var landing := res.expected_landing_xz
	return (
		res.net_clearance > 0.0
		and landing.y * out_sign > 0.0
		and TableSpec.is_within_table_xz(landing.x, landing.y)
	)
