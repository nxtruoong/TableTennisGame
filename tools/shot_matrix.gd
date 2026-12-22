extends SceneTree


func _init() -> void:
	var strokes: Array[Dictionary] = [
		{
			"name": "DRIVE",
			"mode": TableSpec.ShotMode.DRIVE,
			"top": 0.85,
			"speed": 0.58,
			"dist": 0.70,
			"target": Vector2(0.0, -1.05),
			"heights": [
				{"label": "low_fall", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.08, 1.95), "vin": Vector3(0.0, -1.35, 6.2), "spin": 120.0},
				{"label": "apex", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.24, 1.25), "vin": Vector3(0.0, 0.0, 7.0), "spin": 120.0},
				{"label": "high", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.46, 1.05), "vin": Vector3(0.0, 0.20, 7.0), "spin": 120.0},
			],
		},
		{
			"name": "CHOP",
			"mode": TableSpec.ShotMode.CHOP,
			"top": -0.90,
			"speed": 0.72,
			"dist": 0.65,
			"target": Vector2(0.0, -0.95),
			"heights": [
				{"label": "low_fall", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.06, 1.85), "vin": Vector3(0.0, -1.30, 8.5), "spin": 260.0},
				{"label": "apex", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.22, 1.45), "vin": Vector3(0.0, 0.0, 9.0), "spin": 260.0},
				{"label": "high", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.42, 1.25), "vin": Vector3(0.0, 0.25, 9.0), "spin": 260.0},
			],
		},
		{
			"name": "PUSH",
			"mode": TableSpec.ShotMode.PUSH,
			"top": -0.75,
			"speed": 0.55,
			"dist": 0.55,
			"target": Vector2(0.0, -0.80),
			"heights": [
				{"label": "low_fall", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.09, 1.35), "vin": Vector3(0.0, -0.90, 4.8), "spin": -120.0},
				{"label": "apex", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.18, 1.05), "vin": Vector3(0.0, 0.0, 5.2), "spin": -120.0},
				{"label": "high", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.36, 0.95), "vin": Vector3(0.0, 0.20, 5.2), "spin": -120.0},
			],
		},
		{
			"name": "FLAT_HIT",
			"mode": TableSpec.ShotMode.FLAT_HIT,
			"top": 0.0,
			"speed": 0.70,
			"dist": 0.70,
			"target": Vector2(0.0, -1.05),
			"heights": [
				{"label": "low_fall", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.08, 1.65), "vin": Vector3(0.0, -1.10, 6.0), "spin": 0.0},
				{"label": "apex", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.24, 1.15), "vin": Vector3(0.0, 0.0, 6.5), "spin": 0.0},
				{"label": "high", "pos": Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, 0.95), "vin": Vector3(0.0, 0.20, 6.0), "spin": 0.0},
			],
		},
	]

	var timings: Array[Dictionary] = [
		{"label": "early", "err": -0.24},
		{"label": "clean", "err": 0.0},
		{"label": "late", "err": 0.24},
	]
	var assists: Array[Dictionary] = [
		{"label": "ON", "val": true},
		{"label": "OFF", "val": false},
	]

	print("%-8s %-8s %-5s %-3s | %6s %7s %7s %7s %15s %-5s %-12s" % [
		"STROKE", "HEIGHT", "TIME", "AST", "PITCH", "SPD m/s", "SPINrps", "NET_CLR", "LAND_XZ", "RES", "QUALITY"
	])
	print("-".repeat(98))

	var on_total: int = 0
	var on_in: int = 0
	var off_total: int = 0
	var off_in: int = 0
	var on_clean_total: int = 0
	var on_clean_in: int = 0
	var off_clean_total: int = 0
	var off_clean_in: int = 0

	for s: Dictionary in strokes:
		for h: Dictionary in s["heights"]:
			for t: Dictionary in timings:
				for a: Dictionary in assists:
					var req: ShotRequest = ShotRequest.new()
					req.striker = TableSpec.CourtSide.PLAYER
					req.contact_position = h["pos"]
					req.incoming_velocity = h["vin"]
					req.incoming_spin = TableSpec.spin_for_travel_direction(float(h["spin"]), 0.0, 1.0)
					req.target_xz = s["target"]
					req.mode = s["mode"]
					req.topspin_input = float(s["top"])
					req.stroke_speed = float(s["speed"])
					req.stroke_distance = float(s["dist"])
					req.timing_error = float(t["err"])
					req.auto_racket_angle = bool(a["val"])

					var res: ShotResult = ShotSolver.solve(req)
					var ball: BallState = BallState.new()
					ball.position = req.contact_position
					ball.velocity = res.launch_velocity
					ball.spin = res.launch_spin
					ball.last_hit_by = TableSpec.CourtSide.PLAYER
					var fl: Dictionary = BallPhysics.simulate_until_first_bounce(ball, 2.5, TableSpec.FIXED_DT)

					var is_in: bool = (
						not bool(fl["hit_net"])
						and bool(fl["bounced_on_table"])
						and fl["bounced_side"] == TableSpec.CourtSide.OPPONENT
					)
					var outcome_lbl: String = "IN"
					if not is_in:
						if bool(fl["hit_net"]):
							outcome_lbl = "NET"
						elif bool(fl["bounced_on_table"]) and fl["bounced_side"] == TableSpec.CourtSide.PLAYER:
							outcome_lbl = "OWN"
						else:
							var plane_z: float = (fl["table_plane_xz"] as Vector2).y if bool(fl["crossed_table_plane"]) else (fl["landing_xz"] as Vector2).y
							if plane_z < -TableSpec.HALF_LENGTH:
								outcome_lbl = "LONG"
							else:
								outcome_lbl = "SHORT"

					if bool(a["val"]):
						on_total += 1
						if is_in:
							on_in += 1
						if String(t["label"]) == "clean":
							on_clean_total += 1
							if is_in:
								on_clean_in += 1
					else:
						off_total += 1
						if is_in:
							off_in += 1
						if String(t["label"]) == "clean":
							off_clean_total += 1
							if is_in:
								off_clean_in += 1

					var stroke_lbl: String = "SMASH" if res.is_smash else String(s["name"])
					var spin_rps: float = TableSpec.topspin_along_travel(res.launch_spin, -1.0) / TAU
					var clr_str: String = "%+6.3fm" % res.net_clearance if res.net_clearance > -10.0 else "   N/A "
					var land_xz: Vector2 = res.expected_landing_xz
					var land_str: String = "(%+5.2f,%+6.2f)" % [land_xz.x, land_xz.y]
					var qual_str: String = TableSpec.ShotQuality.keys()[res.quality]

					print("%-8s %-8s %-5s %-3s | %+5.1fd %7.2f %+7.1f %7s %15s %-5s %-12s" % [
						stroke_lbl,
						String(h["label"]),
						String(t["label"]),
						String(a["label"]),
						res.applied_face_pitch_deg,
						res.launch_velocity.length(),
						spin_rps,
						clr_str,
						land_str,
						outcome_lbl,
						qual_str,
					])

	print("-".repeat(98))
	print("Summary: Assist ON = %d/%d IN (clean: %d/%d IN) | Assist OFF = %d/%d IN (clean: %d/%d IN)" % [
		on_in, on_total, on_clean_in, on_clean_total, off_in, off_total, off_clean_in, off_clean_total
	])
	quit(0)
