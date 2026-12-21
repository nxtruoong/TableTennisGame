class_name SpinVisualizer
extends Node3D

const _FOCUS_TIME_SCALE: float = 0.45
const _MAX_TRAIL_POINTS: int = 320
const _AUTO_RESET_DELAY: float = 1.6
const _BEHIND_CAMERA_BODY_ALPHA: float = 0.42
const _SPIN_INPUT_STEP: float = 0.25

var _ball_state: BallState = BallState.new()
var _sim_accumulator: float = 0.0
var _focus_enabled: bool = false
var _hardcore_enabled: bool = false
var _keep_ghost_trail: bool = true
var _camera_index: int = 0
var _current_preset: int = 1
var _post_bounce_timer: float = -1.0
var _active_shot_dir_z: float = -1.0
var _last_request: ShotRequest = null
var _last_result: ShotResult = null
var _last_preset_name: String = ""
var _first_bounce_pos: Vector3 = Vector3.ZERO
var _recorded_first_bounce: bool = false

var _action_index: int = 0
var _manual_topspin: float = 0.0
var _manual_sidespin: float = 0.0
var _is_backhand_preview: bool = false
var _inspect_action_locked: bool = false
var _manual_spin_locked: bool = false
var _last_hud_action: StringName = &""
var _last_hud_tilt: Vector3 = Vector3.ZERO

var _camera: Camera3D = null
var _player_rig: PlayerRigController = null
var _opp_rig: PlayerRigController = null
var _ball_root: Node3D = null
var _ball_mesh: MeshInstance3D = null
var _aura_ring: MeshInstance3D = null
var _aura_material: StandardMaterial3D = null
var _target_marker: MeshInstance3D = null
var _bounce_marker: MeshInstance3D = null
var _trail_mesh: ImmediateMesh = null
var _trail_material: StandardMaterial3D = null
var _ghost_mesh: ImmediateMesh = null
var _ghost_material: StandardMaterial3D = null
var _trail_points: Array[Vector3] = []
var _ghost_points: Array[Vector3] = []
var _ghost_color: Color = Color(0.75, 0.80, 0.90, 0.45)
var _hud_label: Label = null


func _ready() -> void:
	_build_environment()
	_build_court()
	_build_players()
	_build_ball_and_trails()
	_build_camera()
	_build_hud()
	_fire_preset(1)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	match key_event.keycode:
		KEY_1:
			_fire_preset(1, true, true)
		KEY_2:
			_fire_preset(2, true, true)
		KEY_3:
			_fire_preset(3, true, true)
		KEY_4:
			_fire_preset(4, true, true)
		KEY_5:
			_fire_preset(5, true, true)
		KEY_6:
			_fire_preset(6, true, true)
		KEY_7:
			_fire_preset(7, true, true)
		KEY_8:
			_fire_preset(8, true, true)
		KEY_9:
			_fire_preset(9, true, true)
		KEY_R:
			_fire_preset(_current_preset, true, true)
		KEY_SPACE:
			_focus_enabled = not _focus_enabled
			_sync_rig_speed_scale()
			_update_hud()
		KEY_C:
			_camera_index = (_camera_index + 1) % 4
			_apply_camera_preset()
			_update_hud()
		KEY_H:
			_hardcore_enabled = not _hardcore_enabled
			_apply_aura_style()
			_update_hud()
		KEY_G:
			_keep_ghost_trail = not _keep_ghost_trail
			if not _keep_ghost_trail:
				_ghost_points.clear()
				_rebuild_trail(_ghost_mesh, _ghost_points)
			_update_hud()
		KEY_BRACKETLEFT:
			_cycle_rig_action(-1)
		KEY_BRACKETRIGHT:
			_cycle_rig_action(1)
		KEY_UP:
			_adjust_manual_spin(_SPIN_INPUT_STEP, 0.0)
		KEY_DOWN:
			_adjust_manual_spin(-_SPIN_INPUT_STEP, 0.0)
		KEY_RIGHT:
			_adjust_manual_spin(0.0, _SPIN_INPUT_STEP)
		KEY_LEFT:
			_adjust_manual_spin(0.0, -_SPIN_INPUT_STEP)
		KEY_0, KEY_KP_0:
			_reset_manual_spin()
		KEY_B:
			_toggle_backhand_preview()


func _process(delta: float) -> void:
	var sim_scale: float = _FOCUS_TIME_SCALE if _focus_enabled else 1.0
	_sim_accumulator += minf(delta, 0.05) * sim_scale

	var steps_this_frame: int = 0
	while _sim_accumulator >= TableSpec.FIXED_DT and steps_this_frame < 16:
		_step_ball_once()
		_sim_accumulator -= TableSpec.FIXED_DT
		steps_this_frame += 1

	_sync_ball_visuals(delta * sim_scale)

	if _player_rig != null:
		var current_action: StringName = _player_rig.get_current_action()
		var current_tilt: Vector3 = _player_rig.get_current_tilt_degrees()
		if current_action != _last_hud_action or current_tilt.distance_squared_to(_last_hud_tilt) > 0.0025:
			_update_hud()

	if _post_bounce_timer >= 0.0:
		_post_bounce_timer += delta
		if _post_bounce_timer >= _AUTO_RESET_DELAY:
			_fire_preset(_current_preset, false, false)


func _step_ball_once() -> void:
	var result: StepResult = BallPhysics.step(_ball_state, TableSpec.FIXED_DT)
	_ball_state = result.state
	_append_trail_point(_ball_state.position)

	for ev: CollisionEvent in result.events:
		if not _recorded_first_bounce and (
			ev.contact_type == TableSpec.ContactType.TABLE_SURFACE
			or ev.contact_type == TableSpec.ContactType.TABLE_EDGE
		):
			_recorded_first_bounce = true
			_first_bounce_pos = ev.position
			_bounce_marker.position = Vector3(ev.position.x, TableSpec.TABLE_HEIGHT + 0.004, ev.position.z)
			_bounce_marker.visible = true
			_update_hud()
		if ev.contact_type == TableSpec.ContactType.FLOOR and _post_bounce_timer < 0.0:
			_post_bounce_timer = 0.0

	if _post_bounce_timer < 0.0 and (_ball_state.position.length() > 5.0 or not _ball_state.is_live):
		_post_bounce_timer = 0.0


func _sync_ball_visuals(visual_dt: float) -> void:
	_ball_root.position = _ball_state.position
	var spin_rate: float = _ball_state.spin.length()
	if spin_rate > 0.01:
		var axis: Vector3 = _ball_state.spin / spin_rate
		var angle: float = minf(spin_rate * visual_dt * 0.25, 0.8)
		_ball_mesh.rotate(axis, angle)

	var aura_scale: float = 1.0 + 0.45 * SpinAura.spin_intensity(_ball_state.spin)
	_aura_ring.scale = Vector3.ONE * aura_scale
	if _camera != null:
		var to_cam: Vector3 = _camera.global_position - _aura_ring.global_position
		if to_cam.length_squared() > 0.0001:
			var up_vec: Vector3 = Vector3.FORWARD if absf(to_cam.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
			_aura_ring.look_at(_camera.global_position, up_vec)
			_aura_ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)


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
	_sim_accumulator = 0.0
	_post_bounce_timer = -1.0
	_recorded_first_bounce = false
	_bounce_marker.visible = false
	_trail_points.clear()

	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.0, 0.98, 1.15)
	req.target_xz = Vector2(0.0, -0.95)
	req.balance = 1.0
	req.timing_error = 0.0

	match preset_id:
		1:
			_last_preset_name = "1: Topspin Drive (Orange)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.95
			req.sidespin_input = 0.0
			req.stroke_speed = 0.80
			req.stroke_distance = 0.75
			req.in_sweet_spot = true
		2:
			_last_preset_name = "2: Heavy Backspin Chop (Cyan)"
			req.mode = TableSpec.ShotMode.CHOP
			req.contact_position = Vector3(0.0, 0.92, 1.22)
			req.topspin_input = -1.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.85
			req.stroke_distance = 0.80
			req.in_sweet_spot = true
		3:
			_last_preset_name = "3: Right Sidespin Curve (Lime)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.10
			req.sidespin_input = 1.0
			req.stroke_speed = 0.78
			req.target_xz = Vector2(0.25, -0.95)
		4:
			_last_preset_name = "4: Left Sidespin Curve (Magenta)"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.10
			req.sidespin_input = -1.0
			req.stroke_speed = 0.78
			req.target_xz = Vector2(-0.25, -0.95)
		5:
			_last_preset_name = "5: Compound Topspin + Right Sidespin"
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = 0.90
			req.stroke_speed = 0.88
			req.in_sweet_spot = true
			req.sidestep_tilted = true
			req.target_xz = Vector2(0.32, -1.02)
		6:
			_last_preset_name = "6: Short Push (Near Net)"
			req.mode = TableSpec.ShotMode.PUSH
			req.contact_position = Vector3(0.0, 0.92, 0.95)
			req.topspin_input = -0.85
			req.stroke_distance = 0.15
			req.stroke_speed = 0.75
		7:
			_last_preset_name = "7: Long Push (Deep Baseline)"
			req.mode = TableSpec.ShotMode.PUSH
			req.contact_position = Vector3(0.0, 0.92, 0.95)
			req.topspin_input = -0.85
			req.stroke_distance = 0.90
			req.stroke_speed = 0.75
		8:
			_last_preset_name = "8: High-Ball Flat Smash"
			req.mode = TableSpec.ShotMode.FLAT_HIT
			req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, 0.95)
			req.topspin_input = 0.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.95
			req.in_sweet_spot = true
			req.target_xz = Vector2(0.20, -1.05)
		9:
			_last_preset_name = "9: Zero-Spin Reference Drive"
			req.mode = TableSpec.ShotMode.FLAT_HIT
			req.contact_position = Vector3(0.0, 0.98, 1.15)
			req.topspin_input = 0.0
			req.sidespin_input = 0.0
			req.stroke_speed = 0.55
			req.target_xz = Vector2(0.0, -0.95)

	_last_request = req
	_last_result = ShotSolver.solve(req)
	_active_shot_dir_z = -1.0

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
	_apply_aura_style()
	_sync_ball_visuals(0.0)
	_update_hud()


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
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#121722")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8FA4C2")
	env.ambient_light_energy = 0.55

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58.0, 28.0, 0.0)
	key_light.light_energy = 1.45
	key_light.shadow_enabled = true
	add_child(key_light)

	var rim_light: OmniLight3D = OmniLight3D.new()
	rim_light.position = Vector3(0.0, 2.8, 0.0)
	rim_light.omni_range = 8.0
	rim_light.light_energy = 0.9
	add_child(rim_light)


func _build_court() -> void:
	var floor_mesh: MeshInstance3D = _make_box(
		Vector3(10.0, 0.05, 12.0),
		Vector3(0.0, -0.025, 0.0),
		Color("#252B36")
	)
	add_child(floor_mesh)

	var top_thickness: float = 0.04
	var table_top: MeshInstance3D = _make_box(
		Vector3(TableSpec.TABLE_WIDTH, top_thickness, TableSpec.TABLE_LENGTH),
		Vector3(0.0, TableSpec.TABLE_HEIGHT - top_thickness * 0.5, 0.0),
		Color("#133C7A")
	)
	add_child(table_top)

	var line_y: float = TableSpec.TABLE_HEIGHT + 0.0015
	var line_w: float = 0.02
	add_child(_make_box(Vector3(TableSpec.TABLE_WIDTH, 0.002, line_w), Vector3(0.0, line_y, TableSpec.HALF_LENGTH - line_w * 0.5), Color.WHITE))
	add_child(_make_box(Vector3(TableSpec.TABLE_WIDTH, 0.002, line_w), Vector3(0.0, line_y, -TableSpec.HALF_LENGTH + line_w * 0.5), Color.WHITE))
	add_child(_make_box(Vector3(line_w, 0.002, TableSpec.TABLE_LENGTH), Vector3(TableSpec.HALF_WIDTH - line_w * 0.5, line_y, 0.0), Color.WHITE))
	add_child(_make_box(Vector3(line_w, 0.002, TableSpec.TABLE_LENGTH), Vector3(-TableSpec.HALF_WIDTH + line_w * 0.5, line_y, 0.0), Color.WHITE))
	add_child(_make_box(Vector3(0.006, 0.002, TableSpec.TABLE_LENGTH), Vector3(0.0, line_y, 0.0), Color(0.95, 0.95, 0.95)))

	var leg_h: float = TableSpec.TABLE_HEIGHT - top_thickness
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			add_child(_make_box(
				Vector3(0.06, leg_h, 0.06),
				Vector3(sx * (TableSpec.HALF_WIDTH - 0.14), leg_h * 0.5, sz * (TableSpec.HALF_LENGTH - 0.22)),
				Color("#1B1F27")
			))

	var net_mat: StandardMaterial3D = StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.08, 0.10, 0.14, 0.65)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var net_mesh: MeshInstance3D = MeshInstance3D.new()
	var net_box: BoxMesh = BoxMesh.new()
	net_box.size = Vector3(TableSpec.NET_HALF_WIDTH * 2.0, TableSpec.NET_HEIGHT - 0.015, 0.006)
	net_mesh.mesh = net_box
	net_mesh.material_override = net_mat
	net_mesh.position = Vector3(0.0, TableSpec.TABLE_HEIGHT + (TableSpec.NET_HEIGHT - 0.015) * 0.5, 0.0)
	add_child(net_mesh)

	add_child(_make_box(
		Vector3(TableSpec.NET_HALF_WIDTH * 2.0, 0.015, 0.010),
		Vector3(0.0, TableSpec.NET_TOP_Y - 0.0075, 0.0),
		Color("#F5F7FA")
	))

	for sx: float in [-1.0, 1.0]:
		add_child(_make_box(
			Vector3(0.025, TableSpec.NET_HEIGHT + 0.02, 0.025),
			Vector3(sx * TableSpec.NET_HALF_WIDTH, TableSpec.TABLE_HEIGHT + TableSpec.NET_HEIGHT * 0.5, 0.0),
			Color("#3A4252")
		))


func _build_players() -> void:
	_player_rig = PlayerRigController.new()
	_player_rig.name = "PlayerRigController"
	_player_rig.position = Vector3(0.18, 0.0, 1.72)
	_player_rig.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(_player_rig)

	_opp_rig = PlayerRigController.new()
	_opp_rig.name = "OpponentRigController"
	_opp_rig.position = Vector3(-0.18, 0.0, -1.72)
	_opp_rig.rotation_degrees = Vector3.ZERO
	add_child(_opp_rig)
	_opp_rig.set_body_silhouette_alpha(1.0)
	_sync_rig_speed_scale()


func _sync_rig_speed_scale() -> void:
	var sim_scale: float = _FOCUS_TIME_SCALE if _focus_enabled else 1.0
	if _player_rig != null:
		_player_rig.set_speed_scale(sim_scale)
	if _opp_rig != null:
		_opp_rig.set_speed_scale(sim_scale)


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

	_target_marker = _make_ring(0.06, 0.085, Color("#FFD54F"))
	add_child(_target_marker)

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
			_camera.position = Vector3(0.0, 1.95, 2.75)
			_camera.look_at(Vector3(0.0, 0.86, -0.35), Vector3.UP)
		1:
			_camera.position = Vector3(2.85, 1.48, 0.0)
			_camera.look_at(Vector3(0.0, 0.90, 0.0), Vector3.UP)
		2:
			_camera.position = Vector3(0.0, 3.65, 0.01)
			_camera.look_at(Vector3(0.0, TableSpec.TABLE_HEIGHT, 0.0), Vector3.UP)
		3:
			_camera.position = Vector3(0.82, 1.32, 0.58)
			_camera.look_at(Vector3(0.22, 0.96, 1.52), Vector3.UP)
	if _player_rig != null:
		_player_rig.set_body_silhouette_alpha(_BEHIND_CAMERA_BODY_ALPHA if _camera_index == 0 else 1.0)


func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(16.0, 16.0)
	layer.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	_hud_label = Label.new()
	margin.add_child(_hud_label)


func _update_hud() -> void:
	if _hud_label == null or _last_result == null:
		return
	var cam_names: Array[String] = [
		"Behind Player",
		"Side Broadcast",
		"Top-Down Curve",
		"Player & Racket Close-Up",
	]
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

	_hud_label.text = "\n".join([
		"Table Tennis Spin Visualizer (BallPhysics + ShotSolver + PlayerRig)",
		"Shot: %s | Quality: %s | Smash: %s" % [
			_last_preset_name,
			TableSpec.ShotQuality.keys()[_last_result.quality],
			"YES" if _last_result.is_smash else "no",
		],
		"Launch: %.2f m/s | Spin: %.0f rad/s | Net clearance: %.2f m | Bounce: %s" % [
			speed_ms,
			spin_rads,
			_last_result.net_clearance,
			bounce_text,
		],
		"Action [ [ / ] ]: %s (%d/%d) | Hand [B]: %s | Spin Input: (top=%+.2f, side=%+.2f)" % [
			String(current_action),
			display_action_idx + 1,
			RacketTiltSolver.EXPECTED_ACTIONS.size(),
			"Backhand" if _is_backhand_preview else "Forehand",
			_manual_topspin,
			_manual_sidespin,
		],
		"RacketTilt [%s] (x, y, z): (%+.1f, %+.1f, %+.1f) deg | Camera [C]: %s | Focus [Space]: %s" % [
			tilt_mode_label,
			tilt_deg.x,
			tilt_deg.y,
			tilt_deg.z,
			cam_names[_camera_index],
			"ON (0.45x)" if _focus_enabled else "OFF",
		],
		"Hardcore [H]: %s | Ghost Trail [G]: %s | Rig Inspector: [ [ / ] ] Actions  [Arrows / 0] Spin Tilt  [B] Hand" % [
			"ON (no aura)" if _hardcore_enabled else "OFF",
			"ON" if _keep_ghost_trail else "OFF",
		],
		"Shots: [1] Topspin  [2] Backspin Chop  [3] Right Sidespin  [4] Left Sidespin  [5] Compound",
		"       [6] Short Push  [7] Long Push  [8] High Smash  [9] Zero-Spin Ref  [R] Replay",
	])


func _make_box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	node.material_override = mat
	node.position = pos
	return node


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
