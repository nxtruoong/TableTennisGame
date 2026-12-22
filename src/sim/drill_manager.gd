class_name DrillManager
extends RefCounted

enum DrillType {
	SINGLE_TOPSPIN,
	SINGLE_BACKSPIN_CHOP,
	SINGLE_LEFT_SIDESPIN,
	SINGLE_RIGHT_SIDESPIN,
	SINGLE_TOP_RIGHT_SIDE,
	SINGLE_TOP_LEFT_SIDE,
	SINGLE_CHOP_SIDESPIN,
	SINGLE_SHORT_PUSH,
	SINGLE_LONG_PUSH,
	SINGLE_FLAT_COUNTER,
	SINGLE_HIGH_SMASH_LOB,
	COMBO_FALKENBERG,
	COMBO_SHORT_LONG_LOOP,
	COMBO_SIDESPIN_MIX,
	COMBO_ATTACK_DEFEND,
	COMBO_ALL_SHOTS_MIX,
}

var active_drill: DrillType = DrillType.SINGLE_TOPSPIN
var step_index: int = 0
var attempts: int = 0
var clean_returns: int = 0
var sweet_returns: int = 0
var streak: int = 0
var best_streak: int = 0
var last_cue: String = "1-Shot: Topspin Loop"


static func all_single_drills() -> Array[DrillType]:
	return [
		DrillType.SINGLE_TOPSPIN,
		DrillType.SINGLE_BACKSPIN_CHOP,
		DrillType.SINGLE_LEFT_SIDESPIN,
		DrillType.SINGLE_RIGHT_SIDESPIN,
		DrillType.SINGLE_TOP_RIGHT_SIDE,
		DrillType.SINGLE_TOP_LEFT_SIDE,
		DrillType.SINGLE_CHOP_SIDESPIN,
		DrillType.SINGLE_SHORT_PUSH,
		DrillType.SINGLE_LONG_PUSH,
		DrillType.SINGLE_FLAT_COUNTER,
		DrillType.SINGLE_HIGH_SMASH_LOB,
	]


static func all_combo_drills() -> Array[DrillType]:
	return [
		DrillType.COMBO_FALKENBERG,
		DrillType.COMBO_SHORT_LONG_LOOP,
		DrillType.COMBO_SIDESPIN_MIX,
		DrillType.COMBO_ATTACK_DEFEND,
		DrillType.COMBO_ALL_SHOTS_MIX,
	]


static func is_combination(drill: DrillType) -> bool:
	return (drill as int) >= (DrillType.COMBO_FALKENBERG as int)


func set_drill(drill: DrillType) -> void:
	active_drill = drill
	step_index = 0
	attempts = 0
	clean_returns = 0
	sweet_returns = 0
	streak = 0
	best_streak = 0
	last_cue = drill_name(drill)


func cycle_drill() -> DrillType:
	var next_idx: int = ((active_drill as int) + 1) % DrillType.size()
	set_drill(next_idx as DrillType)
	return active_drill


func next_feed_request() -> Dictionary:
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.OPPONENT
	req.contact_position = Vector3(0.0, 1.02, -1.32)
	req.incoming_velocity = Vector3(0.0, -0.35, -5.5)
	req.balance = 1.0
	req.timing_error = 0.0
	var cue: String = ""
	var idx: int = step_index
	step_index += 1
	attempts += 1

	if not is_combination(active_drill):
		cue = _populate_single_shot(active_drill, idx, req)
	else:
		match active_drill:
			DrillType.COMBO_FALKENBERG:
				var phase: int = idx % 3
				req.mode = TableSpec.ShotMode.DRIVE
				req.topspin_input = 0.78
				req.stroke_speed = 0.68
				if phase == 0:
					req.target_xz = Vector2(-0.54, 1.02)
					cue = "Falkenberg 1/3: Backhand Corner"
				elif phase == 1:
					req.target_xz = Vector2(-0.46, 0.96)
					cue = "Falkenberg 2/3: Step-Around FH from BH!"
				else:
					req.target_xz = Vector2(0.60, 0.92)
					req.sidespin_input = 0.45
					cue = "Falkenberg 3/3: Explode Wide FH!"

			DrillType.COMBO_SHORT_LONG_LOOP:
				if idx % 2 == 0:
					req.mode = TableSpec.ShotMode.PUSH
					req.topspin_input = -0.92
					req.stroke_distance = 0.16
					req.stroke_speed = 0.78
					req.target_xz = Vector2(0.14, 0.44)
					cue = "Short-Long 1/2: Step In & Push Short Backspin!"
				else:
					req.mode = TableSpec.ShotMode.DRIVE
					req.topspin_input = 0.92
					req.stroke_speed = 0.74
					req.target_xz = Vector2(-0.44, 1.12)
					cue = "Short-Long 2/2: Recover Deep & Counter-Loop!"

			DrillType.COMBO_SIDESPIN_MIX:
				var side_phase: int = idx % 4
				match side_phase:
					0:
						cue = "Sidespin Mix 1/4: " + _populate_single_shot(DrillType.SINGLE_RIGHT_SIDESPIN, idx, req)
					1:
						cue = "Sidespin Mix 2/4: " + _populate_single_shot(DrillType.SINGLE_LEFT_SIDESPIN, idx, req)
					2:
						cue = "Sidespin Mix 3/4: " + _populate_single_shot(DrillType.SINGLE_TOP_RIGHT_SIDE, idx, req)
					_:
						cue = "Sidespin Mix 4/4: " + _populate_single_shot(DrillType.SINGLE_TOP_LEFT_SIDE, idx, req)

			DrillType.COMBO_ATTACK_DEFEND:
				var ad_phase: int = idx % 3
				if ad_phase == 0:
					cue = "Attack-Defend 1/3: " + _populate_single_shot(DrillType.SINGLE_TOPSPIN, idx, req)
				elif ad_phase == 1:
					cue = "Attack-Defend 2/3: " + _populate_single_shot(DrillType.SINGLE_BACKSPIN_CHOP, idx, req)
				else:
					cue = "Attack-Defend 3/3: " + _populate_single_shot(DrillType.SINGLE_HIGH_SMASH_LOB, idx, req)

			_:
				var singles: Array[DrillType] = all_single_drills()
				var pick: DrillType = singles[idx % singles.size()]
				cue = "All-Shots %d/%d: %s" % [(idx % singles.size()) + 1, singles.size(), _populate_single_shot(pick, idx, req)]

	last_cue = cue
	return {
		"request": req,
		"cue": cue,
	}


func _populate_single_shot(shot_type: DrillType, idx: int, req: ShotRequest) -> String:
	var alt_sign: float = 1.0 if (idx % 2 == 0) else -1.0
	match shot_type:
		DrillType.SINGLE_TOPSPIN:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.92
			req.sidespin_input = 0.0
			req.stroke_speed = 0.68
			req.stroke_distance = 0.72
			req.target_xz = Vector2(0.38 * alt_sign, 0.98)
			return "Topspin Loop"
		DrillType.SINGLE_BACKSPIN_CHOP:
			req.mode = TableSpec.ShotMode.CHOP
			req.topspin_input = -0.95
			req.sidespin_input = 0.0
			req.stroke_speed = 0.72
			req.stroke_distance = 0.76
			req.target_xz = Vector2(0.34 * alt_sign, 1.02)
			return "Heavy Backspin Chop"
		DrillType.SINGLE_LEFT_SIDESPIN:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = -0.22
			req.sidespin_input = -1.0
			req.stroke_speed = 0.68
			req.stroke_distance = 0.68
			req.target_xz = Vector2(-0.34 if idx % 2 == 0 else 0.16, 0.94)
			return "Left Sidespin Curve"
		DrillType.SINGLE_RIGHT_SIDESPIN:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = -0.22
			req.sidespin_input = 1.0
			req.stroke_speed = 0.68
			req.stroke_distance = 0.68
			req.target_xz = Vector2(0.34 if idx % 2 == 0 else -0.16, 0.94)
			return "Right Sidespin Curve"
		DrillType.SINGLE_TOP_RIGHT_SIDE:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = 0.95
			req.stroke_speed = 0.72
			req.stroke_distance = 0.74
			req.target_xz = Vector2(0.42 if idx % 2 == 0 else -0.12, 0.96)
			return "Topspin + Right Sidespin"
		DrillType.SINGLE_TOP_LEFT_SIDE:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = -0.95
			req.stroke_speed = 0.72
			req.stroke_distance = 0.74
			req.target_xz = Vector2(-0.42 if idx % 2 == 0 else 0.12, 0.96)
			return "Topspin + Left Sidespin"
		DrillType.SINGLE_CHOP_SIDESPIN:
			req.mode = TableSpec.ShotMode.CHOP
			req.topspin_input = -0.92
			req.sidespin_input = 0.85 * alt_sign
			req.stroke_speed = 0.72
			req.stroke_distance = 0.76
			req.target_xz = Vector2(0.32 * alt_sign, 1.02)
			return "Backspin + Sidespin Chop"
		DrillType.SINGLE_SHORT_PUSH:
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.92
			req.sidespin_input = 0.0
			req.stroke_distance = 0.16
			req.stroke_speed = 0.78
			req.target_xz = Vector2(0.16 * alt_sign, 0.44)
			return "Short Ghost Push"
		DrillType.SINGLE_LONG_PUSH:
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.88
			req.sidespin_input = 0.0
			req.stroke_distance = 0.88
			req.stroke_speed = 0.76
			req.target_xz = Vector2(0.34 * alt_sign, 1.12)
			return "Deep Long Push"
		DrillType.SINGLE_FLAT_COUNTER:
			req.mode = TableSpec.ShotMode.FLAT_HIT
			req.topspin_input = 0.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.72
			req.stroke_distance = 0.70
			req.target_xz = Vector2(0.36 * alt_sign, 0.98)
			return "Fast Flat Counter"
		_:
			req.contact_position = Vector3(0.0, 1.26, -1.52)
			req.mode = TableSpec.ShotMode.CHOP
			req.topspin_input = -0.10
			req.sidespin_input = 0.0
			req.stroke_speed = 0.30
			req.stroke_distance = 0.55
			req.target_xz = Vector2(0.18 * alt_sign, 0.68)
			return "High Lob - Kill Smash!"


func record_return(quality: TableSpec.ShotQuality) -> void:
	var good: bool = (
		quality == TableSpec.ShotQuality.SWEET_SPOT
		or quality == TableSpec.ShotQuality.CLEAN
	)
	if good:
		clean_returns += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
		if quality == TableSpec.ShotQuality.SWEET_SPOT:
			sweet_returns += 1
	else:
		streak = 0


func record_miss() -> void:
	streak = 0


func rating_label() -> String:
	if best_streak >= 10 and sweet_returns >= 5:
		return "GOLD"
	if best_streak >= 6 and clean_returns >= 6:
		return "SILVER"
	if best_streak >= 3:
		return "BRONZE"
	return "TRAINING"


static func drill_name(drill: DrillType) -> String:
	match drill:
		DrillType.SINGLE_TOPSPIN:
			return "1-Shot: Topspin Loop"
		DrillType.SINGLE_BACKSPIN_CHOP:
			return "1-Shot: Heavy Backspin Chop"
		DrillType.SINGLE_LEFT_SIDESPIN:
			return "1-Shot: Left Sidespin Curve"
		DrillType.SINGLE_RIGHT_SIDESPIN:
			return "1-Shot: Right Sidespin Curve"
		DrillType.SINGLE_TOP_RIGHT_SIDE:
			return "1-Shot: Topspin + Right Sidespin"
		DrillType.SINGLE_TOP_LEFT_SIDE:
			return "1-Shot: Topspin + Left Sidespin"
		DrillType.SINGLE_CHOP_SIDESPIN:
			return "1-Shot: Backspin + Sidespin Chop"
		DrillType.SINGLE_SHORT_PUSH:
			return "1-Shot: Short Ghost Push"
		DrillType.SINGLE_LONG_PUSH:
			return "1-Shot: Deep Long Push"
		DrillType.SINGLE_FLAT_COUNTER:
			return "1-Shot: Fast Flat Counter"
		DrillType.SINGLE_HIGH_SMASH_LOB:
			return "1-Shot: High Lob (Smash)"
		DrillType.COMBO_FALKENBERG:
			return "Combo: Falkenberg Footwork"
		DrillType.COMBO_SHORT_LONG_LOOP:
			return "Combo: Short Push -> Deep Loop"
		DrillType.COMBO_SIDESPIN_MIX:
			return "Combo: Left & Right Sidespin Mix"
		DrillType.COMBO_ATTACK_DEFEND:
			return "Combo: Loop -> Chop -> High Smash"
		DrillType.COMBO_ALL_SHOTS_MIX:
			return "Combo: All Shot Types Mix"
	return "1-Shot: Topspin Loop"
