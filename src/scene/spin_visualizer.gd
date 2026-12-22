class_name SpinVisualizer
extends Node3D

enum CourtMode {
	SHOWCASE,
	PRACTICE,
	HUMAN_VS_AI,
	AI_VS_AI,
}

const _FOCUS_TIME_SCALE: float = 0.45
const _MAX_TRAIL_POINTS: int = 320
const _AUTO_RESET_DELAY: float = 1.6
const _BEHIND_CAMERA_BODY_ALPHA: float = 0.42
const _SPIN_INPUT_STEP: float = 0.25
const _MACHINE_FEED_DELAY: float = 0.85
const _POINT_RESET_DELAY: float = 2.0
const _CONFIG_FILE_PATH: String = "user://game_config.cfg"
const _FULL_PREPARATION_SEC: float = 0.40

var _court_mode: CourtMode = CourtMode.SHOWCASE
var _game_config: GameConfig = GameConfig.new()
var _ball_state: BallState = BallState.new()
var _player_fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
var _opp_fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
var _rally_state: RallyState = RallyState.new()

var _sim_accumulator: float = 0.0
var _focus_enabled: bool = false
var _hardcore_enabled: bool = false
var _keep_ghost_trail: bool = true
var _camera_index: int = 0
var _current_preset: int = 1
var _post_bounce_timer: float = -1.0
var _point_reset_timer: float = -1.0
var _machine_feed_count: int = 0
var _active_shot_dir_z: float = -1.0
var _last_request: ShotRequest = null
var _last_result: ShotResult = null
var _last_preset_name: String = ""
var _first_bounce_pos: Vector3 = Vector3.ZERO
var _recorded_first_bounce: bool = false
var _last_player_shot_label: String = "Ready"

var _action_index: int = 0
var _manual_topspin: float = 0.0
var _manual_sidespin: float = 0.0
var _is_backhand_preview: bool = false
var _inspect_action_locked: bool = false
var _manual_spin_locked: bool = false
var _last_hud_action: StringName = &""
var _last_hud_tilt: Vector3 = Vector3.ZERO

var _aim_target_xz: Vector2 = Vector2(0.0, -0.95)
var _stroke_charge_active: bool = false
var _preparation: float = 0.0
var _stroke_committed_this_hold: bool = false
var _held_spin_buttons: Dictionary = {
	&"top": false,
	&"back": false,
	&"left": false,
	&"right": false,
	&"flat": false,
}
var _drill_manager: DrillManager = DrillManager.new()
var _aura_spin_phase: float = 0.0
var _queued_dive: bool = false
var _clock_sec: float = 0.0
var _player_hit_cooldown: float = 0.0
var _opp_hit_cooldown: float = 0.0
var _serve_style_index: int = 0
var _ai_difficulty_index: int = 1
var _hitstop_timer: float = 0.0
var _camera_shake_timer: float = 0.0
var _camera_shake_amp: float = 0.0
var _rubber_index: int = 0
var _ai_rubber_index: int = 0
var _queued_split_step: bool = false
var _serve_toss_active: bool = false
var _serve_toss_timer: float = 0.0
var _serve_toss_striker: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER
var _serve_toss_origin: Vector3 = Vector3.ZERO
var _show_zero_spin_ref: bool = true
var _rally_stats: RallyStats = RallyStats.new()
var _replay_buffer: RallyReplayBuffer = RallyReplayBuffer.new()
var _replay_active: bool = false
var _replay_time: float = 0.0
var _replay_saved_cam: int = 0
var _replay_last_p_act: StringName = &""
var _replay_last_o_act: StringName = &""

var _camera: Camera3D = null
var _player_rig: PlayerRigController = null
var _opp_rig: PlayerRigController = null
var _player_zone_visual: StrikeZoneVisual = null
var _sfx: TableTennisSfx = null
var _court_effects: CourtEffects = null
var _callouts: CourtCallouts = null
var _scoreboard: CourtScoreboard = null
var _best_of_5_enabled: bool = true
var _net_visual_root: Node3D = null
var _ball_root: Node3D = null
var _ball_mesh: MeshInstance3D = null
var _aura_ring: MeshInstance3D = null
var _aura_material: StandardMaterial3D = null
var _target_marker: MeshInstance3D = null
var _player_contact_marker: MeshInstance3D
var _player_contact_label: Label3D
var _contact_feedback_until := 0.0
var _flight_elapsed := 0.0
var _player_bounce_at := -1.0
var _bounce_marker: MeshInstance3D = null
var _trail_mesh: ImmediateMesh = null
var _trail_material: StandardMaterial3D = null
var _ghost_mesh: ImmediateMesh = null
var _ghost_material: StandardMaterial3D = null
var _zero_spin_mesh: ImmediateMesh = null
var _zero_spin_node: MeshInstance3D = null
var _trail_points: Array[Vector3] = []
var _ghost_points: Array[Vector3] = []
var _ghost_color: Color = Color(0.75, 0.80, 0.90, 0.45)
var _hud_label: Label = null
var _mode_buttons: Dictionary = {}
var _hud_config_btn: Button = null
var _hud_config_summary: Label = null
var _config_panel: PanelContainer = null
var _menu_scrim: ColorRect = null
var _table_spin_slider: HSlider = null
var _table_spin_value: Label = null
var _racket_spin_slider: HSlider = null
var _racket_spin_value: Label = null
var _speed_slider: HSlider = null
var _speed_value_label: Label = null
var _ball_pace_slider: HSlider = null
var _ball_pace_value_label: Label = null
var _auto_angle_btn: Button = null
var _move_speed_slider: HSlider = null
var _move_speed_value_label: Label = null
var _strict_slider: HSlider = null
var _strict_value_label: Label = null
var _shot_speed_sliders: Dictionary = {}
var _shot_speed_value_labels: Dictionary = {}
var _mouse_btn_pills: Dictionary = {}
var _practice_panel: PanelContainer = null
var _practice_single_btn: Button = null
var _practice_combo_btn: Button = null
var _practice_dropdown: OptionButton = null
var _practice_streak_label: Label = null
var _practice_dropdown_is_combo: bool = false
var _practice_dropdown_populated: bool = false
var _help_panel: PanelContainer = null


func _ready() -> void:
	_load_game_config()
	_build_environment()
	_build_court()
	_build_players()
	_build_ball_and_trails()
	_sfx = TableTennisSfx.new()
	_sfx.name = "TableTennisSfx"
	add_child(_sfx)
	_court_effects = CourtEffects.new()
	_court_effects.name = "CourtEffects"
	add_child(_court_effects)
	_callouts = CourtCallouts.new()
	_callouts.name = "CourtCallouts"
	add_child(_callouts)
	_scoreboard = CourtScoreboard.new()
	_scoreboard.name = "CourtScoreboard"
	_scoreboard.position = Vector3(-1.54, 0.0, 0.0)
	_scoreboard.rotation_degrees = Vector3(0.0, 52.0, 0.0)
	add_child(_scoreboard)
	_build_camera()
	_build_hud()
	_sync_rig_speed_scale()
	_fire_preset(1)
	_sync_controlling_strike_zone()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		var spin_key: StringName = _spin_key_for_mouse_button(mb.button_index)
		if _menu_visible():
			_set_mouse_input_indicator(spin_key, mb.pressed)
			return
		if spin_key != &"" and not mb.pressed and bool(_held_spin_buttons[spin_key]):
			_release_player_stroke(mb.position)
			_held_spin_buttons[spin_key] = false
			if not _any_spin_button_held():
				_reset_hold()
			_sync_input_assessment_ui()
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_TAB:
					_toggle_config_panel()
				KEY_F1:
					_toggle_help_panel()
				KEY_ESCAPE:
					if not _menu_visible():
						return
					_show_menu(null)
				_:
					return
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _menu_visible():
		return
	if event is InputEventMouseMotion and _court_mode != CourtMode.SHOWCASE:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_mouse_aim(mm.position)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		var spin_key: StringName = _spin_key_for_mouse_button(mb.button_index)
		if spin_key != &"" and mb.pressed:
			if _replay_active or _court_mode in [CourtMode.SHOWCASE, CourtMode.AI_VS_AI]:
				return
			_held_spin_buttons[spin_key] = true
			_sync_input_assessment_ui()
			if not _stroke_charge_active and not _stroke_committed_this_hold and not _serve_toss_active:
				_stroke_charge_active = _court_mode == CourtMode.PRACTICE or _rally_state.phase == RallyState.Phase.IN_RALLY
				_update_mouse_aim(mb.position)
		return

	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.echo:
		return

	if _court_mode == CourtMode.PRACTICE or _court_mode == CourtMode.HUMAN_VS_AI:
		if key_event.pressed and (
			key_event.keycode == KEY_W
			or key_event.keycode == KEY_S
			or key_event.keycode == KEY_A
			or key_event.keycode == KEY_D
		):
			if Input.is_key_pressed(KEY_SHIFT):
				_queued_dive = true
			return
		if key_event.pressed and key_event.keycode == KEY_SHIFT:
			var cur_dir: Vector2 = _read_wasd_vector()
			if cur_dir.length() > 0.1:
				_queued_dive = true
			return

	if not key_event.pressed:
		return

	match key_event.keycode:
		KEY_Q:
			_set_player_stance(TableSpec.Stance.BACKHAND)
		KEY_E:
			_set_player_stance(TableSpec.Stance.FOREHAND)
		KEY_R:
			_set_player_stance(TableSpec.Stance.PUSH)
		KEY_BACKSPACE:
			if _court_mode == CourtMode.SHOWCASE:
				_fire_preset(_current_preset, true, true)
			elif _court_mode == CourtMode.PRACTICE:
				_fire_ball_machine_feed()
			else:
				_reset_match()
				if _court_mode == CourtMode.AI_VS_AI:
					_start_serve_toss(_rally_state.server)
		KEY_M:
			_cycle_court_mode()
		KEY_1:
			_select_preset_or_feed(1)
		KEY_2:
			_select_preset_or_feed(2)
		KEY_3:
			_select_preset_or_feed(3)
		KEY_4:
			_select_preset_or_feed(4)
		KEY_5:
			_select_preset_or_feed(5)
		KEY_6:
			_select_preset_or_feed(6)
		KEY_7:
			_select_preset_or_feed(7)
		KEY_8:
			_select_preset_or_feed(8)
		KEY_9:
			_select_preset_or_feed(9)
		KEY_SPACE:
			if _court_mode == CourtMode.SHOWCASE or _rally_state.focus_meter > 0.08 or _focus_enabled:
				_focus_enabled = not _focus_enabled
				_sync_rig_speed_scale()
				_update_hud()
		KEY_C:
			_camera_index = (_camera_index + 1) % 4
			_apply_camera_preset()
			_update_hud()
		KEY_H:
			_hardcore_enabled = not _hardcore_enabled
			if _callouts != null:
				_callouts.set_enabled(not _hardcore_enabled)
			_apply_aura_style()
			_sync_controlling_strike_zone()
			_update_hud()
		KEY_G:
			_keep_ghost_trail = not _keep_ghost_trail
			if not _keep_ghost_trail:
				_ghost_points.clear()
				_rebuild_trail(_ghost_mesh, _ghost_points)
			_update_hud()
		KEY_BRACKETLEFT:
			if _court_mode == CourtMode.SHOWCASE:
				_cycle_rig_action(-1)
		KEY_BRACKETRIGHT:
			if _court_mode == CourtMode.SHOWCASE:
				_cycle_rig_action(1)
		KEY_UP:
			if _court_mode == CourtMode.SHOWCASE:
				_adjust_manual_spin(_SPIN_INPUT_STEP, 0.0)
		KEY_DOWN:
			if _court_mode == CourtMode.SHOWCASE:
				_adjust_manual_spin(-_SPIN_INPUT_STEP, 0.0)
		KEY_RIGHT:
			if _court_mode == CourtMode.SHOWCASE:
				_adjust_manual_spin(0.0, _SPIN_INPUT_STEP)
		KEY_LEFT:
			if _court_mode == CourtMode.SHOWCASE:
				_adjust_manual_spin(0.0, -_SPIN_INPUT_STEP)
		KEY_0, KEY_KP_0:
			if _court_mode == CourtMode.SHOWCASE:
				_reset_manual_spin()
		KEY_B:
			if _court_mode == CourtMode.SHOWCASE:
				_toggle_backhand_preview()
		KEY_V:
			if _is_match_mode():
				_serve_style_index = (_serve_style_index + 1) % 3
				_update_hud()
		KEY_T:
			if _is_match_mode():
				_ai_difficulty_index = (_ai_difficulty_index + 1) % 3
				_update_hud()
		KEY_U:
			if _sfx != null:
				_sfx.set_muted(not _sfx.is_muted())
				_update_hud()
		KEY_P:
			_rubber_index = (_rubber_index + 1) % 4
			if _court_mode == CourtMode.SHOWCASE:
				_fire_preset(_current_preset, true, true)
			else:
				_update_hud()
		KEY_Y:
			if _is_match_mode():
				_ai_rubber_index = (_ai_rubber_index + 1) % 4
				_sync_opponent_kit_color()
				_update_hud()
		KEY_X:
			if _court_mode == CourtMode.PRACTICE:
				_drill_manager.cycle_drill()
				_sync_practice_panel_ui()
				_fire_ball_machine_feed()
				_update_hud()
		KEY_O:
			if _is_match_mode():
				_best_of_5_enabled = not _best_of_5_enabled
				_rally_state.games_to_win = 3 if _best_of_5_enabled else 1
				_update_hud()
		KEY_N:
			if _court_mode == CourtMode.HUMAN_VS_AI:
				_set_court_mode(CourtMode.AI_VS_AI)
			elif _court_mode == CourtMode.AI_VS_AI:
				_set_court_mode(CourtMode.HUMAN_VS_AI)
		KEY_L:
			_show_zero_spin_ref = not _show_zero_spin_ref
			if _zero_spin_node != null:
				_zero_spin_node.visible = _show_zero_spin_ref and _court_mode == CourtMode.SHOWCASE
			_update_hud()
		KEY_ALT:
			if _court_mode == CourtMode.PRACTICE or _court_mode == CourtMode.HUMAN_VS_AI:
				_queued_split_step = true
		KEY_K:
			_toggle_instant_replay()
		KEY_MINUS, KEY_KP_SUBTRACT:
			_change_game_speed(-1)
		KEY_EQUAL, KEY_KP_ADD:
			_change_game_speed(1)
		KEY_ENTER, KEY_KP_ENTER:
			if (
				_court_mode == CourtMode.HUMAN_VS_AI
				and _rally_state.phase == RallyState.Phase.WAITING_SERVE
				and _rally_state.server == TableSpec.CourtSide.PLAYER
				and not _serve_toss_active
			):
				_start_serve_toss(TableSpec.CourtSide.PLAYER)


func _process(delta: float) -> void:
	if _menu_visible():
		return
	_clock_sec += delta
	if _player_contact_marker.visible and _clock_sec >= _contact_feedback_until:
		_player_contact_marker.hide()
		_player_contact_label.hide()
	_camera_shake_timer = maxf(0.0, _camera_shake_timer - delta)

	if _replay_active:
		_step_instant_replay(delta)
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_update_dynamic_camera(delta)
		return

	if _court_mode != CourtMode.SHOWCASE and _focus_enabled:
		_rally_state = RallyRules.step_focus(_rally_state, true, delta)
		if _rally_state.focus_meter <= 0.01:
			_focus_enabled = false
			_sync_rig_speed_scale()

	var sim_scale: float = _effective_sim_scale()
	var scaled_dt: float = minf(delta, 0.05) * sim_scale
	var ball_dt: float = scaled_dt * _game_config.ball_pace_scale()
	_player_hit_cooldown = maxf(0.0, _player_hit_cooldown - scaled_dt)
	_opp_hit_cooldown = maxf(0.0, _opp_hit_cooldown - scaled_dt)

	if _court_mode != CourtMode.SHOWCASE:
		_step_interactive_players(scaled_dt)
		if _serve_toss_active:
			_step_serve_toss(ball_dt)
		elif _is_match_mode() and _rally_state.phase == RallyState.Phase.WAITING_SERVE:
			_update_held_serve_ball()
	else:
		_sync_controlling_strike_zone()

	_sim_accumulator += ball_dt
	var steps_this_frame: int = 0
	while _sim_accumulator >= TableSpec.FIXED_DT and steps_this_frame < 16:
		_step_ball_once()
		_sim_accumulator -= TableSpec.FIXED_DT
		steps_this_frame += 1

	_sync_ball_visuals(ball_dt)
	if _ball_state.is_live and (not _is_match_mode() or _rally_state.phase == RallyState.Phase.IN_RALLY):
		var p_act: StringName = _player_rig.get_current_action() if _player_rig != null else &"idle_ready"
		var o_act: StringName = _opp_rig.get_current_action() if _opp_rig != null else &"idle_ready"
		_replay_buffer.record_step(scaled_dt, _ball_state, _player_fw, p_act, _opp_fw, o_act, _active_shot_dir_z)
	if _court_effects != null:
		_court_effects.step_effects(scaled_dt, _net_visual_root)
	if _callouts != null:
		_callouts.step_callouts(delta)
	_update_dynamic_camera(delta)

	if _court_mode == CourtMode.SHOWCASE:
		if _player_rig != null:
			var current_action: StringName = _player_rig.get_current_action()
			var current_tilt: Vector3 = _player_rig.get_current_tilt_degrees()
			if current_action != _last_hud_action or current_tilt.distance_squared_to(_last_hud_tilt) > 0.0025:
				_update_hud()
		if _post_bounce_timer >= 0.0:
			_post_bounce_timer += delta
			if _post_bounce_timer >= _AUTO_RESET_DELAY:
				_fire_preset(_current_preset, false, false)
	elif _court_mode == CourtMode.PRACTICE:
		if _post_bounce_timer >= 0.0:
			_post_bounce_timer += delta
			if _post_bounce_timer >= _MACHINE_FEED_DELAY:
				if _ball_state.last_hit_by == TableSpec.CourtSide.OPPONENT:
					_drill_manager.record_miss()
				_fire_ball_machine_feed()
		_update_hud()
	else:
		var point_ended: bool = (
			_rally_state.phase == RallyState.Phase.POINT_OVER
			or _rally_state.phase == RallyState.Phase.GAME_OVER
			or _rally_state.phase == RallyState.Phase.MATCH_OVER
			or _rally_state.phase == RallyState.Phase.LET_SERVE
		)
		if point_ended and _point_reset_timer < 0.0:
			_point_reset_timer = 0.0
		if _point_reset_timer >= 0.0:
			_point_reset_timer += delta
			if _point_reset_timer >= _POINT_RESET_DELAY:
				_point_reset_timer = -1.0
				if _rally_state.phase == RallyState.Phase.MATCH_OVER:
					_reset_match()
					if _court_mode == CourtMode.AI_VS_AI:
						_start_serve_toss(_rally_state.server)
				else:
					_rally_state = RallyRules.prepare_next_point(_rally_state)
					_reset_court_positions_for_serve()
					if _rally_state.server == TableSpec.CourtSide.OPPONENT or _court_mode == CourtMode.AI_VS_AI:
						_start_serve_toss(_rally_state.server)
					else:
						_last_player_shot_label = "YOUR SERVE! Move with WASD, Click or Enter to serve"
						if _callouts != null:
							_callouts.spawn("YOUR SERVE!", Vector3(_player_fw.position_xz.x, 1.32, _player_fw.position_xz.y), Color("#FFD54F"), 1.25, 1.35)
		_update_hud()


func _is_match_mode() -> bool:
	return _court_mode == CourtMode.HUMAN_VS_AI or _court_mode == CourtMode.AI_VS_AI


func _update_held_serve_ball() -> void:
	if _rally_state.server == TableSpec.CourtSide.PLAYER:
		_ball_state.position = Vector3(
			clampf(_player_fw.position_xz.x - 0.10, -0.78, 0.78),
			TableSpec.TABLE_HEIGHT + 0.18,
			maxf(_player_fw.position_xz.y - 0.32, TableSpec.HALF_LENGTH + 0.08)
		)
	else:
		_ball_state.position = Vector3(
			clampf(_opp_fw.position_xz.x + 0.10, -0.78, 0.78),
			TableSpec.TABLE_HEIGHT + 0.18,
			minf(_opp_fw.position_xz.y + 0.32, -(TableSpec.HALF_LENGTH + 0.08))
		)


func _step_interactive_players(dt: float) -> void:
	var point_index := _rally_state.player_score + _rally_state.opponent_score + _rally_state.let_count
	var p_cmd: FootworkInput = FootworkInput.new()
	var demo_player_dec: Dictionary = {}
	var p_move_scale: float = 1.0
	if _court_mode == CourtMode.AI_VS_AI:
		demo_player_dec = AiOpponentSim.decide(
			_player_fw, _ball_state, _rally_state.rally_hits, 0.88, _opp_fw.position_xz, _active_rubber(),
			_game_config.table_spin_impact, point_index, _game_config.racket_spin_impact
		)
		_player_fw.stance = demo_player_dec["desired_stance"] as TableSpec.Stance
		p_cmd = demo_player_dec["footwork_input"] as FootworkInput
	else:
		p_move_scale = _game_config.move_speed_scale()
		p_cmd.move_dir_xz = _read_wasd_vector()
		p_cmd.aim_target_xz = _aim_target_xz
		p_cmd.aim_locked = _stroke_charge_active
		if _queued_split_step:
			p_cmd.trigger_split_step = true
			_queued_split_step = false
		if _queued_dive:
			p_cmd.trigger_dive = true
			_queued_dive = false

	var prev_p_tier: PlayerFootworkState.Tier = _player_fw.tier
	var prev_p_wf: float = _player_fw.wrong_footed_timer
	_player_fw = PlayerFootworkSim.step(_player_fw, p_cmd, dt, p_move_scale)
	var receiving := (
		_stroke_charge_active and _ball_state.is_live
		and _ball_state.last_hit_by == TableSpec.CourtSide.OPPONENT
		and _ball_state.bounces_player_side <= 1
		and (_court_mode == CourtMode.PRACTICE or (
			_court_mode == CourtMode.HUMAN_VS_AI and _rally_state.phase == RallyState.Phase.IN_RALLY
		))
	)
	if receiving:
		var balance_cap := smoothstep(0.35, 0.85, _player_fw.balance)
		_preparation = minf(balance_cap, _preparation + dt / _FULL_PREPARATION_SEC)
	else:
		_preparation = 0.0
	if _player_fw.tier == PlayerFootworkState.Tier.DIVE and _player_fw.tier != prev_p_tier:
		if _sfx != null:
			_sfx.play_shoe_squeak(0.95)
		if _court_effects != null:
			_court_effects.spawn_foot_scuff(_player_fw.position_xz, true)
		if _callouts != null:
			var p3: Vector3 = Vector3(_player_fw.position_xz.x, 1.35, _player_fw.position_xz.y)
			_callouts.spawn("DIVE SAVE!", p3, Color("#FF9800"), 1.05)
	elif _player_fw.wrong_footed_timer > prev_p_wf + 0.05:
		if _sfx != null:
			_sfx.play_shoe_squeak(0.85)
		if _court_effects != null:
			_court_effects.spawn_foot_scuff(_player_fw.position_xz, false)
		if _callouts != null:
			_callouts.spawn("WRONG-FOOTED!", Vector3(_player_fw.position_xz.x, 1.40, _player_fw.position_xz.y), Color("#FF4C4C"), 1.05)
		_last_player_shot_label = "WRONG-FOOTED!"
	var p_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(_player_fw, _ball_state.position)
	if _player_rig != null:
		var preparing_topspin := (
			_stroke_charge_active
			and bool(_held_spin_buttons[&"top"])
			and not bool(_held_spin_buttons[&"back"])
			and not bool(_held_spin_buttons[&"flat"])
			and (_court_mode == CourtMode.PRACTICE or (
				_court_mode == CourtMode.HUMAN_VS_AI and _rally_state.phase == RallyState.Phase.IN_RALLY
			))
		)
		_player_rig.sync_footwork(_player_fw, dt, preparing_topspin)
	_sync_controlling_strike_zone(p_eval)

	if _court_mode == CourtMode.AI_VS_AI and demo_player_dec.get("should_strike", false) and _player_hit_cooldown <= 0.0 and _rally_state.phase == RallyState.Phase.IN_RALLY:
		var dp_req: ShotRequest = demo_player_dec["shot_request"]
		var dp_eval: StrikeReachEval = demo_player_dec["reach_eval"]
		var dp_res: ShotResult = AiOpponentSim.solve_return(dp_req, 0.88, _game_config)
		_player_fw = PlayerFootworkSim.apply_contact_result(_player_fw, dp_eval)
		_player_hit_cooldown = 0.28
		_apply_shot_to_ball(dp_req, dp_res, TableSpec.CourtSide.PLAYER)
		_rally_state = RallyRules.on_shot_hit(_rally_state, TableSpec.CourtSide.PLAYER, dp_res.quality)
		_rally_stats.record_shot(TableSpec.CourtSide.PLAYER, dp_res, _rally_state.rally_hits)
		if _player_rig != null:
			_player_rig.play_shot(dp_req, dp_res, dp_eval.is_backhand)

	if _is_match_mode():
		var ai_diff: float = _ai_difficulty_value()
		var ai_rub: RubberProfile = _active_ai_rubber()
		var ai_dec := AiOpponentSim.decide(
			_opp_fw, _ball_state, _rally_state.rally_hits, ai_diff, _player_fw.position_xz, ai_rub,
			_game_config.table_spin_impact, point_index, _game_config.racket_spin_impact
		)
		_opp_fw.stance = ai_dec["desired_stance"] as TableSpec.Stance
		var prev_ai_tier: PlayerFootworkState.Tier = _opp_fw.tier
		_opp_fw = PlayerFootworkSim.step(_opp_fw, ai_dec["footwork_input"], dt)
		if _opp_fw.tier == PlayerFootworkState.Tier.DIVE and _opp_fw.tier != prev_ai_tier:
			if _sfx != null:
				_sfx.play_shoe_squeak(0.55)
			if _court_effects != null:
				_court_effects.spawn_foot_scuff(_opp_fw.position_xz, true)
		if _opp_rig != null:
			_opp_rig.sync_footwork(_opp_fw, dt)
		if ai_dec["should_strike"] and _opp_hit_cooldown <= 0.0 and _rally_state.phase == RallyState.Phase.IN_RALLY:
			var ai_req: ShotRequest = ai_dec["shot_request"]
			var ai_eval: StrikeReachEval = ai_dec["reach_eval"]
			var ai_res: ShotResult = AiOpponentSim.solve_return(ai_req, ai_diff, _game_config)
			_opp_fw = PlayerFootworkSim.apply_contact_result(_opp_fw, ai_eval)
			_opp_hit_cooldown = 0.28
			_apply_shot_to_ball(ai_req, ai_res, TableSpec.CourtSide.OPPONENT)
			_spawn_opponent_shot_callout(ai_req, ai_res, false)
			_rally_state = RallyRules.on_shot_hit(_rally_state, TableSpec.CourtSide.OPPONENT, ai_res.quality)
			_rally_stats.record_shot(TableSpec.CourtSide.OPPONENT, ai_res, _rally_state.rally_hits)
			_queued_split_step = true
			if _opp_rig != null:
				_opp_rig.play_shot(ai_req, ai_res, ai_eval.is_backhand)
	else:
		var idle_cmd: FootworkInput = FootworkInput.new()
		_opp_fw = PlayerFootworkSim.step(_opp_fw, idle_cmd, dt)
		if _opp_rig != null:
			_opp_rig.sync_footwork(_opp_fw, dt)


func _spawn_opponent_shot_callout(req: ShotRequest, res: ShotResult, is_serve: bool = false) -> void:
	if _callouts == null:
		return
	var desc: Dictionary = SpinAura.describe_shot_and_spin(req, res, is_serve)
	_callouts.spawn(
		String(desc["callout"]),
		Vector3(clampf(_opp_fw.position_xz.x, -0.45, 0.45), 1.06, -0.78),
		desc["color"] as Color,
		1.12,
		1.65,
		0.12,
		&"opponent_shot"
	)


func _step_ball_once() -> void:
	if _is_match_mode():
		if _rally_state.phase == RallyState.Phase.WAITING_SERVE:
			return
		if _rally_state.phase != RallyState.Phase.IN_RALLY and _ball_state.position.length() > 7.0:
			return

	var pre_vel: Vector3 = _ball_state.velocity
	var result: StepResult = BallPhysics.step(_ball_state, TableSpec.FIXED_DT, _game_config.table_spin_impact)
	_flight_elapsed += TableSpec.FIXED_DT
	_ball_state = result.state
	_append_trail_point(_ball_state.position)

	var in_active_rally: bool = (not _is_match_mode()) or _rally_state.phase == RallyState.Phase.IN_RALLY

	for ev: CollisionEvent in result.events:
		if in_active_rally:
			_rally_stats.record_event(ev)
		if ev.contact_type == TableSpec.ContactType.TABLE_SURFACE or ev.contact_type == TableSpec.ContactType.TABLE_EDGE:
			var is_edge: bool = ev.contact_type == TableSpec.ContactType.TABLE_EDGE
			if ev.side == TableSpec.CourtSide.PLAYER and _player_bounce_at < 0.0:
				_player_bounce_at = _flight_elapsed - TableSpec.FIXED_DT * (1.0 - ev.time_fraction)
			if _sfx != null:
				_sfx.play_table_bounce(absf(pre_vel.y), is_edge)
			if _court_effects != null:
				var b_col: Color = SpinAura.color_for_spin(_ball_state.spin, _active_shot_dir_z)
				var kick := BallPhysics.table_spin_kick(ev)
				var kick_xz := Vector2(kick.x, kick.z)
				_court_effects.spawn_bounce_ripple(ev.position, b_col, kick_xz, is_edge)
			if not _recorded_first_bounce:
				_recorded_first_bounce = true
				_first_bounce_pos = ev.position
				_bounce_marker.position = Vector3(ev.position.x, TableSpec.TABLE_HEIGHT + 0.004, ev.position.z)
				_bounce_marker.visible = true
				if _court_mode == CourtMode.SHOWCASE:
					_update_hud()
			if is_edge and in_active_rally:
				_last_player_shot_label = "EDGE BALL!"
				if _callouts != null:
					_callouts.spawn("EDGE BALL!", ev.position, Color("#FFD54F"), 1.25)
		elif ev.contact_type == TableSpec.ContactType.NET_CORD or ev.contact_type == TableSpec.ContactType.NET_MESH:
			var is_cord: bool = ev.contact_type == TableSpec.ContactType.NET_CORD
			if _sfx != null:
				_sfx.play_net_hit(is_cord)
			if _court_effects != null:
				_court_effects.trigger_net_vibration(clampf(pre_vel.length() / 10.0, 0.4, 1.4))
			if is_cord and in_active_rally:
				_last_player_shot_label = "NET CORD!"
				if _callouts != null:
					_callouts.spawn("NET CORD!", ev.position, Color("#66E0FF"), 1.0)
		elif ev.contact_type == TableSpec.ContactType.FLOOR and _post_bounce_timer < 0.0:
			_post_bounce_timer = 0.0

	if _is_match_mode():
		if _rally_state.phase == RallyState.Phase.IN_RALLY:
			var prev_phase: RallyState.Phase = _rally_state.phase
			_rally_state = RallyRules.evaluate_ball_events(_rally_state, _ball_state, result.events)
			if prev_phase == RallyState.Phase.IN_RALLY and _rally_state.phase != RallyState.Phase.IN_RALLY:
				_point_reset_timer = 0.0
				if _rally_state.phase == RallyState.Phase.LET_SERVE:
					_last_player_shot_label = "LET SERVE! Replaying..."
					if _callouts != null:
						_callouts.spawn("LET SERVE!", Vector3(0.0, 1.32, 0.0), Color("#FFD54F"), 1.45, 1.65)
					if _sfx != null:
						_sfx.play_let_cue()
				else:
					var player_won: bool = _rally_state.last_point_winner == TableSpec.CourtSide.PLAYER
					var point_text: String = "PLAYER POINT!" if player_won else "AI POINT!"
					var point_color: Color = Color("#4ADE80") if player_won else Color("#FF6B6B")
					if _callouts != null:
						_callouts.spawn(point_text, Vector3(0.0, 1.32, 0.0), point_color, 1.45, 1.65)
					if _sfx != null:
						_sfx.play_point_cue(player_won)
	elif _court_mode == CourtMode.PRACTICE:
		if _post_bounce_timer < 0.0:
			var missed_feed: bool = _ball_state.last_hit_by == TableSpec.CourtSide.OPPONENT and _ball_state.bounces_player_side >= 2
			var landed_return: bool = _ball_state.last_hit_by == TableSpec.CourtSide.PLAYER and _ball_state.bounces_opponent_side >= 1
			var hit_own_side: bool = _ball_state.last_hit_by == TableSpec.CourtSide.PLAYER and _ball_state.bounces_player_side >= 1
			var dropped_out: bool = (
				_ball_state.position.y < RallyRules.OUT_OF_PLAY_DROP_Y
				and _ball_state.velocity.y <= 0.0
				and not TableSpec.is_within_table_xz(_ball_state.position.x, _ball_state.position.z)
			)
			var out_bounds: bool = absf(_ball_state.position.x) > RallyRules.OUT_OF_COURT_X or absf(_ball_state.position.z) > RallyRules.OUT_OF_COURT_Z
			var settled_table: bool = (_ball_state.bounces_player_side + _ball_state.bounces_opponent_side) >= 1 and _ball_state.velocity.length() < RallyRules.SETTLED_BALL_SPEED
			if missed_feed or landed_return or hit_own_side or dropped_out or out_bounds or settled_table or _ball_state.position.length() > 5.0 or not _ball_state.is_live:
				_post_bounce_timer = 0.0
	elif _post_bounce_timer < 0.0 and (
		(_ball_state.bounces_player_side + _ball_state.bounces_opponent_side) >= 3
		or absf(_ball_state.position.z) > RallyRules.OUT_OF_COURT_Z
		or _ball_state.position.length() > 5.0
		or not _ball_state.is_live
	):
		_post_bounce_timer = 0.0


func _cycle_court_mode() -> void:
	_set_court_mode((((_court_mode as int) + 1) % 4) as CourtMode)


func _set_court_mode(target_mode: CourtMode) -> void:
	_player_contact_marker.hide()
	_player_contact_label.hide()
	_preparation = 0.0
	_court_mode = target_mode
	_focus_enabled = false
	_reset_hold()
	_point_reset_timer = -1.0
	_post_bounce_timer = -1.0
	_serve_toss_active = false
	if _replay_active:
		_replay_active = false
	_sync_rig_speed_scale()
	var prev_stance: TableSpec.Stance = _player_fw.stance
	_player_fw = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	_player_fw.stance = prev_stance
	_opp_fw = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	if _player_rig != null:
		_player_rig.position = Vector3(_player_fw.position_xz.x, 0.0, _player_fw.position_xz.y)
		_player_rig.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	if _opp_rig != null:
		_opp_rig.position = Vector3(_opp_fw.position_xz.x, 0.0, _opp_fw.position_xz.y)
		_opp_rig.rotation_degrees = Vector3.ZERO

	_sync_controlling_strike_zone()
	_sync_mode_buttons_ui()
	_sync_practice_panel_ui()

	match _court_mode:
		CourtMode.SHOWCASE:
			_fire_preset(_current_preset, false, true)
		CourtMode.PRACTICE:
			_camera_index = 0
			_apply_camera_preset()
			_machine_feed_count = 0
			_last_player_shot_label = "WASD move / Shift Dive / Hold to charge, release to hit"
			_fire_ball_machine_feed()
		CourtMode.HUMAN_VS_AI:
			_camera_index = 0
			_apply_camera_preset()
			_reset_match()
		CourtMode.AI_VS_AI:
			_camera_index = 0
			_apply_camera_preset()
			_reset_match()
			_start_serve_toss(_rally_state.server)
	_update_hud()


func _select_preset_or_feed(preset_id: int) -> void:
	_current_preset = preset_id
	if _court_mode == CourtMode.SHOWCASE:
		_fire_preset(preset_id, true, true)
	elif _court_mode == CourtMode.PRACTICE:
		var singles: Array[DrillManager.DrillType] = DrillManager.all_single_drills()
		var idx: int = clampi(preset_id - 1, 0, singles.size() - 1)
		_drill_manager.set_drill(singles[idx])
		_sync_practice_panel_ui()
		_fire_ball_machine_feed()


func _reset_match() -> void:
	_rally_state = RallyState.new()
	_rally_state.games_to_win = 3 if _best_of_5_enabled else 1
	_rally_stats.reset()
	_point_reset_timer = -1.0
	_serve_toss_active = false
	_reset_court_positions_for_serve()
	_last_player_shot_label = (
		"AI vs AI exhibition live"
		if _court_mode == CourtMode.AI_VS_AI
		else "Move freely with WASD | Press LMB or Enter to serve"
	)
	_update_hud()


func _reset_court_positions_for_serve() -> void:
	_preparation = 0.0
	var prev_stance: TableSpec.Stance = _player_fw.stance
	_player_fw = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	_player_fw.stance = prev_stance
	_opp_fw = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	_reset_hold()
	_serve_toss_active = false
	_trail_points.clear()
	_rebuild_trail(_trail_mesh, _trail_points)
	_bounce_marker.visible = false
	_ball_state = BallState.new()
	_ball_state.is_live = false
	_update_held_serve_ball()


func _start_serve_toss(striker: TableSpec.CourtSide) -> void:
	_serve_toss_active = true
	_serve_toss_timer = 0.0
	_serve_toss_striker = striker
	if striker == TableSpec.CourtSide.PLAYER:
		_serve_toss_origin = Vector3(
			clampf(_player_fw.position_xz.x - 0.04, -0.82, 0.82),
			TableSpec.TABLE_HEIGHT + 0.16,
			maxf(_player_fw.position_xz.y - 0.30, TableSpec.HALF_LENGTH + 0.08)
		)
		if _player_rig != null:
			_player_rig.play_action(&"serve_toss_stroke", 0.06, false, 0.44)
	else:
		_serve_toss_origin = Vector3(
			clampf(_opp_fw.position_xz.x + 0.04, -0.82, 0.82),
			TableSpec.TABLE_HEIGHT + 0.16,
			minf(_opp_fw.position_xz.y + 0.30, -(TableSpec.HALF_LENGTH + 0.08))
		)
		if _opp_rig != null:
			_opp_rig.play_action(&"serve_toss_stroke", 0.06, false, 0.44)
	_ball_state = BallState.new()
	_ball_state.is_live = false
	_ball_state.position = _serve_toss_origin
	_trail_points.clear()
	_rebuild_trail(_trail_mesh, _trail_points)


func _step_serve_toss(dt: float) -> void:
	_serve_toss_timer += dt
	if _serve_toss_striker == TableSpec.CourtSide.PLAYER:
		var live_x: float = clampf(_player_fw.position_xz.x + 0.02, -0.82, 0.82)
		var live_z: float = maxf(_player_fw.position_xz.y - 0.28, TableSpec.HALF_LENGTH + 0.08)
		var follow_alpha: float = clampf(1.0 - exp(-7.5 * dt), 0.0, 1.0)
		_serve_toss_origin.x = lerpf(_serve_toss_origin.x, live_x, follow_alpha)
		_serve_toss_origin.z = lerpf(_serve_toss_origin.z, live_z, follow_alpha)
	var toss_v0: float = 2.35
	var y_off: float = toss_v0 * _serve_toss_timer - 0.5 * TableSpec.GRAVITY * _serve_toss_timer * _serve_toss_timer
	_ball_state.position = Vector3(_serve_toss_origin.x, maxf(TableSpec.TABLE_HEIGHT + 0.14, _serve_toss_origin.y + y_off), _serve_toss_origin.z)
	if _serve_toss_timer >= 0.42:
		_serve_toss_active = false
		if _serve_toss_striker == TableSpec.CourtSide.PLAYER:
			_player_serve()
		else:
			_ai_serve()


func _player_serve() -> void:
	_replay_buffer.clear()
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = _ball_state.position
	req.target_xz = _aim_target_xz
	req.in_sweet_spot = true
	req.balance = _player_fw.balance
	req.rubber = _active_rubber()
	var style_name: String = "Pendulum"
	match _serve_style_index:
		0:
			style_name = "Pendulum Sidespin"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.18
			req.sidespin_input = _current_lateral_bias() if absf(_current_lateral_bias()) > 0.1 else 0.92
			req.stroke_speed = 0.85
			req.stroke_distance = 0.34
		1:
			style_name = "Short Backspin"
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.95
			req.sidespin_input = _current_lateral_bias() * 0.45
			req.stroke_speed = 0.88
			req.stroke_distance = 0.16
			req.target_xz = Vector2(_aim_target_xz.x, clampf(_aim_target_xz.y, -0.60, -0.38))
		_:
			style_name = "Fast Long Topspin"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.92
			req.sidespin_input = _current_lateral_bias() * 0.65
			req.stroke_speed = 0.95
			req.stroke_distance = 0.92
			req.target_xz = Vector2(_aim_target_xz.x, clampf(_aim_target_xz.y, -1.24, -1.02))
	req.ball_speed_mult = _game_config.ball_speed_mult_for_request(req, true)
	_apply_spin_impact(req)
	var res: ShotResult = ShotSolver.solve_serve(req)
	_apply_shot_to_ball(req, res, TableSpec.CourtSide.PLAYER, true)
	_rally_state = RallyRules.begin_rally(_rally_state)
	_rally_stats.record_shot(TableSpec.CourtSide.PLAYER, res, _rally_state.rally_hits)
	_last_player_shot_label = "%s Serve (%.0f km/h, %.0f rev/s)" % [style_name, res.launch_velocity.length() * 3.6, res.launch_spin.length() / TAU]
	_update_hud()


func _ai_serve() -> void:
	_replay_buffer.clear()
	var pts: int = _rally_state.player_score + _rally_state.opponent_score + _rally_state.let_count
	var req: ShotRequest = AiOpponentSim.build_serve_request(_opp_fw, pts, _ai_difficulty_value())
	req.rubber = _active_ai_rubber()
	req.ball_speed_mult = _game_config.ball_speed_mult_for_request(req, true)
	_apply_spin_impact(req)
	var res: ShotResult = ShotSolver.solve_serve(req)
	_apply_shot_to_ball(req, res, TableSpec.CourtSide.OPPONENT, true)
	_spawn_opponent_shot_callout(req, res, true)
	_rally_state = RallyRules.begin_rally(_rally_state)
	_rally_stats.record_shot(TableSpec.CourtSide.OPPONENT, res, _rally_state.rally_hits)
	_queued_split_step = true
	_last_player_shot_label = "AI legal serve (own bounce -> read Spin Aura!)"
	_update_hud()


func _ai_difficulty_value() -> float:
	match _ai_difficulty_index:
		0:
			return 0.45
		2:
			return 0.95
		_:
			return 0.75


func _active_rubber() -> RubberProfile:
	return RubberProfile.create(_rubber_index as RubberProfile.Archetype)


func _active_ai_rubber() -> RubberProfile:
	return RubberProfile.create(_ai_rubber_index as RubberProfile.Archetype)


func _toggle_instant_replay() -> void:
	_reset_hold()
	if _replay_active:
		_end_instant_replay()
		return
	if _replay_buffer.is_empty() or _replay_buffer.duration_sec() < 0.2:
		return
	_replay_active = true
	_replay_time = 0.0
	_replay_saved_cam = _camera_index
	_replay_last_p_act = &""
	_replay_last_o_act = &""
	_camera_index = 1
	_apply_camera_preset()
	_trail_points.clear()
	_rebuild_trail(_trail_mesh, _trail_points)
	if _player_rig != null:
		_player_rig.set_speed_scale(0.35)
	if _opp_rig != null:
		_opp_rig.set_speed_scale(0.35)
	_update_hud()


func _end_instant_replay() -> void:
	_replay_active = false
	_camera_index = _replay_saved_cam
	_apply_camera_preset()
	_sync_rig_speed_scale()
	_update_hud()


func _step_instant_replay(delta: float) -> void:
	_replay_time += delta * 0.35
	if _replay_time >= _replay_buffer.duration_sec():
		_end_instant_replay()
		return
	var snap: Dictionary = _replay_buffer.sample_at_time(_replay_time)
	if snap.is_empty():
		_end_instant_replay()
		return
	_ball_state.position = snap["ball_pos"]
	_ball_state.velocity = snap["ball_vel"]
	_ball_state.spin = snap["ball_spin"]
	_active_shot_dir_z = float(snap["active_dir_z"])
	_append_trail_point(_ball_state.position)
	_apply_aura_style()
	_sync_ball_visuals(delta * 0.35)
	if _player_rig != null:
		var p_pos: Vector2 = snap["player_pos"]
		var p_lean: Vector2 = snap["player_lean"]
		_player_rig.position = Vector3(p_pos.x, 0.0, p_pos.y)
		_player_rig.rotation = Vector3(deg_to_rad(p_lean.x * 0.28), float(snap["player_yaw"]) + PI, deg_to_rad(p_lean.y * 0.30))
		var pa: StringName = snap["player_action"]
		if pa != _replay_last_p_act:
			_replay_last_p_act = pa
			_player_rig.play_action(pa, 0.06, false)
	if _opp_rig != null:
		var o_pos: Vector2 = snap["opp_pos"]
		var o_lean: Vector2 = snap["opp_lean"]
		_opp_rig.position = Vector3(o_pos.x, 0.0, o_pos.y)
		_opp_rig.rotation = Vector3(deg_to_rad(o_lean.x * 0.28), float(snap["opp_yaw"]) + PI, deg_to_rad(o_lean.y * 0.30))
		var oa: StringName = snap["opp_action"]
		if oa != _replay_last_o_act:
			_replay_last_o_act = oa
			_opp_rig.play_action(oa, 0.06, false)
	if _camera != null:
		_camera.look_at(_ball_state.position.lerp(Vector3(0.0, 0.90, 0.0), 0.45), Vector3.UP)
	_update_hud()


func _fire_ball_machine_feed() -> void:
	_replay_buffer.clear()
	_machine_feed_count += 1
	_post_bounce_timer = -1.0
	_recorded_first_bounce = false
	_bounce_marker.visible = false
	_trail_points.clear()

	var feed_data: Dictionary = _drill_manager.next_feed_request()
	var req: ShotRequest = feed_data["request"] as ShotRequest
	req.ball_speed_mult = _game_config.ball_speed_mult_for_request(req, false)
	_last_preset_name = "%s | %s" % [DrillManager.drill_name(_drill_manager.active_drill), String(feed_data["cue"])]

	_apply_spin_impact(req)
	var res: ShotResult = ShotSolver.solve(req)
	_apply_shot_to_ball(req, res, TableSpec.CourtSide.OPPONENT)
	_spawn_opponent_shot_callout(req, res, false)
	_queued_split_step = true
	if _opp_rig != null:
		_opp_rig.play_shot(req, res, false)
	_sync_practice_panel_ui()


func _spin_key_for_mouse_button(button_index: MouseButton) -> StringName:
	match button_index:
		MOUSE_BUTTON_XBUTTON2:
			return &"top"
		MOUSE_BUTTON_XBUTTON1:
			return &"back"
		MOUSE_BUTTON_LEFT:
			return &"left"
		MOUSE_BUTTON_RIGHT:
			return &"right"
		MOUSE_BUTTON_MIDDLE:
			return &"flat"
	return &""


func _any_spin_button_held() -> bool:
	for k: StringName in _held_spin_buttons.keys():
		if bool(_held_spin_buttons[k]):
			return true
	return false


func _reset_hold() -> void:
	_stroke_charge_active = false
	_stroke_committed_this_hold = false
	_preparation = 0.0
	for key in _held_spin_buttons:
		_held_spin_buttons[key] = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_hold()




func _set_player_stance(stance: TableSpec.Stance) -> void:
	_player_fw.stance = stance
	if _uses_player_aim():
		_sync_aim_marker()
	_is_backhand_preview = stance == TableSpec.Stance.BACKHAND
	if _player_rig != null and (_court_mode != CourtMode.SHOWCASE or not _manual_spin_locked):
		match stance:
			TableSpec.Stance.FOREHAND:
				_player_rig.set_spin_tilt(TableSpec.ShotMode.DRIVE, 0.25, 0.0, false, false, false, RacketTiltModifier.BlendMode.ADDITIVE)
			TableSpec.Stance.BACKHAND:
				_player_rig.set_spin_tilt(TableSpec.ShotMode.DRIVE, 0.25, 0.0, true, false, false, RacketTiltModifier.BlendMode.ADDITIVE)
			TableSpec.Stance.PUSH:
				_player_rig.set_spin_tilt(TableSpec.ShotMode.PUSH, -0.65, 0.0, false, false, false, RacketTiltModifier.BlendMode.ADDITIVE)
	_sync_controlling_strike_zone()
	_update_hud()


func _release_player_stroke(screen_pos: Vector2) -> void:
	if _stroke_committed_this_hold or _replay_active or _serve_toss_active:
		return
	if _court_mode == CourtMode.HUMAN_VS_AI and _rally_state.phase == RallyState.Phase.WAITING_SERVE:
		if _rally_state.server == TableSpec.CourtSide.PLAYER:
			_update_mouse_aim(screen_pos)
			_start_serve_toss(TableSpec.CourtSide.PLAYER)
		return
	if not _stroke_charge_active:
		return

	# A release consumes this gesture even when the ball is still out of reach.
	_stroke_committed_this_hold = true
	_stroke_charge_active = false
	if (
		_player_hit_cooldown > 0.0 or not _ball_state.is_live
		or _ball_state.last_hit_by != TableSpec.CourtSide.OPPONENT or _ball_state.bounces_player_side != 1
		or (_court_mode == CourtMode.HUMAN_VS_AI and _rally_state.phase != RallyState.Phase.IN_RALLY)
	):
		_preparation = 0.0
		return
	var reach := PlayerFootworkSim.evaluate_contact(_player_fw, _ball_state.position)
	if not reach.reachable:
		_preparation = 0.0
		_last_player_shot_label = "MISS | Ball out of reach"
		return
	_update_mouse_aim(screen_pos)
	_execute_player_strike(reach)


func _execute_player_strike(p_eval: StrikeReachEval) -> void:
	_player_hit_cooldown = 0.26
	var chord := StrokeGestureSolver.resolve_spin_chord(
		_held_spin_buttons[&"top"], _held_spin_buttons[&"back"],
		_held_spin_buttons[&"left"], _held_spin_buttons[&"right"], _held_spin_buttons[&"flat"]
	)
	var charge := minf(_preparation, smoothstep(0.35, 0.85, p_eval.effective_balance))
	var req := StrokeGestureSolver.held_shot(_player_fw.stance, chord, charge, _aim_target_xz)
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = _ball_state.position
	req.incoming_velocity = _ball_state.velocity
	req.incoming_spin = _ball_state.spin
	req.in_sweet_spot = p_eval.in_sweet_spot
	req.balance = p_eval.effective_balance
	req.rubber = _active_rubber()
	req.auto_racket_angle = _game_config.auto_racket_angle
	req.ball_speed_mult = _game_config.ball_speed_mult_for_request(req, false)
	req.timing_window_scale = _game_config.timing_window_scale()
	req.early_rise_timing_mult = _game_config.early_rise_timing_mult()
	req.timing_error = StrokeGestureSolver.compute_timing_error(
		_ball_state.position.z,
		_player_fw.position_xz.y,
		TableSpec.CourtSide.PLAYER,
		_ball_state.velocity.y
	)

	_apply_spin_impact(req)
	var res: ShotResult = ShotSolver.solve(req)
	_player_fw = PlayerFootworkSim.apply_contact_result(_player_fw, p_eval)
	_apply_shot_to_ball(req, res, TableSpec.CourtSide.PLAYER)
	if _is_match_mode():
		_rally_state = RallyRules.on_shot_hit(_rally_state, TableSpec.CourtSide.PLAYER, res.quality)
	elif _court_mode == CourtMode.PRACTICE:
		_drill_manager.record_return(res.quality)
		_sync_practice_panel_ui()
	_rally_stats.record_shot(TableSpec.CourtSide.PLAYER, res, _rally_state.rally_hits)

	if res.is_smash or (res.quality == TableSpec.ShotQuality.SWEET_SPOT and res.launch_velocity.length() > 13.5):
		_hitstop_timer = 0.032 if res.is_smash else 0.020
		_camera_shake_timer = 0.18 if res.is_smash else 0.11
		_camera_shake_amp = 0.038 if res.is_smash else 0.018

	_last_player_shot_label = "%s %s | %.0f%% | %.1f rps | %.1f m/s | Pitch %+.0fd %s%s" % [
		TableSpec.ShotMode.keys()[req.mode], TableSpec.ShotQuality.keys()[res.quality],
		charge * 100.0, res.launch_spin.length() / TAU,
		res.launch_velocity.length(),
		res.applied_face_pitch_deg,
		"Auto" if res.assist_used else "Man",
		" | STUMBLE!" if p_eval.triggers_stumble else (" | KILL SMASH!" if res.is_smash else ""),
	]
	if _player_rig != null:
		_player_rig.play_shot(req, res, p_eval.is_backhand)


func _apply_spin_impact(req: ShotRequest) -> void:
	req.table_spin_impact = _game_config.table_spin_impact
	req.racket_spin_impact = _game_config.racket_spin_impact


func _apply_shot_to_ball(req: ShotRequest, res: ShotResult, striker: TableSpec.CourtSide, is_serve_shot: bool = false) -> void:
	var human_contact := striker == TableSpec.CourtSide.PLAYER and _uses_player_aim()
	if human_contact and not _hardcore_enabled:
		_show_player_contact(req, res, is_serve_shot)
	_flight_elapsed = 0.0
	_player_bounce_at = -1.0
	_preparation = 0.0
	if _sfx != null:
		_sfx.play_racket_hit(req, res)
	if _keep_ghost_trail and _trail_points.size() > 4:
		_ghost_points = _trail_points.duplicate()
		_ghost_color = Color(_trail_material.albedo_color.r, _trail_material.albedo_color.g, _trail_material.albedo_color.b, 0.35)
		_ghost_material.albedo_color = _ghost_color
		_rebuild_trail(_ghost_mesh, _ghost_points)

	_last_request = req
	_last_result = res
	_active_shot_dir_z = -1.0 if striker == TableSpec.CourtSide.PLAYER else 1.0
	_post_bounce_timer = -1.0
	_recorded_first_bounce = false
	_bounce_marker.visible = false
	_trail_points.clear()

	_ball_state = BallState.new()
	_ball_state.position = req.contact_position
	_ball_state.velocity = res.launch_velocity
	_ball_state.spin = res.launch_spin
	_ball_state.last_hit_by = striker
	_ball_state.is_serve = is_serve_shot
	_ball_state.is_live = true

	var target: Vector2 = req.target_xz if is_serve_shot else StrokeProfile.resolve_target_xz(req)
	if _uses_player_aim():
		_sync_aim_marker()
	else:
		_target_marker.position = Vector3(target.x, TableSpec.TABLE_HEIGHT + 0.003, target.y)
		_target_marker.visible = req.mode != TableSpec.ShotMode.PUSH or _court_mode != CourtMode.SHOWCASE

	_append_trail_point(_ball_state.position)
	_apply_aura_style()
	if _court_effects != null and not _hardcore_enabled:
		var aura_color: Color = SpinAura.color_for_spin(_ball_state.spin, _active_shot_dir_z)
		_court_effects.spawn_contact_flash(res.contact_point, res.face_normal, res.racket_velocity, aura_color, res.assist_used)
	_sync_ball_visuals(0.0)


func _show_player_contact(req: ShotRequest, res: ShotResult, is_serve: bool) -> void:
	var surface_point := req.contact_position - res.face_normal.normalized() * TableSpec.BALL_RADIUS
	_player_contact_marker.position = surface_point
	_player_contact_marker.show()
	var stroke: String = SpinAura.describe_shot_and_spin(req, res, is_serve)["shot_label"]
	var quality: String = TableSpec.ShotQuality.keys()[res.quality].replace("_", " ")
	if res.quality == TableSpec.ShotQuality.SPIN_MISMATCH:
		var kick := res.racket_spin_delta
		var direction := "LIFT" if kick.y > 0.0 else "DROP"
		if absf(kick.x) > absf(kick.y):
			direction = "RIGHT" if kick.x > 0.0 else "LEFT"
		quality += " / " + direction
	var time_text := "%d ms since incoming strike" % roundi(_flight_elapsed * 1000.0)
	if is_serve:
		time_text = "%d ms after toss" % roundi(_serve_toss_timer * 1000.0)
	elif _player_bounce_at >= 0.0:
		time_text = "%d ms after bounce" % roundi((_flight_elapsed - _player_bounce_at) * 1000.0)
	_player_contact_label.position = surface_point + Vector3(0, 0.18, 0)
	_player_contact_label.text = "%s  %s\n%s" % [stroke, quality, time_text]
	_player_contact_label.show()
	_contact_feedback_until = _clock_sec + 1.15


func _uses_player_aim() -> bool:
	return _court_mode in [CourtMode.PRACTICE, CourtMode.HUMAN_VS_AI]


func _update_mouse_aim(screen_pos: Vector2) -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var uv := (screen_pos / vp).clamp(Vector2.ZERO, Vector2.ONE)
	var aim := Vector2(lerpf(-TableSpec.HALF_WIDTH, TableSpec.HALF_WIDTH, uv.x), lerpf(-1.26, -0.20, uv.y))
	# The close-up camera looks away from the receiving half. It uses screen coordinates.
	if _camera != null and _camera_index != 3:
		var origin := _camera.project_ray_origin(screen_pos)
		var direction := _camera.project_ray_normal(screen_pos)
		if direction.y < -0.001:
			var hit := origin + direction * ((TableSpec.TABLE_HEIGHT - origin.y) / direction.y)
			aim = Vector2(hit.x, hit.z)
		else:
			aim = Vector2(_aim_target_xz.x, -1.31)
	_aim_target_xz = aim.clamp(Vector2(-TableSpec.HALF_WIDTH + 0.05, -1.31), Vector2(TableSpec.HALF_WIDTH - 0.05, -0.20))
	_sync_aim_marker()


func _sync_aim_marker() -> void:
	if _target_marker == null:
		return
	var marker := _aim_target_xz
	if _player_fw.stance == TableSpec.Stance.PUSH:
		marker.y = clampf(marker.y, -StrokeProfile.PUSH_DEEP, -StrokeProfile.PUSH_SHORT)
	_target_marker.position = Vector3(marker.x, TableSpec.TABLE_HEIGHT + 0.005, marker.y)
	_target_marker.show()


func _read_wasd_vector() -> Vector2:
	var v: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		v.y += 1.0
	if Input.is_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		v.x += 1.0
	return v.normalized() if v.length() > 1.0 else v


func _current_lateral_bias() -> float:
	if Input.is_key_pressed(KEY_D):
		return 0.75
	if Input.is_key_pressed(KEY_A):
		return -0.75
	return 0.0


func _sync_ball_visuals(visual_dt: float) -> void:
	_ball_root.position = _ball_state.position
	var spin_rate: float = _ball_state.spin.length()
	if spin_rate > 0.01:
		var axis: Vector3 = _ball_state.spin / spin_rate
		var angle: float = minf(spin_rate * visual_dt * 0.25, 0.8)
		_ball_mesh.rotate(axis, angle)

	var aura_scale: float = 1.0 + 0.45 * SpinAura.spin_intensity(_ball_state.spin)
	_aura_ring.scale = Vector3.ONE * aura_scale
	if spin_rate > 12.0:
		_aura_spin_phase = fmod(_aura_spin_phase + spin_rate * visual_dt * 0.18, TAU)
		var spin_axis: Vector3 = _ball_state.spin / spin_rate
		var ref_vec: Vector3 = Vector3.FORWARD if absf(spin_axis.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var tangent_x: Vector3 = ref_vec.cross(spin_axis).normalized()
		var tangent_z: Vector3 = spin_axis.cross(tangent_x).normalized()
		var spin_rot: Basis = Basis(spin_axis, _aura_spin_phase)
		_aura_ring.basis = (spin_rot * Basis(tangent_x, spin_axis, tangent_z)).scaled(Vector3.ONE * aura_scale)
	elif _camera != null:
		var to_cam: Vector3 = _camera.global_position - _aura_ring.global_position
		if to_cam.length_squared() > 0.0001:
			var up_vec: Vector3 = Vector3.FORWARD if absf(to_cam.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
			_aura_ring.look_at(_camera.global_position, up_vec)
			_aura_ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)


	if _court_effects != null:
		_court_effects.update_ball_shadow(_ball_state.position, true)


func _update_dynamic_camera(delta: float) -> void:
	if _camera == null:
		return
	var target_fov: float = 46.0 if _focus_enabled else 52.0
	_camera.fov = lerpf(_camera.fov, target_fov, clampf(1.0 - exp(-10.0 * delta), 0.0, 1.0))
	var shake_offset: Vector3 = Vector3.ZERO
	if _camera_shake_timer > 0.0:
		var decay: float = clampf(_camera_shake_timer / 0.18, 0.0, 1.0)
		shake_offset = Vector3(
			sin(_clock_sec * 95.0) * _camera_shake_amp * decay,
			cos(_clock_sec * 118.0) * _camera_shake_amp * 0.7 * decay,
			0.0
		)
	if _court_mode != CourtMode.SHOWCASE and _camera_index == 0:
		var track_x: float = _player_fw.position_xz.x * 0.45
		var track_z: float = maxf(2.92, _player_fw.position_xz.y + 1.18)
		var desired_pos: Vector3 = Vector3(track_x, 2.04, track_z) + shake_offset
		_camera.position = _camera.position.lerp(desired_pos, clampf(1.0 - exp(-8.0 * delta), 0.0, 1.0))
		_camera.look_at(Vector3(track_x * 0.45, 0.84, -0.35), Vector3.UP)
	elif shake_offset.length_squared() > 0.0:
		_camera.position += shake_offset * 0.25


static func build_showcase_preset_request(
	preset_id: int,
	rubber: RubberProfile,
	auto_racket_angle: bool,
	game_config: GameConfig
) -> Dictionary:
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.0, 0.98, 1.15)
	req.target_xz = Vector2(0.0, -0.95)
	req.balance = 1.0
	req.timing_error = 0.0
	req.rubber = rubber
	req.auto_racket_angle = auto_racket_angle
	var preset_name: String = ""

	match preset_id:
		1:
			preset_name = "1: Topspin Power Drive (Orange)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.95
			req.sidespin_input = 0.0
			req.stroke_speed = 0.82
			req.stroke_distance = 0.78
			req.in_sweet_spot = true
		2:
			preset_name = "2: Heavy Backspin Chop (Cyan)"
			req.mode = TableSpec.ShotMode.CHOP
			req.contact_position = Vector3(0.0, 0.92, 1.22)
			req.incoming_velocity = Vector3(0.0, -0.5, 9.5)
			req.incoming_spin = TableSpec.spin_for_travel_direction(240.0, 0.0, 1.0)
			req.topspin_input = -1.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.85
			req.stroke_distance = 0.80
			req.in_sweet_spot = true
		3:
			preset_name = "3: Right Sidespin Hook + Bounce Kick (Lime)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.15
			req.sidespin_input = 1.0
			req.stroke_speed = 0.80
			req.target_xz = Vector2(0.22, -0.95)
		4:
			preset_name = "4: Left Sidespin Hook + Bounce Kick (Magenta)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.15
			req.sidespin_input = -1.0
			req.stroke_speed = 0.80
			req.target_xz = Vector2(-0.22, -0.95)
		5:
			preset_name = "5: Slow High-Spin Loop vs Heavy Backspin"
			req.mode = TableSpec.ShotMode.DRIVE
			req.incoming_velocity = Vector3(0.0, -0.4, 7.5)
			req.incoming_spin = TableSpec.spin_for_travel_direction(-300.0, 0.0, 1.0)
			req.topspin_input = 1.0
			req.sidespin_input = 0.35
			req.stroke_speed = 0.36
			req.in_sweet_spot = true
			req.target_xz = Vector2(0.18, -1.05)
		6:
			preset_name = "6: Short Ghost Push (Heavy Check Near Net)"
			req.mode = TableSpec.ShotMode.PUSH
			req.contact_position = Vector3(0.0, 0.92, 0.95)
			req.incoming_velocity = Vector3(0.0, -0.35, 4.6)
			req.incoming_spin = TableSpec.spin_for_travel_direction(-180.0, 0.0, 1.0)
			req.topspin_input = -1.0
			req.stroke_distance = 0.12
			req.stroke_speed = 0.92
			req.in_sweet_spot = true
			req.target_xz = Vector2(0.0, -0.52)
		7:
			preset_name = "7: Long Push (Deep Baseline)"
			req.mode = TableSpec.ShotMode.PUSH
			req.contact_position = Vector3(0.0, 0.92, 0.95)
			req.incoming_velocity = Vector3(0.0, -0.30, 5.2)
			req.incoming_spin = TableSpec.spin_for_travel_direction(-140.0, 0.0, 1.0)
			req.topspin_input = -0.85
			req.stroke_distance = 0.90
			req.stroke_speed = 0.78
			req.in_sweet_spot = true
			req.target_xz = Vector2(0.0, -1.16)
		8:
			preset_name = "8: High-Ball Kill Smash (21+ m/s)"
			req.mode = TableSpec.ShotMode.FLAT_HIT
			req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, 0.95)
			req.topspin_input = 0.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.95
			req.in_sweet_spot = true
			req.target_xz = Vector2(0.20, -1.05)
		9:
			preset_name = "9: Off-Balance Pop-Up Stumble"
			req.mode = TableSpec.ShotMode.DRIVE
			req.contact_position = Vector3(0.24, 0.94, 1.15)
			req.topspin_input = 0.45
			req.stroke_speed = 0.65
			req.balance = 0.22
			req.target_xz = Vector2(0.0, -0.90)

	if game_config != null:
		req.ball_speed_mult = game_config.ball_speed_mult_for_request(req, false)
	return {
		"name": preset_name,
		"request": req,
	}


func _fire_preset(preset_id: int, save_previous_as_ghost: bool = true, clear_inspector_locks: bool = true) -> void:
	if clear_inspector_locks:
		_inspect_action_locked = false
		_manual_spin_locked = false

	if save_previous_as_ghost and _keep_ghost_trail and _trail_points.size() > 4:
		_ghost_points = _trail_points.duplicate()
		_ghost_color = Color(_trail_material.albedo_color.r, _trail_material.albedo_color.g, _trail_material.albedo_color.b, 0.35)
		_ghost_material.albedo_color = _ghost_color
		_rebuild_trail(_ghost_mesh, _ghost_points)

	_current_preset = preset_id
	_replay_buffer.clear()
	_sim_accumulator = 0.0
	_post_bounce_timer = -1.0
	_recorded_first_bounce = false
	_bounce_marker.visible = false
	_trail_points.clear()

	var preset_data: Dictionary = build_showcase_preset_request(
		preset_id,
		_active_rubber(),
		_game_config.auto_racket_angle,
		_game_config
	)
	_last_preset_name = String(preset_data["name"])
	var req: ShotRequest = preset_data["request"] as ShotRequest
	_last_request = req
	_apply_spin_impact(req)
	_last_result = ShotSolver.solve(req)
	_active_shot_dir_z = -1.0
	if _sfx != null:
		_sfx.play_racket_hit(req, _last_result)

	if _player_rig != null:
		if not _inspect_action_locked and not _manual_spin_locked:
			var played_action: StringName = _player_rig.play_shot(req, _last_result, _is_backhand_preview)
			var found_idx: int = RacketTiltSolver.EXPECTED_ACTIONS.find(played_action)
			if found_idx >= 0:
				_action_index = found_idx
			_manual_topspin = req.topspin_input
			_manual_sidespin = req.sidespin_input
		elif not _manual_spin_locked:
			_player_rig.set_spin_tilt(req.mode, req.topspin_input, req.sidespin_input, _is_backhand_preview, _last_result.is_smash, false)
			_manual_topspin = req.topspin_input
			_manual_sidespin = req.sidespin_input

	_ball_state = BallState.new()
	_ball_state.position = req.contact_position
	_ball_state.velocity = _last_result.launch_velocity
	_ball_state.spin = _last_result.launch_spin
	_ball_state.last_hit_by = TableSpec.CourtSide.PLAYER

	_target_marker.position = Vector3(req.target_xz.x, TableSpec.TABLE_HEIGHT + 0.003, req.target_xz.y)
	_target_marker.visible = req.mode != TableSpec.ShotMode.PUSH

	_append_trail_point(_ball_state.position)
	_rebuild_zero_spin_reference(req.contact_position, _last_result.launch_velocity)
	_apply_aura_style()
	if _court_effects != null and not _hardcore_enabled:
		var aura_color: Color = SpinAura.color_for_spin(_ball_state.spin, _active_shot_dir_z)
		_court_effects.spawn_contact_flash(
			_last_result.contact_point,
			_last_result.face_normal,
			_last_result.racket_velocity,
			aura_color,
			_last_result.assist_used
		)
	_sync_ball_visuals(0.0)
	_update_hud()


func _rebuild_zero_spin_reference(start_pos: Vector3, launch_vel: Vector3) -> void:
	if _zero_spin_mesh == null or _zero_spin_node == null:
		return
	_zero_spin_node.visible = _show_zero_spin_ref and _court_mode == CourtMode.SHOWCASE
	if not _zero_spin_node.visible:
		_zero_spin_mesh.clear_surfaces()
		return
	var pts: Array[Vector3] = [start_pos]
	var ref_ball: BallState = BallState.new()
	ref_ball.position = start_pos
	ref_ball.velocity = launch_vel
	ref_ball.spin = Vector3.ZERO
	ref_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	for _i: int in range(180):
		var sr: StepResult = BallPhysics.step(ref_ball, TableSpec.FIXED_DT * 2.0, _game_config.table_spin_impact)
		ref_ball = sr.state
		pts.append(ref_ball.position)
		if not ref_ball.is_live or ref_ball.position.length() > 4.2:
			break
	_rebuild_trail(_zero_spin_mesh, pts)


func _apply_aura_style() -> void:
	var spin_color: Color = SpinAura.color_for_spin(_ball_state.spin, _active_shot_dir_z)
	if _hardcore_enabled:
		_aura_ring.visible = false
		_trail_material.albedo_color = Color(0.85, 0.88, 0.92, 0.35)
		_trail_material.emission = Color(0.2, 0.2, 0.2)
	else:
		_aura_ring.visible = SpinAura.spin_intensity(_ball_state.spin) > 0.08
		_aura_material.albedo_color = Color(spin_color.r, spin_color.g, spin_color.b, 0.75)
		_aura_material.emission = spin_color * 1.4
		_trail_material.albedo_color = Color(spin_color.r, spin_color.g, spin_color.b, 0.85)
		_trail_material.emission = spin_color * 1.2


func _append_trail_point(pos: Vector3) -> void:
	if _trail_points.size() > 0 and _trail_points[_trail_points.size() - 1].distance_squared_to(pos) < 0.00025:
		return
	_trail_points.append(pos)
	if _trail_points.size() > _MAX_TRAIL_POINTS:
		_trail_points.pop_front()
	_rebuild_trail(_trail_mesh, _trail_points)


func _rebuild_trail(mesh: ImmediateMesh, points: Array[Vector3]) -> void:
	mesh.clear_surfaces()
	if points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for pt: Vector3 in points:
		mesh.surface_add_vertex(pt)
	mesh.surface_end()


func _build_environment() -> void:
	CourtArenaBuilder.build_environment(self)


func _build_court() -> void:
	_net_visual_root = CourtArenaBuilder.build_court(self)


func _build_players() -> void:
	_player_rig = PlayerRigController.new()
	_player_rig.name = "PlayerRigController"
	_player_rig.position = Vector3(0.18, 0.0, 1.84)
	_player_rig.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(_player_rig)
	_player_rig.set_body_tint(Color("#4E74AE"))

	_player_zone_visual = StrikeZoneVisual.new()
	_player_zone_visual.name = "PlayerStrikeZoneVisual"
	_player_zone_visual.visible = false
	add_child(_player_zone_visual)

	_opp_rig = PlayerRigController.new()
	_opp_rig.name = "OpponentRigController"
	_opp_rig.position = Vector3(-0.18, 0.0, -1.84)
	_opp_rig.rotation_degrees = Vector3.ZERO
	add_child(_opp_rig)
	_opp_rig.set_body_silhouette_alpha(1.0)
	_sync_opponent_kit_color()
	_sync_rig_speed_scale()


func _sync_opponent_kit_color() -> void:
	if _opp_rig == null:
		return
	match _ai_rubber_index:
		1:
			_opp_rig.set_body_tint(Color("#723244"))
		2:
			_opp_rig.set_body_tint(Color("#2D5646"))
		3:
			_opp_rig.set_body_tint(Color("#543A68"))
		_:
			_opp_rig.set_body_tint(Color("#2E384B"))


func _sync_rig_speed_scale() -> void:
	var sim_scale: float = _effective_sim_scale()
	if _player_rig != null:
		_player_rig.set_speed_scale(sim_scale)
	if _opp_rig != null:
		_opp_rig.set_speed_scale(sim_scale)


func _effective_sim_scale() -> float:
	return _game_config.time_scale() * (_FOCUS_TIME_SCALE if _focus_enabled else 1.0)


func _sync_controlling_strike_zone(precomputed_eval: StrikeReachEval = null) -> void:
	if _player_zone_visual == null:
		return
	_player_zone_visual.visible = not _hardcore_enabled
	if not _player_zone_visual.visible:
		return
	var eval: StrikeReachEval = precomputed_eval
	if eval == null:
		var probe_pos: Vector3 = _ball_state.position
		if _court_mode == CourtMode.SHOWCASE:
			var side_offset: float = 0.36
			match _player_fw.stance:
				TableSpec.Stance.BACKHAND:
					side_offset = -0.30
				TableSpec.Stance.PUSH:
					side_offset = 0.0
				_:
					side_offset = 0.36
			probe_pos = Vector3(
				_player_fw.position_xz.x + side_offset,
				0.0,
				_player_fw.position_xz.y - 0.50
			)
		eval = PlayerFootworkSim.evaluate_contact(_player_fw, probe_pos)
	_player_zone_visual.sync_state(_player_fw, eval)


func _toggle_config_panel() -> void:
	_show_menu(null if _config_panel.visible else _config_panel)


func _toggle_help_panel() -> void:
	_show_menu(null if _help_panel.visible else _help_panel)


func _menu_visible() -> bool:
	return _menu_scrim != null and _menu_scrim.visible


func _show_menu(panel: PanelContainer) -> void:
	_reset_hold()
	_config_panel.visible = panel == _config_panel
	_help_panel.visible = panel == _help_panel
	_menu_scrim.visible = panel != null
	_sync_input_assessment_ui()


func _change_game_speed(delta_level: int) -> void:
	_set_game_speed_level(_game_config.speed_level + delta_level)


func _set_game_speed_level(level: int) -> void:
	_game_config.set_speed_level(level)
	_save_game_config()
	_sync_rig_speed_scale()
	_sync_config_controls_ui()
	_update_hud()


func _on_speed_slider_changed(val: float) -> void:
	var lvl: int = int(roundf(val))
	if lvl != _game_config.speed_level:
		_set_game_speed_level(lvl)


func _change_ball_pace(delta_level: int) -> void:
	_set_ball_pace_level(_game_config.ball_pace_level + delta_level)


func _set_ball_pace_level(level: int) -> void:
	_game_config.set_ball_pace_level(level)
	_save_game_config()
	_sync_config_controls_ui()
	_update_hud()


func _on_ball_pace_slider_changed(val: float) -> void:
	var lvl: int = int(roundf(val))
	if lvl != _game_config.ball_pace_level:
		_set_ball_pace_level(lvl)


func _toggle_auto_racket_angle() -> void:
	_set_auto_racket_angle(not _game_config.auto_racket_angle)


func _set_auto_racket_angle(enabled: bool) -> void:
	_game_config.set_auto_racket_angle(enabled)
	_save_game_config()
	_sync_config_controls_ui()
	if _court_mode == CourtMode.SHOWCASE:
		_fire_preset(_current_preset, true, false)
	else:
		_update_hud()


func _change_move_speed(delta_level: int) -> void:
	_set_move_speed_level(_game_config.move_speed_level + delta_level)


func _set_move_speed_level(level: int) -> void:
	_game_config.set_move_speed_level(level)
	_save_game_config()
	_sync_config_controls_ui()
	_update_hud()


func _on_move_speed_slider_changed(val: float) -> void:
	var lvl: int = int(roundf(val))
	if lvl != _game_config.move_speed_level:
		_set_move_speed_level(lvl)


func _change_timing_strictness(delta_level: int) -> void:
	_set_timing_strictness_level(_game_config.timing_strictness_level + delta_level)


func _set_timing_strictness_level(level: int) -> void:
	_game_config.set_timing_strictness_level(level)
	_save_game_config()
	_sync_config_controls_ui()
	_update_hud()


func _on_strict_slider_changed(val: float) -> void:
	var lvl: int = int(roundf(val))
	if lvl != _game_config.timing_strictness_level:
		_set_timing_strictness_level(lvl)


func _change_shot_speed(cat: GameConfig.ShotSpeedCategory, delta_level: int) -> void:
	_set_shot_speed_level(cat, _game_config.get_shot_speed_level(cat) + delta_level)


func _set_shot_speed_level(cat: GameConfig.ShotSpeedCategory, level: int) -> void:
	_game_config.set_shot_speed_level(cat, level)
	_save_game_config()
	_sync_config_controls_ui()
	_update_hud()


func _on_shot_speed_slider_changed(val: float, cat: GameConfig.ShotSpeedCategory) -> void:
	var lvl: int = int(roundf(val))
	if lvl != _game_config.get_shot_speed_level(cat):
		_set_shot_speed_level(cat, lvl)


func _reset_config_defaults() -> void:
	_game_config.reset_defaults()
	_save_game_config()
	_sync_rig_speed_scale()
	_sync_config_controls_ui()
	_update_hud()


func _set_table_spin_impact(value: float) -> void:
	_game_config.set_table_spin_impact(value)
	_save_game_config()
	_sync_config_controls_ui()


func _set_racket_spin_impact(value: float) -> void:
	_game_config.set_racket_spin_impact(value)
	_save_game_config()
	_sync_config_controls_ui()


func _sync_config_controls_ui() -> void:
	if _table_spin_slider != null:
		_table_spin_slider.set_value_no_signal(_game_config.table_spin_impact)
		_table_spin_value.text = "%.2fx" % _game_config.table_spin_impact
	if _racket_spin_slider != null:
		_racket_spin_slider.set_value_no_signal(_game_config.racket_spin_impact)
		_racket_spin_value.text = "%.2fx" % _game_config.racket_spin_impact
	if _speed_slider != null and int(roundf(_speed_slider.value)) != _game_config.speed_level:
		_speed_slider.set_value_no_signal(float(_game_config.speed_level))
	if _speed_value_label != null:
		_speed_value_label.text = "%d/10 (%.2fx)" % [_game_config.speed_level, _game_config.time_scale()]
	if _ball_pace_slider != null and int(roundf(_ball_pace_slider.value)) != _game_config.ball_pace_level:
		_ball_pace_slider.set_value_no_signal(float(_game_config.ball_pace_level))
	if _ball_pace_value_label != null:
		_ball_pace_value_label.text = "%d/10 (%.2fx)" % [_game_config.ball_pace_level, _game_config.ball_pace_scale()]
	if _auto_angle_btn != null:
		_auto_angle_btn.text = "ON (Auto Pitch)" if _game_config.auto_racket_angle else "OFF (Manual Fixed)"
		_apply_pill_button_style(_auto_angle_btn, _game_config.auto_racket_angle)
	if _move_speed_slider != null and int(roundf(_move_speed_slider.value)) != _game_config.move_speed_level:
		_move_speed_slider.set_value_no_signal(float(_game_config.move_speed_level))
	if _move_speed_value_label != null:
		_move_speed_value_label.text = "%d/10 (%.2fx)" % [_game_config.move_speed_level, _game_config.move_speed_scale()]
	if _strict_slider != null and int(roundf(_strict_slider.value)) != _game_config.timing_strictness_level:
		_strict_slider.set_value_no_signal(float(_game_config.timing_strictness_level))
	if _strict_value_label != null:
		_strict_value_label.text = "%d/10 (Early %.2fx)" % [_game_config.timing_strictness_level, _game_config.early_rise_timing_mult()]
	for cat_key: Variant in _shot_speed_sliders.keys():
		var cat: GameConfig.ShotSpeedCategory = int(cat_key) as GameConfig.ShotSpeedCategory
		var slider: HSlider = _shot_speed_sliders[cat_key] as HSlider
		var val_lbl: Label = _shot_speed_value_labels[cat_key] as Label
		var lvl: int = _game_config.get_shot_speed_level(cat)
		if slider != null and int(roundf(slider.value)) != lvl:
			slider.set_value_no_signal(float(lvl))
		if val_lbl != null:
			val_lbl.text = "%d/10 (%.2fx)" % [lvl, _game_config.shot_speed_scale(cat)]
	if _hud_config_summary != null:
		var stance_name: String = TableSpec.Stance.keys()[_player_fw.stance]
		_hud_config_summary.text = "Stance [Q/E/R]: %s | Spd %d | Pace %d | AutoAngle %s | Move %d" % [
			stance_name,
			_game_config.speed_level,
			_game_config.ball_pace_level,
			"ON" if _game_config.auto_racket_angle else "OFF",
			_game_config.move_speed_level,
		]


func _sync_input_assessment_ui() -> void:
	for k: StringName in _mouse_btn_pills.keys():
		_set_mouse_input_indicator(k, bool(_held_spin_buttons.get(k, false)))
	_sync_config_controls_ui()


func _set_mouse_input_indicator(key: StringName, held: bool) -> void:
	var pill := _mouse_btn_pills.get(key) as PanelContainer
	if pill != null:
		var style := pill.get_theme_stylebox("panel") as StyleBoxFlat
		style.bg_color = Color("#215c5c") if held else Color("#233247")
		style.border_color = Color("#73e2d3") if held else Color("#385069")


func _load_game_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_CONFIG_FILE_PATH) == OK:
		_game_config.set_table_spin_impact(float(cfg.get_value("gameplay", "table_spin_impact", GameConfig.DEFAULT_TABLE_SPIN_IMPACT)))
		_game_config.set_racket_spin_impact(float(cfg.get_value("gameplay", "racket_spin_impact", GameConfig.DEFAULT_RACKET_SPIN_IMPACT)))
		_game_config.set_speed_level(int(cfg.get_value("gameplay", "speed_level", GameConfig.DEFAULT_SPEED_LEVEL)))
		_game_config.set_ball_pace_level(int(cfg.get_value("gameplay", "ball_pace_level", GameConfig.DEFAULT_BALL_PACE_LEVEL)))
		_game_config.set_auto_racket_angle(bool(cfg.get_value("gameplay", "auto_racket_angle", GameConfig.DEFAULT_AUTO_RACKET_ANGLE)))
		_game_config.set_move_speed_level(int(cfg.get_value("gameplay", "move_speed_level", GameConfig.DEFAULT_MOVE_SPEED_LEVEL)))
		_game_config.set_timing_strictness_level(int(cfg.get_value("gameplay", "timing_strictness_level", GameConfig.DEFAULT_TIMING_STRICTNESS_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.TOPSPIN, int(cfg.get_value("gameplay", "topspin_speed_level", GameConfig.DEFAULT_TOPSPIN_SPEED_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.SIDESPIN, int(cfg.get_value("gameplay", "sidespin_speed_level", GameConfig.DEFAULT_SIDESPIN_SPEED_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.CHOP, int(cfg.get_value("gameplay", "chop_speed_level", GameConfig.DEFAULT_CHOP_SPEED_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.PUSH, int(cfg.get_value("gameplay", "push_speed_level", GameConfig.DEFAULT_PUSH_SPEED_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.FLAT_SMASH, int(cfg.get_value("gameplay", "flat_smash_speed_level", GameConfig.DEFAULT_FLAT_SMASH_SPEED_LEVEL)))
		_game_config.set_shot_speed_level(GameConfig.ShotSpeedCategory.SERVE, int(cfg.get_value("gameplay", "serve_speed_level", GameConfig.DEFAULT_SERVE_SPEED_LEVEL)))


func _save_game_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("gameplay", "speed_level", _game_config.speed_level)
	cfg.set_value("gameplay", "table_spin_impact", _game_config.table_spin_impact)
	cfg.set_value("gameplay", "racket_spin_impact", _game_config.racket_spin_impact)
	cfg.set_value("gameplay", "ball_pace_level", _game_config.ball_pace_level)
	cfg.set_value("gameplay", "auto_racket_angle", _game_config.auto_racket_angle)
	cfg.set_value("gameplay", "move_speed_level", _game_config.move_speed_level)
	cfg.set_value("gameplay", "timing_strictness_level", _game_config.timing_strictness_level)
	cfg.set_value("gameplay", "topspin_speed_level", _game_config.topspin_speed_level)
	cfg.set_value("gameplay", "sidespin_speed_level", _game_config.sidespin_speed_level)
	cfg.set_value("gameplay", "chop_speed_level", _game_config.chop_speed_level)
	cfg.set_value("gameplay", "push_speed_level", _game_config.push_speed_level)
	cfg.set_value("gameplay", "flat_smash_speed_level", _game_config.flat_smash_speed_level)
	cfg.set_value("gameplay", "serve_speed_level", _game_config.serve_speed_level)
	cfg.save(_CONFIG_FILE_PATH)


func _cycle_rig_action(step: int) -> void:
	if _player_rig == null:
		return
	var total: int = RacketTiltSolver.EXPECTED_ACTIONS.size()
	_action_index = posmod(_action_index + step, total)
	_inspect_action_locked = true
	var action_name: StringName = RacketTiltSolver.EXPECTED_ACTIONS[_action_index]
	_player_rig.play_action(action_name, 0.12, true)
	_update_hud()


func _adjust_manual_spin(delta_topspin: float, delta_sidespin: float) -> void:
	_manual_topspin = snappedf(clampf(_manual_topspin + delta_topspin, -1.0, 1.0), _SPIN_INPUT_STEP)
	_manual_sidespin = snappedf(clampf(_manual_sidespin + delta_sidespin, -1.0, 1.0), _SPIN_INPUT_STEP)
	_manual_spin_locked = true
	_apply_manual_spin_tilt()
	_update_hud()


func _reset_manual_spin() -> void:
	_manual_topspin = 0.0
	_manual_sidespin = 0.0
	_manual_spin_locked = true
	_apply_manual_spin_tilt()
	_update_hud()


func _toggle_backhand_preview() -> void:
	_is_backhand_preview = not _is_backhand_preview
	_player_fw.stance = TableSpec.Stance.BACKHAND if _is_backhand_preview else TableSpec.Stance.FOREHAND
	if _player_rig != null:
		if _manual_spin_locked:
			_apply_manual_spin_tilt()
		elif _last_request != null and _last_result != null:
			if _inspect_action_locked:
				_player_rig.set_spin_tilt(
					_last_request.mode,
					_last_request.topspin_input,
					_last_request.sidespin_input,
					_is_backhand_preview,
					_last_result.is_smash,
					false
				)
			else:
				var played_action: StringName = _player_rig.play_shot(_last_request, _last_result, _is_backhand_preview)
				var found_idx: int = RacketTiltSolver.EXPECTED_ACTIONS.find(played_action)
				if found_idx >= 0:
					_action_index = found_idx
	_sync_controlling_strike_zone()
	_update_hud()


func _apply_manual_spin_tilt() -> void:
	if _player_rig == null:
		return
	var mode: TableSpec.ShotMode = TableSpec.ShotMode.FLAT_HIT
	if _manual_topspin > 0.01:
		mode = TableSpec.ShotMode.DRIVE
	elif _manual_topspin < -0.01:
		mode = TableSpec.ShotMode.CHOP
	_player_rig.set_spin_tilt(mode, _manual_topspin, _manual_sidespin, _is_backhand_preview, false, false)


func _build_ball_and_trails() -> void:
	_ball_root = Node3D.new()
	add_child(_ball_root)

	_ball_mesh = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = TableSpec.BALL_RADIUS
	sphere.height = TableSpec.BALL_RADIUS * 2.0
	sphere.radial_segments = 24
	sphere.rings = 16
	_ball_mesh.mesh = sphere

	var ball_mat: StandardMaterial3D = StandardMaterial3D.new()
	ball_mat.albedo_color = Color("#FFFDF5")
	ball_mat.roughness = 0.25
	_ball_mesh.material_override = ball_mat
	_ball_root.add_child(_ball_mesh)

	var seam: MeshInstance3D = MeshInstance3D.new()
	var seam_torus: TorusMesh = TorusMesh.new()
	seam_torus.inner_radius = TableSpec.BALL_RADIUS * 0.94
	seam_torus.outer_radius = TableSpec.BALL_RADIUS * 1.04
	seam.mesh = seam_torus
	var seam_mat: StandardMaterial3D = StandardMaterial3D.new()
	seam_mat.albedo_color = Color("#1F242D")
	seam.material_override = seam_mat
	_ball_mesh.add_child(seam)

	_aura_ring = MeshInstance3D.new()
	var aura_torus: TorusMesh = TorusMesh.new()
	aura_torus.inner_radius = TableSpec.BALL_RADIUS * 1.35
	aura_torus.outer_radius = TableSpec.BALL_RADIUS * 1.75
	_aura_ring.mesh = aura_torus
	_aura_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_aura_material = StandardMaterial3D.new()
	_aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_material.emission_enabled = true
	_aura_ring.material_override = _aura_material
	_ball_root.add_child(_aura_ring)

	var bead_mesh: SphereMesh = SphereMesh.new()
	bead_mesh.radius = TableSpec.BALL_RADIUS * 0.22
	bead_mesh.height = TableSpec.BALL_RADIUS * 0.44
	var bead_r: float = TableSpec.BALL_RADIUS * 1.56
	for bi: int in range(4):
		var ang: float = float(bi) * PI * 0.5
		var bead: MeshInstance3D = MeshInstance3D.new()
		bead.mesh = bead_mesh
		bead.material_override = _aura_material
		bead.position = Vector3(cos(ang) * bead_r, 0.0, sin(ang) * bead_r)
		_aura_ring.add_child(bead)

	_trail_mesh = ImmediateMesh.new()
	_trail_material = StandardMaterial3D.new()
	_trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_material.emission_enabled = true
	var trail_node: MeshInstance3D = MeshInstance3D.new()
	trail_node.mesh = _trail_mesh
	trail_node.material_override = _trail_material
	add_child(trail_node)

	_ghost_mesh = ImmediateMesh.new()
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.albedo_color = _ghost_color
	var ghost_node: MeshInstance3D = MeshInstance3D.new()
	ghost_node.mesh = _ghost_mesh
	ghost_node.material_override = _ghost_material
	add_child(ghost_node)

	_zero_spin_mesh = ImmediateMesh.new()
	var zero_mat: StandardMaterial3D = StandardMaterial3D.new()
	zero_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zero_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zero_mat.albedo_color = Color(0.62, 0.78, 0.96, 0.45)
	_zero_spin_node = MeshInstance3D.new()
	_zero_spin_node.mesh = _zero_spin_mesh
	_zero_spin_node.material_override = zero_mat
	add_child(_zero_spin_node)

	_target_marker = _make_ring(0.046, 0.065, Color("#FFD54F"))
	add_child(_target_marker)

	var contact_mesh := SphereMesh.new()
	contact_mesh.radius = 0.009
	contact_mesh.height = 0.018
	var contact_mat := StandardMaterial3D.new()
	contact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact_mat.albedo_color = Color("#FFF176")
	contact_mat.no_depth_test = true
	contact_mat.render_priority = 9
	_player_contact_marker = MeshInstance3D.new()
	_player_contact_marker.mesh = contact_mesh
	_player_contact_marker.material_override = contact_mat
	_player_contact_marker.hide()
	add_child(_player_contact_marker)

	_player_contact_label = Label3D.new()
	_player_contact_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_player_contact_label.font_size = 32
	_player_contact_label.pixel_size = 0.0016
	_player_contact_label.outline_size = 10
	_player_contact_label.no_depth_test = true
	_player_contact_label.render_priority = 10
	_player_contact_label.modulate = Color("#FFF4BE")
	_player_contact_label.hide()
	add_child(_player_contact_label)

	_bounce_marker = _make_ring(0.025, 0.045, Color("#00E676"))
	_bounce_marker.visible = false
	add_child(_bounce_marker)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 52.0
	add_child(_camera)
	_apply_camera_preset()


func _apply_camera_preset() -> void:
	match _camera_index:
		0:
			_camera.position = Vector3(0.0, 2.04, 2.98)
			_camera.look_at(Vector3(0.0, 0.84, -0.35), Vector3.UP)
		1:
			_camera.position = Vector3(2.88, 1.52, 0.0)
			_camera.look_at(Vector3(0.0, 0.88, 0.0), Vector3.UP)
		2:
			_camera.position = Vector3(0.0, 3.65, 0.01)
			_camera.look_at(Vector3(0.0, TableSpec.TABLE_HEIGHT, 0.0), Vector3.UP)
		3:
			_camera.position = Vector3(0.96, 1.32, 0.56)
			_camera.look_at(Vector3(0.24, 1.08, 1.66), Vector3.UP)
	if _player_rig != null:
		_player_rig.set_body_silhouette_alpha(_BEHIND_CAMERA_BODY_ALPHA if _camera_index == 0 else 1.0)


func _apply_pill_button_style(btn: Button, active: bool) -> void:
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.14, 0.44, 0.72, 0.94) if active else Color(0.12, 0.16, 0.24, 0.85)
	normal_sb.border_color = Color(0.45, 0.86, 1.0, 1.0) if active else Color(0.28, 0.38, 0.54, 0.65)
	normal_sb.set_border_width_all(1)
	normal_sb.set_corner_radius_all(5)
	normal_sb.content_margin_left = 10.0
	normal_sb.content_margin_right = 10.0
	normal_sb.content_margin_top = 3.0
	normal_sb.content_margin_bottom = 3.0
	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = normal_sb.bg_color.lightened(0.10)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)


func _sync_mode_buttons_ui() -> void:
	for mode_key: Variant in _mode_buttons.keys():
		var btn: Button = _mode_buttons[mode_key] as Button
		if btn != null:
			_apply_pill_button_style(btn, int(mode_key) == (_court_mode as int))


func _on_practice_category_selected(use_combos: bool) -> void:
	if use_combos:
		if not DrillManager.is_combination(_drill_manager.active_drill):
			_drill_manager.set_drill(DrillManager.all_combo_drills()[0])
	else:
		if DrillManager.is_combination(_drill_manager.active_drill):
			_drill_manager.set_drill(DrillManager.all_single_drills()[0])
	_sync_practice_panel_ui()
	if _court_mode == CourtMode.PRACTICE:
		_fire_ball_machine_feed()
		_update_hud()


func _on_practice_dropdown_selected(index: int) -> void:
	var list: Array[DrillManager.DrillType] = (
		DrillManager.all_combo_drills()
		if _practice_dropdown_is_combo
		else DrillManager.all_single_drills()
	)
	if index < 0 or index >= list.size():
		return
	_drill_manager.set_drill(list[index])
	_sync_practice_panel_ui()
	if _court_mode == CourtMode.PRACTICE:
		_fire_ball_machine_feed()
		_update_hud()


func _step_practice_drill_in_category(delta_idx: int) -> void:
	var is_combo: bool = DrillManager.is_combination(_drill_manager.active_drill)
	var list: Array[DrillManager.DrillType] = (
		DrillManager.all_combo_drills()
		if is_combo
		else DrillManager.all_single_drills()
	)
	var cur_idx: int = list.find(_drill_manager.active_drill)
	if cur_idx < 0:
		cur_idx = 0
	var next_idx: int = posmod(cur_idx + delta_idx, list.size())
	_drill_manager.set_drill(list[next_idx])
	_sync_practice_panel_ui()
	if _court_mode == CourtMode.PRACTICE:
		_fire_ball_machine_feed()
		_update_hud()


func _sync_practice_panel_ui() -> void:
	if _practice_panel == null:
		return
	_practice_panel.visible = _court_mode == CourtMode.PRACTICE
	var is_combo: bool = DrillManager.is_combination(_drill_manager.active_drill)
	if _practice_single_btn != null:
		_apply_pill_button_style(_practice_single_btn, not is_combo)
	if _practice_combo_btn != null:
		_apply_pill_button_style(_practice_combo_btn, is_combo)
	if _practice_dropdown != null:
		var list: Array[DrillManager.DrillType] = (
			DrillManager.all_combo_drills()
			if is_combo
			else DrillManager.all_single_drills()
		)
		if (not _practice_dropdown_populated) or _practice_dropdown_is_combo != is_combo:
			_practice_dropdown.clear()
			for d: DrillManager.DrillType in list:
				_practice_dropdown.add_item(DrillManager.drill_name(d))
			_practice_dropdown_is_combo = is_combo
			_practice_dropdown_populated = true
		var target_idx: int = list.find(_drill_manager.active_drill)
		if target_idx >= 0 and _practice_dropdown.selected != target_idx:
			_practice_dropdown.select(target_idx)
	if _practice_streak_label != null:
		_practice_streak_label.text = "Streak %d | Best %d | Rating: %s" % [
			_drill_manager.streak,
			_drill_manager.best_streak,
			_drill_manager.rating_label(),
		]


func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.84)
	style.border_color = Color(0.24, 0.42, 0.68, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var hud_vbox: VBoxContainer = VBoxContainer.new()
	hud_vbox.add_theme_constant_override("separation", 5)
	margin.add_child(hud_vbox)

	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	hud_vbox.add_child(mode_row)

	var mode_specs: Array[Dictionary] = [
		{"mode": CourtMode.SHOWCASE, "label": "Showcase"},
		{"mode": CourtMode.PRACTICE, "label": "Practice"},
		{"mode": CourtMode.HUMAN_VS_AI, "label": "Human vs AI"},
		{"mode": CourtMode.AI_VS_AI, "label": "AI vs AI"},
	]
	_mode_buttons.clear()
	for m_spec: Dictionary in mode_specs:
		var m_val: CourtMode = int(m_spec["mode"]) as CourtMode
		var m_btn: Button = Button.new()
		m_btn.text = String(m_spec["label"])
		m_btn.focus_mode = Control.FOCUS_NONE
		m_btn.add_theme_font_size_override("font_size", 12)
		m_btn.pressed.connect(func() -> void: _set_court_mode(m_val))
		mode_row.add_child(m_btn)
		_mode_buttons[m_val as int] = m_btn
	_sync_mode_buttons_ui()

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 13)
	hud_vbox.add_child(_hud_label)

	var compact_bar: HBoxContainer = HBoxContainer.new()
	compact_bar.add_theme_constant_override("separation", 10)
	hud_vbox.add_child(compact_bar)

	_hud_config_btn = Button.new()
	_hud_config_btn.text = "Settings [Tab]"
	_hud_config_btn.focus_mode = Control.FOCUS_NONE
	_hud_config_btn.add_theme_font_size_override("font_size", 12)
	_hud_config_btn.pressed.connect(_toggle_config_panel)
	compact_bar.add_child(_hud_config_btn)

	var controls := Button.new()
	controls.text = "Controls [F1]"
	controls.focus_mode = Control.FOCUS_NONE
	controls.add_theme_font_size_override("font_size", 12)
	controls.pressed.connect(_toggle_help_panel)
	compact_bar.add_child(controls)

	_hud_config_summary = Label.new()
	_hud_config_summary.add_theme_font_size_override("font_size", 12)
	compact_bar.add_child(_hud_config_summary)

	_practice_panel = PanelContainer.new()
	_practice_panel.anchor_left = 1.0
	_practice_panel.anchor_right = 1.0
	_practice_panel.offset_left = -364.0
	_practice_panel.offset_right = -12.0
	_practice_panel.offset_top = 12.0
	_practice_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_practice_panel.add_theme_stylebox_override("panel", style)
	_practice_panel.visible = false
	layer.add_child(_practice_panel)

	var prac_margin: MarginContainer = MarginContainer.new()
	prac_margin.add_theme_constant_override("margin_left", 12)
	prac_margin.add_theme_constant_override("margin_right", 12)
	prac_margin.add_theme_constant_override("margin_top", 8)
	prac_margin.add_theme_constant_override("margin_bottom", 8)
	_practice_panel.add_child(prac_margin)

	var prac_vbox: VBoxContainer = VBoxContainer.new()
	prac_vbox.add_theme_constant_override("separation", 6)
	prac_margin.add_child(prac_vbox)

	var prac_title: Label = Label.new()
	prac_title.text = "PRACTICE SHOT SELECTOR [X / 1-9]"
	prac_title.add_theme_font_size_override("font_size", 12)
	prac_vbox.add_child(prac_title)

	var prac_cat_row: HBoxContainer = HBoxContainer.new()
	prac_cat_row.add_theme_constant_override("separation", 6)
	prac_vbox.add_child(prac_cat_row)

	_practice_single_btn = Button.new()
	_practice_single_btn.text = "1-Shot (11)"
	_practice_single_btn.focus_mode = Control.FOCUS_NONE
	_practice_single_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_single_btn.add_theme_font_size_override("font_size", 12)
	_practice_single_btn.pressed.connect(func() -> void: _on_practice_category_selected(false))
	prac_cat_row.add_child(_practice_single_btn)

	_practice_combo_btn = Button.new()
	_practice_combo_btn.text = "Combinations (5)"
	_practice_combo_btn.focus_mode = Control.FOCUS_NONE
	_practice_combo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_combo_btn.add_theme_font_size_override("font_size", 12)
	_practice_combo_btn.pressed.connect(func() -> void: _on_practice_category_selected(true))
	prac_cat_row.add_child(_practice_combo_btn)

	var prac_nav_row: HBoxContainer = HBoxContainer.new()
	prac_nav_row.add_theme_constant_override("separation", 5)
	prac_vbox.add_child(prac_nav_row)

	var prev_btn: Button = Button.new()
	prev_btn.text = " < "
	prev_btn.focus_mode = Control.FOCUS_NONE
	prev_btn.add_theme_font_size_override("font_size", 12)
	prev_btn.pressed.connect(func() -> void: _step_practice_drill_in_category(-1))
	prac_nav_row.add_child(prev_btn)

	_practice_dropdown = OptionButton.new()
	_practice_dropdown.focus_mode = Control.FOCUS_NONE
	_practice_dropdown.clip_text = true
	_practice_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_dropdown.add_theme_font_size_override("font_size", 12)
	_practice_dropdown.item_selected.connect(_on_practice_dropdown_selected)
	prac_nav_row.add_child(_practice_dropdown)

	var next_btn: Button = Button.new()
	next_btn.text = " > "
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.add_theme_font_size_override("font_size", 12)
	next_btn.pressed.connect(func() -> void: _step_practice_drill_in_category(1))
	prac_nav_row.add_child(next_btn)

	_practice_streak_label = Label.new()
	_practice_streak_label.add_theme_font_size_override("font_size", 12)
	prac_vbox.add_child(_practice_streak_label)
	_sync_practice_panel_ui()

	_build_menus(layer)


func _build_menus(layer: CanvasLayer) -> void:
	_menu_scrim = ColorRect.new()
	_menu_scrim.name = "MenuOverlay"
	_menu_scrim.color = Color(0.02, 0.04, 0.07, 0.72)
	layer.add_child(_menu_scrim)
	_menu_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_config_panel = _create_menu_panel("Settings")
	_help_panel = _create_menu_panel("Controls")
	_layout_menus()
	get_viewport().size_changed.connect(_layout_menus)
	_menu_scrim.hide()
	_config_panel.hide()
	_help_panel.hide()
	_sync_input_assessment_ui()


func _create_menu_panel(menu_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = menu_name
	panel.theme = _make_menu_theme()
	panel.add_theme_stylebox_override("panel", _menu_style(Color("#111a29"), Color("#3a576c"), 14))
	_menu_scrim.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := _menu_label(header, menu_name, 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.text = "Close  [Esc]"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: _show_menu(null))
	header.add_child(close)
	column.add_child(HSeparator.new())

	if menu_name == "Settings":
		_build_settings_menu(column)
	else:
		_build_controls_menu(_menu_scroll(column))
	return panel


func _layout_menus() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(610.0, viewport_size.x - 24.0)
	var height := minf(620.0, viewport_size.y - 24.0)
	for panel in [_config_panel, _help_panel]:
		panel.offset_left = -width * 0.5
		panel.offset_right = width * 0.5
		panel.offset_top = -height * 0.5
		panel.offset_bottom = height * 0.5


func _make_menu_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", Color("#e4eef4"))
	theme.set_color("font_color", "Button", Color("#e4eef4"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_stylebox("normal", "Button", _menu_style(Color("#233247"), Color("#385069"), 6))
	theme.set_stylebox("hover", "Button", _menu_style(Color("#2c4758"), Color("#6ad2c4"), 6))
	theme.set_stylebox("pressed", "Button", _menu_style(Color("#215c5c"), Color("#73e2d3"), 6))
	theme.set_stylebox("tab_selected", "TabContainer", _menu_style(Color("#234c53"), Color("#5bbab1"), 6))
	theme.set_stylebox("tab_unselected", "TabContainer", _menu_style(Color("#1a2535"), Color("#2b4053"), 6))
	theme.set_stylebox("tab_hovered", "TabContainer", _menu_style(Color("#243b4e"), Color("#5bbab1"), 6))
	theme.set_stylebox("panel", "TabContainer", _menu_style(Color("#161f30"), Color("#2b4053"), 8))
	theme.set_stylebox("slider", "HSlider", _menu_style(Color("#2c4057"), Color("#3a576c"), 4))
	theme.set_stylebox("grabber_area", "HSlider", _menu_style(Color("#38746f"), Color("#5bbab1"), 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _menu_style(Color("#3e9187"), Color("#73e2d3"), 4))
	return theme


func _menu_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _menu_label(parent: Control, caption: String, font_size: int = 14, color: Color = Color("#e4eef4")) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _menu_scroll(parent: Control, page_name: String = "") -> VBoxContainer:
	var scroll := ScrollContainer.new()
	if not page_name.is_empty():
		scroll.name = page_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	return content


func _menu_description(parent: Control, caption: String) -> void:
	var description := _menu_label(parent, caption, 14, Color("#a9bfd0"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_settings_menu(column: VBoxContainer) -> void:
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)

	var left_col := _menu_scroll(tabs, "Gameplay")
	var right_col := _menu_scroll(tabs, "Shot speeds")
	var impact_page := _menu_scroll(tabs, "Spin impact")
	_menu_description(left_col, "Set the rally pace, movement and timing assistance.")
	var speed_widgets: Dictionary = _build_config_slider_row(
		left_col,
		"Game speed",
		GameConfig.MIN_SPEED_LEVEL,
		GameConfig.MAX_SPEED_LEVEL,
		_game_config.speed_level,
		func() -> void: _change_game_speed(-1),
		func() -> void: _change_game_speed(1),
		_on_speed_slider_changed
	)
	_speed_slider = speed_widgets["slider"] as HSlider
	_speed_value_label = speed_widgets["value_label"] as Label

	var pace_widgets: Dictionary = _build_config_slider_row(
		left_col,
		"Ball pace",
		GameConfig.MIN_BALL_PACE_LEVEL,
		GameConfig.MAX_BALL_PACE_LEVEL,
		_game_config.ball_pace_level,
		func() -> void: _change_ball_pace(-1),
		func() -> void: _change_ball_pace(1),
		_on_ball_pace_slider_changed
	)
	_ball_pace_slider = pace_widgets["slider"] as HSlider
	_ball_pace_value_label = pace_widgets["value_label"] as Label

	var auto_angle_row: HBoxContainer = HBoxContainer.new()
	auto_angle_row.add_theme_constant_override("separation", 6)
	left_col.add_child(auto_angle_row)

	var auto_angle_lbl: Label = Label.new()
	auto_angle_lbl.text = "Auto racket angle"
	auto_angle_lbl.custom_minimum_size = Vector2(126.0, 0.0)
	auto_angle_lbl.add_theme_font_size_override("font_size", 12)
	auto_angle_row.add_child(auto_angle_lbl)

	_auto_angle_btn = Button.new()
	_auto_angle_btn.focus_mode = Control.FOCUS_NONE
	_auto_angle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_angle_btn.pressed.connect(_toggle_auto_racket_angle)
	auto_angle_row.add_child(_auto_angle_btn)

	var move_widgets: Dictionary = _build_config_slider_row(
		left_col,
		"Move speed",
		GameConfig.MIN_MOVE_SPEED_LEVEL,
		GameConfig.MAX_MOVE_SPEED_LEVEL,
		_game_config.move_speed_level,
		func() -> void: _change_move_speed(-1),
		func() -> void: _change_move_speed(1),
		_on_move_speed_slider_changed
	)
	_move_speed_slider = move_widgets["slider"] as HSlider
	_move_speed_value_label = move_widgets["value_label"] as Label


	var strict_widgets: Dictionary = _build_config_slider_row(
		left_col,
		"Timing strictness",
		GameConfig.MIN_TIMING_STRICTNESS_LEVEL,
		GameConfig.MAX_TIMING_STRICTNESS_LEVEL,
		_game_config.timing_strictness_level,
		func() -> void: _change_timing_strictness(-1),
		func() -> void: _change_timing_strictness(1),
		_on_strict_slider_changed
	)
	_strict_slider = strict_widgets["slider"] as HSlider
	_strict_value_label = strict_widgets["value_label"] as Label

	var sep: HSeparator = HSeparator.new()
	left_col.add_child(sep)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	left_col.add_child(btn_row)

	var btn_row_lbl: Label = Label.new()
	btn_row_lbl.text = "Mouse input"
	btn_row_lbl.add_theme_font_size_override("font_size", 12)
	btn_row.add_child(btn_row_lbl)

	_mouse_btn_pills.clear()
	var pill_specs: Array[Dictionary] = [
		{"key": &"left", "label": "LMB"},
		{"key": &"right", "label": "RMB"},
		{"key": &"flat", "label": "MMB"},
		{"key": &"back", "label": "MB4"},
		{"key": &"top", "label": "MB5"},
	]
	for spec: Dictionary in pill_specs:
		var pill: PanelContainer = PanelContainer.new()
		var pill_style: StyleBoxFlat = StyleBoxFlat.new()
		pill_style.bg_color = Color(0.14, 0.18, 0.26, 0.85)
		pill_style.border_color = Color(0.30, 0.40, 0.56, 0.65)
		pill_style.set_border_width_all(1)
		pill_style.set_corner_radius_all(4)
		pill_style.content_margin_left = 6.0
		pill_style.content_margin_right = 6.0
		pill_style.content_margin_top = 2.0
		pill_style.content_margin_bottom = 2.0
		pill.add_theme_stylebox_override("panel", pill_style)
		var pill_lbl: Label = Label.new()
		pill_lbl.text = String(spec["label"])
		pill_lbl.add_theme_font_size_override("font_size", 11)
		pill.add_child(pill_lbl)
		btn_row.add_child(pill)
		_mouse_btn_pills[spec["key"] as StringName] = pill


	_menu_description(right_col, "Set the speed of each shot type independently.")
	_shot_speed_sliders.clear()
	_shot_speed_value_labels.clear()
	var shot_specs: Array[Dictionary] = [
		{"cat": GameConfig.ShotSpeedCategory.TOPSPIN, "label": "Topspin drive"},
		{"cat": GameConfig.ShotSpeedCategory.SIDESPIN, "label": "Sidespin drive"},
		{"cat": GameConfig.ShotSpeedCategory.CHOP, "label": "Chop"},
		{"cat": GameConfig.ShotSpeedCategory.PUSH, "label": "Push"},
		{"cat": GameConfig.ShotSpeedCategory.FLAT_SMASH, "label": "Flat / smash"},
		{"cat": GameConfig.ShotSpeedCategory.SERVE, "label": "Serve"},
	]
	for s_spec: Dictionary in shot_specs:
		var cat: GameConfig.ShotSpeedCategory = int(s_spec["cat"]) as GameConfig.ShotSpeedCategory
		var widgets: Dictionary = _build_config_slider_row(
			right_col,
			String(s_spec["label"]),
			GameConfig.MIN_SHOT_BALL_SPEED_LEVEL,
			GameConfig.MAX_SHOT_BALL_SPEED_LEVEL,
			_game_config.get_shot_speed_level(cat),
			func() -> void: _change_shot_speed(cat, -1),
			func() -> void: _change_shot_speed(cat, 1),
			func(val: float) -> void: _on_shot_speed_slider_changed(val, cat)
		)
		_shot_speed_sliders[cat as int] = widgets["slider"] as HSlider
		_shot_speed_value_labels[cat as int] = widgets["value_label"] as Label

	_menu_description(impact_page, "Set how strongly incoming spin changes each contact. 1.00x is standard. At 0.00x the contact response ignores incoming spin.")
	var table_widgets := _build_config_slider_row(
		impact_page, "Table spin impact", 0.0, GameConfig.MAX_SPIN_IMPACT, _game_config.table_spin_impact,
		func() -> void: _set_table_spin_impact(_game_config.table_spin_impact - 0.05),
		func() -> void: _set_table_spin_impact(_game_config.table_spin_impact + 0.05),
		_set_table_spin_impact, 0.05
	)
	_table_spin_slider = table_widgets["slider"] as HSlider
	_table_spin_value = table_widgets["value_label"] as Label
	_menu_description(impact_page, "Changes the kick or check when the ball bounces.")

	var racket_widgets := _build_config_slider_row(
		impact_page, "Racket spin impact", 0.0, GameConfig.MAX_SPIN_IMPACT, _game_config.racket_spin_impact,
		func() -> void: _set_racket_spin_impact(_game_config.racket_spin_impact - 0.05),
		func() -> void: _set_racket_spin_impact(_game_config.racket_spin_impact + 0.05),
		_set_racket_spin_impact, 0.05
	)
	_racket_spin_slider = racket_widgets["slider"] as HSlider
	_racket_spin_value = racket_widgets["value_label"] as Label
	_menu_description(impact_page, "Changes how much incoming spin affects the return off the racket.")

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)
	var reset := Button.new()
	reset.text = "Reset defaults"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(_reset_config_defaults)
	footer.add_child(reset)


func _build_controls_menu(column: VBoxContainer) -> void:
	_menu_description(column, "Hold to build spin. Release any held spin button to swing once when the ball is in reach after the bounce. Let go of the rest before preparing another shot.")
	_control_section(column, "Strokes", [
		["MB5", "Topspin drive"],
		["MB4", "Chop, or backspin push in R stance"],
		["LMB / RMB", "Left / right sidespin. Combine with MB4 or MB5."],
		["MMB", "Flat shot or smash on a high ball"],
		["Q / E / R", "Backhand / forehand / push stance"],
		["Mouse", "Point at the far half of the table. Aim near the net for a short push."],
	])
	_control_section(column, "Movement and match", [
		["WASD", "Move"],
		["Shift / Alt", "Dive while moving / split-step"],
		["Enter / Mouse release", "Toss to serve when it is your turn"],
		["V / O", "Cycle serve style / toggle match length"],
		["Space", "Focus slow motion"],
		["P / Y / T", "Cycle rubber / AI style / AI difficulty"],
	])
	_control_section(column, "Practice and display", [
		["M / N", "Cycle mode / switch human and AI exhibition play"],
		["X / 1-9", "Choose practice feed or showcase preset"],
		["Backspace", "Reset or feed the next ball"],
		["C / U / K", "Camera / mute / replay"],
		["H / L / G", "Hardcore / zero-spin reference / ghost trail"],
		["- / =", "Change game speed"],
		["Tab / F1", "Settings / Controls"],
	])


func _control_section(column: VBoxContainer, title: String, bindings: Array) -> void:
	_menu_label(column, title, 16, Color("#73e2d3"))
	for binding: Array in bindings:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var key := PanelContainer.new()
		key.custom_minimum_size.x = 105.0
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_theme_stylebox_override("panel", _menu_style(Color("#213245"), Color("#38546b"), 5))
		row.add_child(key)
		var key_label := _menu_label(key, binding[0], 13)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var action := _menu_label(row, binding[1])
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_config_slider_row(
	parent: VBoxContainer,
	title_text: String,
	min_level: float,
	max_level: float,
	initial_level: float,
	on_minus: Callable,
	on_plus: Callable,
	on_changed: Callable,
	step: float = 1.0
) -> Dictionary:
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 4)
	parent.add_child(field)
	var heading := HBoxContainer.new()
	field.add_child(heading)
	var title := _menu_label(heading, title_text)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := _menu_label(heading, "", 13, Color("#73e2d3"))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	field.add_child(row)

	var minus := Button.new()
	minus.text = "-"
	minus.focus_mode = Control.FOCUS_NONE
	minus.pressed.connect(on_minus)
	row.add_child(minus)

	var slider := HSlider.new()
	slider.min_value = min_level
	slider.max_value = max_level
	slider.step = step
	slider.value = initial_level
	slider.custom_minimum_size.y = 24.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(on_changed)
	row.add_child(slider)

	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.pressed.connect(on_plus)
	row.add_child(plus)
	return {"slider": slider, "value_label": value_label}


func _update_hud() -> void:
	if _hud_label == null:
		return
	_sync_config_controls_ui()
	var cam_names: Array[String] = [
		"Behind Player",
		"Side Broadcast",
		"Top-Down Curve",
		"Player & Racket Close-Up",
	]
	var mode_names: Array[String] = [
		"Spin & Rig Showcase",
		"Practice Mode",
		"Human vs AI Match",
		"AI vs AI Match",
	]
	if _scoreboard != null:
		_scoreboard.sync_match(_rally_state, _active_ai_rubber().display_name, mode_names[_court_mode], _is_match_mode())
	if _zero_spin_node != null:
		_zero_spin_node.visible = _show_zero_spin_ref and _court_mode == CourtMode.SHOWCASE

	var charge := ""
	if not _hardcore_enabled and not _replay_active and _preparation > 0.0:
		charge = "Charge %.0f%% | " % (_preparation * 100.0)
	if _court_mode == CourtMode.PRACTICE:
		var p_tier: String = PlayerFootworkState.Tier.keys()[_player_fw.tier]
		var audio_p: String = "MUTE" if (_sfx != null and _sfx.is_muted()) else "ON"
		var spin_p: String = ""
		if not _hardcore_enabled and _ball_state.is_live:
			var tp: float = TableSpec.topspin_along_travel(_ball_state.spin, _active_shot_dir_z)
			var sp: float = TableSpec.sidespin_right_rate(_ball_state.spin)
			spin_p = " | Spin %s %+.0f / Side %+.0f" % ["TOP" if tp >= 0.0 else "BACK", tp, sp]
		_hud_label.text = "\n".join([
			"Cam [C]: %s | Sfx [U]: %s | Help [F1]%s" % [cam_names[_camera_index], audio_p, spin_p],
			"Peak %.0f km/h / %.0f rps | Sweet %.0f%% | %s" % [
				_rally_stats.max_speed_kmh(),
				_rally_stats.max_spin_rps(),
				_rally_stats.sweet_spot_percent(),
				_drill_manager.last_cue,
			],
			"Player: %s | Bal %.0f%% | Stam %.0f%% | Rubber [P]: %s | Focus [Space]: %.0f%%" % [
				p_tier,
				_player_fw.balance * 100.0,
				_player_fw.stamina * 100.0,
				_active_rubber().display_name,
				_rally_state.focus_meter * 100.0,
			],
			"Replay [K] | Backspace: Next Feed | %s%s" % [charge, _last_player_shot_label],
		])
		_sync_practice_panel_ui()
		return

	if _court_mode != CourtMode.SHOWCASE:
		var tier_name: String = PlayerFootworkState.Tier.keys()[_player_fw.tier]
		var ai_tier: String = PlayerFootworkState.Tier.keys()[_opp_fw.tier]
		var set_tag: String = "Sets %d-%d [Bo5-O] | " % [_rally_state.player_games, _rally_state.opponent_games] if _rally_state.games_to_win > 1 else "[1G-O] | "
		var next_pt_tag: String = (
			" | Next point in %.1fs" % maxf(0.0, _POINT_RESET_DELAY - _point_reset_timer)
			if _is_match_mode() and _point_reset_timer >= 0.0
			else ""
		)
		var phase_text: String = _rally_state.last_point_reason
		if phase_text.is_empty():
			if _rally_state.phase == RallyState.Phase.WAITING_SERVE:
				phase_text = "YOUR SERVE (Click / Enter)" if _rally_state.server == TableSpec.CourtSide.PLAYER else "AI SERVING"
			else:
				phase_text = RallyState.Phase.keys()[_rally_state.phase]
		var score_line: String = (
			"%sScore %d-%d | Rally %d (Max %d) | Peak %.0f km/h / %.0f rps | Sweet %.0f%% | %s%s" % [
				set_tag,
				_rally_state.player_score,
				_rally_state.opponent_score,
				_rally_state.rally_hits,
				_rally_stats.longest_rally_hits,
				_rally_stats.max_speed_kmh(),
				_rally_stats.max_spin_rps(),
				_rally_stats.sweet_spot_percent(),
				phase_text,
				next_pt_tag,
			]
		)
		var serve_names: Array[String] = ["Pendulum", "Short Backspin", "Fast Long"]
		var diff_names: Array[String] = ["Rookie", "Club", "Pro"]
		var audio_label: String = "MUTE" if (_sfx != null and _sfx.is_muted()) else "ON"
		var replay_tag: String = " | REPLAY 0.35x (%.1f/%.1fs) [K]" % [_replay_time, _replay_buffer.duration_sec()] if _replay_active else ""
		var spin_read: String = ""
		if not _hardcore_enabled and _ball_state.is_live:
			var t_spin: float = TableSpec.topspin_along_travel(_ball_state.spin, _active_shot_dir_z)
			var s_spin: float = TableSpec.sidespin_right_rate(_ball_state.spin)
			spin_read = " | Spin %s %+.0f / Side %+.0f" % ["TOP" if t_spin >= 0.0 else "BACK", t_spin, s_spin]
		_hud_label.text = "\n".join([
			"Mode [M]: %s | Cam [C]: %s | Sfx [U]: %s | Controls [F1]%s%s" % [mode_names[_court_mode], cam_names[_camera_index], audio_label, spin_read, replay_tag],
			score_line,
			"Player: %s | Bal %.0f%% | Stam %.0f%% | Rubber [P]: %s | Focus [Space]: %.0f%%" % [
				tier_name,
				_player_fw.balance * 100.0,
				_player_fw.stamina * 100.0,
				_active_rubber().display_name,
				_rally_state.focus_meter * 100.0,
			],
			"AI [%s-T | %s-Y]: %s | Serve [V]: %s | [N] %s | Replay [K] | %s" % [
				diff_names[_ai_difficulty_index],
				_active_ai_rubber().display_name.split(" ")[0],
				ai_tier,
				serve_names[_serve_style_index],
				"AI vs AI" if _court_mode == CourtMode.AI_VS_AI else "Human vs AI",
				charge + _last_player_shot_label,
			],
		])
		if _court_mode == CourtMode.PRACTICE:
			_sync_practice_panel_ui()
		return

	if _last_result == null:
		return
	var speed_ms: float = _last_result.launch_velocity.length()
	var spin_rads: float = _last_result.launch_spin.length()
	var bounce_text: String = "in flight"
	if _recorded_first_bounce:
		bounce_text = "(%.2f, %.2f) m" % [_first_bounce_pos.x, _first_bounce_pos.z]

	var current_action: StringName = _player_rig.get_current_action() if _player_rig != null else &"idle_ready"
	var tilt_deg: Vector3 = _player_rig.get_current_tilt_degrees() if _player_rig != null else Vector3.ZERO
	_last_hud_action = current_action
	_last_hud_tilt = tilt_deg
	var display_action_idx: int = RacketTiltSolver.EXPECTED_ACTIONS.find(current_action)
	if display_action_idx < 0:
		display_action_idx = _action_index

	var tilt_mode_label: String = (
		"ADD"
		if _player_rig == null or _player_rig.get_tilt_blend_mode() == RacketTiltModifier.BlendMode.ADDITIVE
		else "OVR"
	)

	var replay_banner: String = " | REPLAY 0.35x [K]" if _replay_active else ""
	_hud_label.text = "\n".join([
		"Mode [M]: %s | Rubber [P]: %s | Zero-Spin [L]: %s | Controls [F1]%s" % [mode_names[_court_mode], _active_rubber().display_name, "ON" if _show_zero_spin_ref else "off", replay_banner],
		"Shot [1-9]: %s | Quality: %s | Launch: %.1f m/s (%.0f km/h) | Spin: %.0f rad/s (%.0f rps) | Pitch %+.0fd %s" % [
			_last_preset_name,
			TableSpec.ShotQuality.keys()[_last_result.quality],
			speed_ms,
			speed_ms * 3.6,
			spin_rads,
			spin_rads / TAU,
			_last_result.applied_face_pitch_deg,
			"Auto" if _last_result.assist_used else "Man",
		],
		"Bounce Kick (fwd=%+.2f, side=%+.2f m/s) | Bounce: %s | Focus [Space]: %s | Cam [C]: %s" % [
			_last_result.post_bounce_forward_kick,
			_last_result.post_bounce_lateral_kick,
			bounce_text,
			"0.45x" if _focus_enabled else "off",
			cam_names[_camera_index],
		],
		"Rig [ [ / ] ]: %s (%d/%d) | %s [B] | Tilt [%s]: (%+.0f,%+.0f,%+.0f) deg | Hardcore [H]: %s" % [
			String(current_action),
			display_action_idx + 1,
			RacketTiltSolver.EXPECTED_ACTIONS.size(),
			"BH" if _is_backhand_preview else "FH",
			tilt_mode_label,
			tilt_deg.x,
			tilt_deg.y,
			tilt_deg.z,
			"ON" if _hardcore_enabled else "off",
		],
	])


func _make_ring(inner_r: float, outer_r: float, color: Color) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	node.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = mat
	return node
