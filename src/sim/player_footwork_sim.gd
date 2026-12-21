class_name PlayerFootworkSim
extends RefCounted

const NORMAL_MAX_SPEED: float = 2.95
const AIM_LOCK_MAX_SPEED: float = 2.20
const RECOVERY_MAX_SPEED: float = 1.10
const STUMBLE_MAX_SPEED: float = 0.72
const SIDESTEP_SPEED: float = 5.25
const DIVE_SPEED: float = 7.45

const NORMAL_ACCEL: float = 18.0
const GROUND_DECEL: float = 20.0

const SIDESTEP_DURATION: float = 0.24
const SIDESTEP_COOLDOWN: float = 0.26
const SIDESTEP_TILT_WINDOW: float = 0.42
const SIDESTEP_BALANCE_COST: float = 0.14
const SIDESTEP_FATIGUE_EXTRA_COST: float = 0.12

const DIVE_DURATION: float = 0.26
const DIVE_COOLDOWN: float = 0.75
const DIVE_RECOVERY_DURATION: float = 0.42
const DIVE_BALANCE_COST: float = 0.56

const STUMBLE_DURATION: float = 0.40
const OFF_BALANCE_THRESHOLD: float = 0.38

const WRONG_FOOT_MIN_SPEED: float = 1.80
const WRONG_FOOT_DOT_THRESHOLD: float = -0.55
const WRONG_FOOT_STUN_DURATION: float = 0.22

const BALANCE_RECOVER_IDLE: float = 0.82
const BALANCE_RECOVER_MOVE: float = 0.46
const BALANCE_RECOVER_RECOVERY: float = 0.65

const SPLIT_STEP_DURATION: float = 0.36
const STAMINA_SIDESTEP_COST: float = 0.14
const STAMINA_DIVE_COST: float = 0.34
const STAMINA_STUMBLE_COST: float = 0.12
const STAMINA_RECOVER_IDLE: float = 0.36
const STAMINA_RECOVER_MOVE: float = 0.14
const LOW_STAMINA_THRESHOLD: float = 0.45

const COMFORT_REACH_RADIUS: float = 0.80
const MAX_NORMAL_REACH_RADIUS: float = 1.24
const MAX_DIVE_REACH_RADIUS: float = 1.68
const BASE_SWEET_SPOT_RADIUS: float = 0.28
const TILTED_SWEET_SPOT_RADIUS: float = 0.40

const COURT_MAX_X: float = 1.95
const COURT_MAX_Z: float = 3.25
const TABLE_KEEP_OUT_X: float = TableSpec.HALF_WIDTH + 0.24
const TABLE_KEEP_OUT_Z: float = TableSpec.HALF_LENGTH + 0.30
const SIDELINE_FRONT_Z: float = 0.45


static func create_default(court_side: TableSpec.CourtSide) -> PlayerFootworkState:
	var s: PlayerFootworkState = PlayerFootworkState.new()
	s.side = court_side
	if court_side == TableSpec.CourtSide.PLAYER:
		s.position_xz = Vector2(0.18, 1.84)
		s.facing_yaw_rad = 0.0
	else:
		s.position_xz = Vector2(-0.18, -1.84)
		s.facing_yaw_rad = PI
	return s


static func step(state: PlayerFootworkState, cmd: FootworkInput, dt: float) -> PlayerFootworkState:
	var next: PlayerFootworkState = state.duplicate_state()
	if dt <= 0.0:
		return next

	next.sidestep_cooldown = maxf(0.0, next.sidestep_cooldown - dt)
	next.dive_cooldown = maxf(0.0, next.dive_cooldown - dt)
	next.sidestep_tilt_timer = maxf(0.0, next.sidestep_tilt_timer - dt)
	if next.sidestep_tilt_timer <= 0.0:
		next.sidestep_tilt_dir = 0.0
	next.wrong_footed_timer = maxf(0.0, next.wrong_footed_timer - dt)
	next.split_step_timer = maxf(0.0, next.split_step_timer - dt)
	next.foot_plant_hop_y = maxf(0.0, next.foot_plant_hop_y - 0.36 * dt)

	var move_in: Vector2 = cmd.move_dir_xz
	if move_in.length() > 1.0:
		move_in = move_in.normalized()

	var fwd_z: float = -1.0 if next.side == TableSpec.CourtSide.PLAYER else 1.0
	var right_x: float = 1.0 if next.side == TableSpec.CourtSide.PLAYER else -1.0

	var to_aim: Vector2 = cmd.aim_target_xz - next.position_xz
	if to_aim.length_squared() > 0.04:
		var raw_yaw: float = atan2(-to_aim.x, -to_aim.y)
		var base_yaw: float = 0.0 if next.side == TableSpec.CourtSide.PLAYER else PI
		var yaw_diff: float = wrapf(raw_yaw - base_yaw, -PI, PI)
		next.facing_yaw_rad = base_yaw + clampf(yaw_diff, -0.45, 0.45)

	if (
		cmd.trigger_split_step
		and (next.tier == PlayerFootworkState.Tier.IDLE or (next.tier == PlayerFootworkState.Tier.NORMAL_STEP and next.velocity_xz.length() < 1.25))
		and next.balance >= 0.65
		and next.split_step_timer <= 0.05
	):
		next.split_step_timer = SPLIT_STEP_DURATION
		next.foot_plant_hop_y = 0.055

	var stamina_scale: float = (
		lerpf(0.58, 1.0, next.stamina / LOW_STAMINA_THRESHOLD)
		if next.stamina < LOW_STAMINA_THRESHOLD
		else 1.0
	)
	var sidestep_spd_eff: float = (
		SIDESTEP_SPEED
		* (1.10 if next.split_step_timer > 0.0 else 1.0)
		* (lerpf(0.86, 1.0, next.stamina / LOW_STAMINA_THRESHOLD) if next.stamina < LOW_STAMINA_THRESHOLD else 1.0)
	)

	if cmd.trigger_dive and next.dive_cooldown <= 0.0 and next.tier != PlayerFootworkState.Tier.DIVE and next.tier != PlayerFootworkState.Tier.STUMBLE:
		var dive_dir: Vector2 = move_in.normalized() if move_in.length() > 0.1 else Vector2(right_x, 0.0)
		next.tier = PlayerFootworkState.Tier.DIVE
		next.tier_timer = DIVE_DURATION
		next.dive_cooldown = DIVE_COOLDOWN
		next.burst_dir_xz = dive_dir
		next.velocity_xz = dive_dir * DIVE_SPEED
		next.balance = maxf(0.12, next.balance - DIVE_BALANCE_COST)
		next.stamina = maxf(0.08, next.stamina - STAMINA_DIVE_COST)
		next.foot_plant_hop_y = 0.065
		next.sidestep_tilt_timer = 0.0
		next.sidestep_tilt_dir = 0.0
	elif (
		cmd.trigger_sidestep
		and next.sidestep_cooldown <= 0.0
		and (next.tier == PlayerFootworkState.Tier.IDLE or next.tier == PlayerFootworkState.Tier.NORMAL_STEP)
	):
		var side_dir: Vector2 = move_in.normalized() if move_in.length() > 0.1 else Vector2(right_x, 0.0)
		next.tier = PlayerFootworkState.Tier.SIDESTEP
		next.tier_timer = SIDESTEP_DURATION
		next.sidestep_cooldown = SIDESTEP_COOLDOWN
		next.burst_dir_xz = side_dir
		next.velocity_xz = side_dir * sidestep_spd_eff
		var base_cost: float = SIDESTEP_BALANCE_COST * (0.70 if next.split_step_timer > 0.0 else 1.0)
		var cost: float = base_cost + (SIDESTEP_FATIGUE_EXTRA_COST if next.balance < 0.62 else 0.0)
		next.balance = maxf(0.18, next.balance - cost)
		next.stamina = maxf(0.08, next.stamina - STAMINA_SIDESTEP_COST)
		next.foot_plant_hop_y = 0.045
		var local_side_x: float = side_dir.x * right_x
		if absf(local_side_x) >= 0.45:
			next.sidestep_tilt_timer = SIDESTEP_TILT_WINDOW
			next.sidestep_tilt_dir = signf(local_side_x)
		if next.balance < OFF_BALANCE_THRESHOLD:
			next.tier = PlayerFootworkState.Tier.STUMBLE
			next.tier_timer = STUMBLE_DURATION
			next.stamina = maxf(0.08, next.stamina - STAMINA_STUMBLE_COST)
			next.sidestep_tilt_timer = 0.0

	match next.tier:
		PlayerFootworkState.Tier.DIVE:
			next.tier_timer -= dt
			var progress: float = 1.0 - clampf(next.tier_timer / DIVE_DURATION, 0.0, 1.0)
			next.velocity_xz = next.burst_dir_xz * lerpf(DIVE_SPEED, DIVE_SPEED * 0.42, progress)
			if next.tier_timer <= 0.0:
				next.tier = PlayerFootworkState.Tier.RECOVERY
				next.tier_timer = DIVE_RECOVERY_DURATION

		PlayerFootworkState.Tier.SIDESTEP:
			next.tier_timer -= dt
			var progress: float = 1.0 - clampf(next.tier_timer / SIDESTEP_DURATION, 0.0, 1.0)
			next.velocity_xz = next.burst_dir_xz * lerpf(sidestep_spd_eff, NORMAL_MAX_SPEED * 0.72, progress)
			if next.tier_timer <= 0.0:
				next.tier = PlayerFootworkState.Tier.NORMAL_STEP if move_in.length() > 0.1 else PlayerFootworkState.Tier.IDLE

		PlayerFootworkState.Tier.RECOVERY:
			next.tier_timer -= dt
			var rec_target: Vector2 = move_in * RECOVERY_MAX_SPEED
			next.velocity_xz = next.velocity_xz.move_toward(rec_target, GROUND_DECEL * 0.65 * dt)
			next.balance = minf(1.0, next.balance + BALANCE_RECOVER_RECOVERY * stamina_scale * dt)
			next.stamina = minf(1.0, next.stamina + STAMINA_RECOVER_MOVE * dt)
			if next.tier_timer <= 0.0:
				next.tier = PlayerFootworkState.Tier.NORMAL_STEP if move_in.length() > 0.1 else PlayerFootworkState.Tier.IDLE

		PlayerFootworkState.Tier.STUMBLE:
			next.tier_timer -= dt
			var st_target: Vector2 = move_in * STUMBLE_MAX_SPEED
			next.velocity_xz = next.velocity_xz.move_toward(st_target, GROUND_DECEL * 0.55 * dt)
			next.balance = minf(1.0, next.balance + BALANCE_RECOVER_RECOVERY * 0.85 * stamina_scale * dt)
			next.stamina = minf(1.0, next.stamina + STAMINA_RECOVER_MOVE * 0.6 * dt)
			if next.tier_timer <= 0.0:
				next.tier = PlayerFootworkState.Tier.NORMAL_STEP if move_in.length() > 0.1 else PlayerFootworkState.Tier.IDLE

		PlayerFootworkState.Tier.IDLE, PlayerFootworkState.Tier.NORMAL_STEP:
			var prev_speed: float = next.velocity_xz.length()
			if prev_speed >= WRONG_FOOT_MIN_SPEED and move_in.length() > 0.45:
				var reversal_dot: float = next.velocity_xz.normalized().dot(move_in.normalized())
				if reversal_dot <= WRONG_FOOT_DOT_THRESHOLD and next.wrong_footed_timer <= 0.0:
					var severity: float = clampf((prev_speed - WRONG_FOOT_MIN_SPEED) / 2.2, 0.0, 1.0)
					var wf_cost: float = lerpf(0.16, 0.30, severity) * (0.65 if next.split_step_timer > 0.0 else 1.0)
					next.balance = maxf(0.15, next.balance - wf_cost)
					next.wrong_footed_timer = WRONG_FOOT_STUN_DURATION
					if next.balance < OFF_BALANCE_THRESHOLD:
						next.tier = PlayerFootworkState.Tier.STUMBLE
						next.tier_timer = STUMBLE_DURATION
						next.stamina = maxf(0.08, next.stamina - STAMINA_STUMBLE_COST)
						next.sidestep_tilt_timer = 0.0

			if next.tier != PlayerFootworkState.Tier.STUMBLE:
				var max_spd: float = AIM_LOCK_MAX_SPEED if cmd.aim_locked else NORMAL_MAX_SPEED
				if next.split_step_timer > 0.0:
					max_spd *= 1.12
				if next.wrong_footed_timer > 0.0:
					max_spd *= 0.65
				var target_vel: Vector2 = move_in * max_spd
				var split_accel_mult: float = 1.32 if next.split_step_timer > 0.0 else 1.0
				var accel_rate: float = (NORMAL_ACCEL * split_accel_mult * (0.58 if next.wrong_footed_timer > 0.0 else 1.0)) if move_in.length() > 0.05 else GROUND_DECEL
				next.velocity_xz = next.velocity_xz.move_toward(target_vel, accel_rate * dt)
				if next.velocity_xz.length() > 0.18:
					next.tier = PlayerFootworkState.Tier.NORMAL_STEP
					var rec_rate: float = BALANCE_RECOVER_MOVE * stamina_scale * (0.45 if next.wrong_footed_timer > 0.0 else 1.0)
					next.balance = minf(1.0, next.balance + rec_rate * dt)
					next.stamina = minf(1.0, next.stamina + STAMINA_RECOVER_MOVE * dt)
				else:
					next.tier = PlayerFootworkState.Tier.IDLE
					next.balance = minf(1.0, next.balance + BALANCE_RECOVER_IDLE * stamina_scale * dt)
					next.stamina = minf(1.0, next.stamina + STAMINA_RECOVER_IDLE * dt)

	next.position_xz = _clamp_to_court(next.position_xz + next.velocity_xz * dt, next.side)
	next.body_lean_deg = _compute_body_lean(next, right_x, fwd_z)
	next.recommended_action = _select_action(next, cmd.aim_locked, right_x, fwd_z)
	return next


static func stance_zone_profile(
	stance: TableSpec.Stance,
	is_dive: bool,
	sidestep_tilted: bool,
	sidestep_tilt_dir: float
) -> Dictionary:
	var zone_center_local: Vector2 = Vector2(0.34, 0.42)
	var zone_radii_xz: Vector2 = Vector2(0.56, 0.72)
	var sweet_center_local: Vector2 = Vector2(0.36, 0.50)
	var sweet_radii_xz: Vector2 = Vector2(0.28, 0.28)

	match stance:
		TableSpec.Stance.BACKHAND:
			zone_center_local = Vector2(-0.30, 0.44)
			zone_radii_xz = Vector2(0.54, 0.70)
			sweet_center_local = Vector2(-0.30, 0.50)
			sweet_radii_xz = Vector2(0.26, 0.26)
			if sidestep_tilted:
				sweet_radii_xz = Vector2(0.38, 0.34)
				sweet_center_local.x += sidestep_tilt_dir * 0.16
		TableSpec.Stance.PUSH:
			zone_center_local = Vector2(0.0, 0.52)
			zone_radii_xz = Vector2(0.96, 0.76)
			sweet_center_local = Vector2(0.0, 0.54)
			sweet_radii_xz = Vector2(0.54, 0.30)
			if sidestep_tilted:
				sweet_radii_xz = Vector2(0.66, 0.36)
				sweet_center_local.x += sidestep_tilt_dir * 0.14
		_:
			if sidestep_tilted:
				sweet_radii_xz = Vector2(0.40, 0.36)
				sweet_center_local.x += sidestep_tilt_dir * 0.16

	if is_dive:
		zone_radii_xz *= 1.48

	return {
		"zone_center_local": zone_center_local,
		"zone_radii_xz": zone_radii_xz,
		"sweet_center_local": sweet_center_local,
		"sweet_radii_xz": sweet_radii_xz,
	}


static func evaluate_contact(state: PlayerFootworkState, ball_pos: Vector3) -> StrikeReachEval:
	var eval: StrikeReachEval = StrikeReachEval.new()
	var fwd_z: float = -1.0 if state.side == TableSpec.CourtSide.PLAYER else 1.0
	var right_x: float = 1.0 if state.side == TableSpec.CourtSide.PLAYER else -1.0

	var ball_xz: Vector2 = Vector2(ball_pos.x, ball_pos.z)
	var delta_world: Vector2 = ball_xz - state.position_xz
	var local_x: float = delta_world.x * right_x
	var is_dive: bool = state.tier == PlayerFootworkState.Tier.DIVE

	eval.stance = state.stance
	eval.sidestep_tilted = state.sidestep_tilt_timer > 0.0
	match state.stance:
		TableSpec.Stance.FOREHAND:
			eval.is_backhand = false
		TableSpec.Stance.BACKHAND:
			eval.is_backhand = true
		TableSpec.Stance.PUSH:
			eval.is_backhand = local_x < -0.04

	var profile: Dictionary = stance_zone_profile(state.stance, is_dive, eval.sidestep_tilted, state.sidestep_tilt_dir)
	var zone_local: Vector2 = profile["zone_center_local"] as Vector2
	var zone_radii: Vector2 = profile["zone_radii_xz"] as Vector2
	var sweet_local: Vector2 = profile["sweet_center_local"] as Vector2
	var sweet_radii: Vector2 = profile["sweet_radii_xz"] as Vector2

	eval.strike_zone_center_xz = state.position_xz + Vector2(zone_local.x * right_x, zone_local.y * fwd_z)
	eval.strike_zone_radius_xz = zone_radii
	eval.sweet_spot_center_xz = state.position_xz + Vector2(sweet_local.x * right_x, sweet_local.y * fwd_z)
	eval.sweet_spot_radius_xz = sweet_radii

	var zone_delta: Vector2 = ball_xz - eval.strike_zone_center_xz
	var norm_zone_dist: float = Vector2(
		zone_delta.x / maxf(zone_radii.x, 0.01),
		zone_delta.y / maxf(zone_radii.y, 0.01)
	).length()
	var sweet_delta: Vector2 = ball_xz - eval.sweet_spot_center_xz
	var norm_sweet_dist: float = Vector2(
		sweet_delta.x / maxf(sweet_radii.x, 0.01),
		sweet_delta.y / maxf(sweet_radii.y, 0.01)
	).length()

	eval.reach_distance = delta_world.length()
	eval.comfort_radius = COMFORT_REACH_RADIUS
	eval.max_reach_radius = MAX_DIVE_REACH_RADIUS if is_dive else MAX_NORMAL_REACH_RADIUS

	var height_ok: bool = ball_pos.y >= 0.35 and ball_pos.y <= 1.95
	eval.reachable = height_ok and norm_zone_dist <= 1.0
	eval.in_sweet_spot = (
		eval.reachable
		and norm_sweet_dist <= 1.0
		and state.balance >= 0.55
		and state.tier != PlayerFootworkState.Tier.STUMBLE
	)

	var rim_cost: float = 0.0
	if norm_zone_dist > 0.78:
		var over: float = clampf((norm_zone_dist - 0.78) / 0.22, 0.0, 1.0)
		var wf_extra: float = 0.14 if state.wrong_footed_timer > 0.0 else 0.0
		var fatigue_extra: float = 0.09 if state.stamina < LOW_STAMINA_THRESHOLD else 0.0
		rim_cost = over * 0.48 + wf_extra + fatigue_extra
	var dive_cost: float = 0.0
	if is_dive and norm_zone_dist > 0.50:
		var dive_over: float = clampf((norm_zone_dist - 0.50) / 0.50, 0.0, 1.0)
		dive_cost = dive_over * 0.26
	eval.stretch_balance_cost = maxf(rim_cost, dive_cost)

	eval.effective_balance = clampf(state.balance - eval.stretch_balance_cost, 0.05, 1.0)
	eval.triggers_stumble = eval.effective_balance < OFF_BALANCE_THRESHOLD
	return eval


static func apply_contact_result(state: PlayerFootworkState, eval: StrikeReachEval) -> PlayerFootworkState:
	var next: PlayerFootworkState = state.duplicate_state()
	next.balance = eval.effective_balance
	next.last_reach_ratio = eval.reach_distance / maxf(eval.comfort_radius, 0.01)
	if eval.triggers_stumble:
		next.tier = PlayerFootworkState.Tier.STUMBLE
		next.tier_timer = STUMBLE_DURATION
		next.sidestep_tilt_timer = 0.0
		next.recommended_action = &"off_balance_stumble"
	return next


static func _clamp_to_court(pos: Vector2, court_side: TableSpec.CourtSide) -> Vector2:
	var cx: float = clampf(pos.x, -COURT_MAX_X, COURT_MAX_X)
	var cz: float = pos.y
	if court_side == TableSpec.CourtSide.PLAYER:
		var min_z: float = TABLE_KEEP_OUT_Z if absf(cx) < TABLE_KEEP_OUT_X else SIDELINE_FRONT_Z
		cz = clampf(cz, min_z, COURT_MAX_Z)
	else:
		var max_z: float = -TABLE_KEEP_OUT_Z if absf(cx) < TABLE_KEEP_OUT_X else -SIDELINE_FRONT_Z
		cz = clampf(cz, -COURT_MAX_Z, max_z)
	return Vector2(cx, cz)


static func _compute_body_lean(state: PlayerFootworkState, right_x: float, fwd_z: float) -> Vector2:
	var local_vx: float = state.velocity_xz.x * right_x
	var local_vf: float = state.velocity_xz.y * fwd_z
	var pitch_deg: float = clampf(local_vf * 3.5, -14.0, 18.0)
	var roll_deg: float = clampf(local_vx * 4.5, -24.0, 24.0)
	match state.tier:
		PlayerFootworkState.Tier.DIVE:
			roll_deg = clampf(local_vx * 4.2, -32.0, 32.0)
			pitch_deg += 8.0
		PlayerFootworkState.Tier.STUMBLE:
			pitch_deg = -14.0
			roll_deg = clampf(local_vx * 5.0, -20.0, 20.0)
	return Vector2(pitch_deg, roll_deg)


static func _select_action(state: PlayerFootworkState, aim_locked: bool, right_x: float, fwd_z: float) -> StringName:
	match state.tier:
		PlayerFootworkState.Tier.DIVE:
			return &"dive_right" if state.burst_dir_xz.x * right_x >= 0.0 else &"dive_left"
		PlayerFootworkState.Tier.SIDESTEP:
			return &"sidestep_right" if state.burst_dir_xz.x * right_x >= 0.0 else &"sidestep_left"
		PlayerFootworkState.Tier.STUMBLE:
			return &"off_balance_stumble"
		PlayerFootworkState.Tier.RECOVERY:
			return &"off_balance_stumble" if state.balance < OFF_BALANCE_THRESHOLD else &"idle_ready"
		PlayerFootworkState.Tier.NORMAL_STEP:
			var lx: float = state.velocity_xz.x * right_x
			var lf: float = state.velocity_xz.y * fwd_z
			if absf(lx) >= absf(lf):
				return &"walk_right" if lx >= 0.0 else &"walk_left"
			return &"walk_forward" if lf >= 0.0 else &"walk_back"
	return &"aim_lock" if aim_locked else &"idle_ready"
