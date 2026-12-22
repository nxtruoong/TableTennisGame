extends SceneTree

var game
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _button(pressed: bool, button: MouseButton = MOUSE_BUTTON_XBUTTON1) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = root.get_visible_rect().size * Vector2(0.5, 0.35)
	event.pressed = pressed
	root.push_input(event, true)


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func _run() -> void:
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	game = load("res://scenes/spin_visualizer.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	game._set_court_mode(game.CourtMode.PRACTICE)
	game._set_player_stance(TableSpec.Stance.FOREHAND)
	game._game_config.set_timing_strictness_level(10)
	var ball: BallState = game._ball_state
	ball.position = Vector3(0.48, 0.98, 1.35)
	ball.velocity = Vector3(0, -0.2, 7)
	ball.spin = Vector3.ZERO
	_button(true)
	for i in 50:
		game._step_interactive_players(1.0 / 120.0)
	_check(game._preparation > 0.99 and game._ball_state == ball, "Charge without volley")
	_button(false)
	ball.bounces_player_side = 1
	game._step_interactive_players(1.0 / 120.0)
	_check(game._ball_state == ball and game._preparation == 0, "Release cancels")
	_button(true)
	game._step_interactive_players(1.0 / 120.0)
	_check(game._ball_state == ball, "Holding inside the strike zone never hits")
	for i in 60:
		game._step_interactive_players(1.0 / 120.0)
	_check(game._ball_state == ball, "A full charge inside the zone never hits")
	_button(false)
	_check(game._ball_state != ball and game._last_request.mode == TableSpec.ShotMode.CHOP, "Release commits a chop")
	print(game._last_player_shot_label)
	_check(game._last_result.quality == TableSpec.ShotQuality.SWEET_SPOT, "Releasing on the timing line earns Sweet Spot")
	_check(game._player_contact_marker.visible, "Contact marker appears on a human strike")
	_check(is_equal_approx(game._player_contact_marker.position.distance_to(ball.position), TableSpec.BALL_RADIUS),
		"Marker lies on the ball surface")
	_check(game._player_contact_label.text.contains("CHOP") and game._player_contact_label.visible,
		"Contact timing popup appears on the same release")
	game._ball_state = ball
	game._player_hit_cooldown = 0.0
	ball.position.z = 1.10
	ball.velocity.y = 1.4
	_button(true)
	_button(false)
	_check(game._ball_state != ball and game._last_result.quality == TableSpec.ShotQuality.EARLY,
		"Early release from inside the reach zone keeps its timing error")
	game._ball_state = ball
	ball.position.z = 1.35
	ball.velocity.y = -0.2
	game._player_hit_cooldown = 0.0
	game._set_player_stance(TableSpec.Stance.PUSH)
	_button(true)
	_button(false)
	_check(game._ball_state != ball and game._last_request.mode == TableSpec.ShotMode.PUSH, "Press and release again for push")
	var camera: Camera3D = game._camera
	var target_xz := Vector2(0.31, -0.86)
	game._update_mouse_aim(camera.unproject_position(Vector3(target_xz.x, TableSpec.TABLE_HEIGHT, target_xz.y)))
	_check(game._aim_target_xz.distance_to(target_xz) < 0.005, "Mouse ray points to the same target on the table")
	game._fire_ball_machine_feed()
	_check(game._aim_target_xz.distance_to(target_xz) < 0.005 and absf(game._target_marker.position.x - target_xz.x) < 0.005,
		"Opponent feed does not move the aim ring")
	game._set_player_stance(TableSpec.Stance.FOREHAND)
	game._player_hit_cooldown = 0.0
	game._ball_state = BallState.new()
	ball = game._ball_state
	ball.last_hit_by = TableSpec.CourtSide.OPPONENT
	ball.position = Vector3(0.48, 1.05, -1.25)
	ball.velocity = Vector3(0, 1.05, 5.5)
	_button(true)
	_button(true, MOUSE_BUTTON_RIGHT)
	for frame in 120:
		game._step_ball_once()
		game._step_ball_once()
		game._step_interactive_players(1.0 / 120.0)
		if game._ball_state.position.z >= 1.34:
			break
	_check(game._ball_state.last_hit_by == TableSpec.CourtSide.OPPONENT and game._ball_state.bounces_player_side == 1,
		"Held chord does not auto-hit on a moving feed")
	_button(false, MOUSE_BUTTON_RIGHT)
	var return_ball: BallState = game._ball_state
	_check(return_ball.last_hit_by == TableSpec.CourtSide.PLAYER and game._last_request.sidespin_input > 0.0,
		"First release strikes with the full held chord")
	_check(game._player_contact_label.text.contains("ms after bounce"), "Timing popup reports elapsed time after bounce")
	_button(false)
	_check(game._ball_state == return_ball, "Releasing remaining buttons cannot strike again")
	if "--capture-contact" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.save_png(OS.get_environment("TEMP").path_join("tt-release-contact.png"))
	await create_timer(0.9).timeout
	game.queue_free()
	await process_frame
	print("Held contact failures ", failures)
	quit(failures)
