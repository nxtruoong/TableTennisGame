class_name DrillManager
extends RefCounted

enum DrillType {
	FREE_FEED,
	FALKENBERG,
	SHORT_LONG_LOOP,
	SIDESPIN_HOOK_KICK,
	LOB_KILL_SMASH,
	CHAOS_SURVIVAL,
}

var active_drill: DrillType = DrillType.FREE_FEED
var step_index: int = 0
var attempts: int = 0
var clean_returns: int = 0
var sweet_returns: int = 0
var streak: int = 0
var best_streak: int = 0
var last_cue: String = "Free feed mode"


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
	req.balance = 1.0
	req.timing_error = 0.0
	var cue: String = ""
	var idx: int = step_index
	step_index += 1
	attempts += 1

	match active_drill:
		DrillType.FALKENBERG:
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
				cue = "Falkenberg 3/3: Explosive Sidestep Wide FH!"

		DrillType.SHORT_LONG_LOOP:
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

		DrillType.SIDESPIN_HOOK_KICK:
			var right_side: bool = (idx % 2 == 0)
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.25
			req.sidespin_input = 1.0 if right_side else -1.0
			req.stroke_speed = 0.72
			req.sidestep_tilted = true
			req.target_xz = Vector2(0.56 if right_side else -0.56, 0.90)
			cue = "Sidespin Kick: Counter Right Hook!" if right_side else "Sidespin Kick: Counter Left Fade!"

		DrillType.LOB_KILL_SMASH:
			if idx % 2 == 0:
				req.mode = TableSpec.ShotMode.CHOP
				req.topspin_input = -0.88
				req.stroke_speed = 0.66
				req.target_xz = Vector2(-0.28, 1.04)
				cue = "Lob-Smash 1/2: Loop Heavy Chop!"
			else:
				req.contact_position = Vector3(0.0, 1.24, -1.55)
				req.mode = TableSpec.ShotMode.CHOP
				req.topspin_input = -0.15
				req.stroke_speed = 0.32
				req.target_xz = Vector2(0.18, 0.70)
				cue = "Lob-Smash 2/2: HIGH LOB - KILL SMASH [E]!"

		DrillType.CHAOS_SURVIVAL:
			var pattern: int = (idx * 7 + 3) % 5
			match pattern:
				0:
					req.mode = TableSpec.ShotMode.DRIVE
					req.topspin_input = 0.85
					req.sidespin_input = 0.90
					req.stroke_speed = 0.78
					req.target_xz = Vector2(0.64, 0.88)
					cue = "Chaos: Wide FH Hook (Sidestep/Dive!)"
				1:
					req.mode = TableSpec.ShotMode.DRIVE
					req.topspin_input = 0.85
					req.sidespin_input = -0.90
					req.stroke_speed = 0.78
					req.target_xz = Vector2(-0.64, 0.88)
					cue = "Chaos: Wide BH Fade (Sidestep/Dive!)"
				2:
					req.mode = TableSpec.ShotMode.PUSH
					req.topspin_input = -0.95
					req.stroke_distance = 0.14
					req.stroke_speed = 0.82
					req.target_xz = Vector2(-0.12, 0.42)
					cue = "Chaos: Dead Short Drop!"
				3:
					req.mode = TableSpec.ShotMode.DRIVE
					req.topspin_input = 0.75
					req.stroke_speed = 0.82
					req.target_xz = Vector2(0.08, 1.14)
					cue = "Chaos: Fast Elbow Crossover!"
				_:
					req.mode = TableSpec.ShotMode.CHOP
					req.topspin_input = -0.95
					req.sidespin_input = 0.65
					req.stroke_speed = 0.74
					req.target_xz = Vector2(0.42, 1.06)
					cue = "Chaos: Heavy Corkscrew Chop!"

		_:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.stroke_speed = 0.68
			req.target_xz = Vector2(0.42 if (idx % 2 == 0) else -0.42, 0.96)
			cue = "Free Feed"

	last_cue = cue
	return {
		"request": req,
		"cue": cue,
	}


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
		DrillType.FALKENBERG:
			return "Falkenberg Footwork"
		DrillType.SHORT_LONG_LOOP:
			return "Short-Long Push-Loop"
		DrillType.SIDESPIN_HOOK_KICK:
			return "Sidespin Hook & Kick"
		DrillType.LOB_KILL_SMASH:
			return "Lob & Kill Smash"
		DrillType.CHAOS_SURVIVAL:
			return "Chaos Off-Balance Survival"
		_:
			return "Free Feed"
