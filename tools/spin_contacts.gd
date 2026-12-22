extends SceneTree


func _init() -> void:
	print("Plastic ball examples, Inaba et al. 2017. Outgoing speeds in km/h")
	for sample: Vector3 in [Vector3(21, 8, -60), Vector3(77, 28, 60), Vector3(42, 24, 100), Vector3(42, 24, 170)]:
		var contact := BallState.new()
		contact.position = Vector3(0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS, -0.5)
		contact.velocity = Vector3(0, -sample.y, -sample.x) / 3.6
		contact.spin = TableSpec.spin_for_travel_direction(sample.z * TAU, 0, -1)
		var event := BallPhysics.step(contact).events[0]
		print("%+4.0f rps   forward %.2f   up %.2f" % [sample.z, -event.table_velocity_out.z * 3.6, event.table_velocity_out.y * 3.6])
	print("Table exit velocity (m/s), same 8 m/s approach")
	for rate in [-400.0, -200.0, 0.0, 200.0, 400.0]:
		var ball := BallState.new()
		ball.position = Vector3(0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.001, -0.5)
		ball.velocity = Vector3(0, -2.5, -8)
		ball.spin = TableSpec.spin_for_travel_direction(rate, 0, -1)
		var post := BallPhysics.step(ball).state
		print("%+4.0f rad/s   forward %.3f   up %.3f" % [rate, -post.velocity.z, post.velocity.y])

	print("Auto angle, incoming 7 m/s. Vertical launch (m/s), spin (rad/s), first bounce depth (m)")
	for mode in [TableSpec.ShotMode.FLAT_HIT, TableSpec.ShotMode.DRIVE, TableSpec.ShotMode.CHOP, TableSpec.ShotMode.PUSH]:
		var req := ShotRequest.new()
		req.mode = mode
		req.contact_position = Vector3(0, 0.98, 1.2)
		req.incoming_velocity = Vector3(0, -0.3, 7)
		req.target_xz = Vector2(0, -0.95)
		if mode == TableSpec.ShotMode.DRIVE:
			req.topspin_input = 0.9
		elif mode != TableSpec.ShotMode.FLAT_HIT:
			req.topspin_input = -0.9
		for rate in [-250.0, 0.0, 250.0]:
			req.incoming_spin = TableSpec.spin_for_travel_direction(rate, 0, 1)
			var shot := ShotSolver.solve(req)
			print("%-9s %+4.0f   up %+.2f   spin %+4.0f   depth %.2f   %s" % [
				TableSpec.ShotMode.keys()[mode], rate, shot.launch_velocity.y,
				TableSpec.topspin_along_travel(shot.launch_spin, -1), -shot.expected_landing_xz.y,
				TableSpec.ShotQuality.keys()[shot.quality]])
	quit()
