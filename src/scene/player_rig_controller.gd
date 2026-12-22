class_name PlayerRigController
extends Node3D

const _RIG_SCENE: PackedScene = preload("res://assets/characters/player_rigged.glb")
const _RETURN_TO_IDLE_BLEND: float = 0.18
const _FOREHAND_LOAD: StringName = &"preparation/forehand"
const _FOREHAND_LOAD_END: float = 11.0 / 30.0

var _initialized: bool = false
var _rig_instance: Node3D = null
var _skeleton: Skeleton3D = null
var _animation_player: AnimationPlayer = null
var _player_body: MeshInstance3D = null
var _joola_racket: MeshInstance3D = null
var _tilt_modifier: RacketTiltModifier = null
var _body_opaque_material: StandardMaterial3D = null
var _body_silhouette_material: StandardMaterial3D = null
var _body_tint: Color = Color.WHITE
var _silhouette_alpha: float = 1.0
var _current_action: StringName = &"idle_ready"
var _hold_loop_override: bool = false
var _stroke_lock_timer: float = 0.0


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rig_instance = _RIG_SCENE.instantiate() as Node3D
	add_child(_rig_instance)

	_skeleton = _rig_instance.find_child("Skeleton3D", true, false) as Skeleton3D
	_animation_player = _rig_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player_body = _rig_instance.find_child("PlayerBody", true, false) as MeshInstance3D
	_joola_racket = _rig_instance.find_child("JoolaRacket", true, false) as MeshInstance3D

	if _skeleton != null:
		_tilt_modifier = RacketTiltModifier.new()
		_tilt_modifier.name = "RacketTiltModifier"
		_tilt_modifier.bone_name = "RacketTilt"
		_skeleton.add_child(_tilt_modifier)

	_prepare_silhouette_material()
	_configure_animation_loops()

	if _animation_player != null:
		var preparation := AnimationLibrary.new()
		preparation.add_animation(&"forehand", _animation_player.get_animation(&"fh_drive_topspin"))
		_animation_player.add_animation_library(&"preparation", preparation)
		_animation_player.animation_finished.connect(_on_animation_finished)
		play_action(&"idle_ready", 0.0, false)


func _prepare_silhouette_material() -> void:
	if _player_body == null:
		return
	var source_mat: Material = null
	if _player_body.mesh != null and _player_body.mesh.get_surface_count() > 0:
		source_mat = _player_body.mesh.surface_get_material(0)
	if source_mat is StandardMaterial3D:
		_body_opaque_material = (source_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		_body_silhouette_material = (source_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		_body_opaque_material = StandardMaterial3D.new()
		_body_silhouette_material = StandardMaterial3D.new()
	_body_opaque_material.roughness = 0.52
	_body_silhouette_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_body_silhouette_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY


func _configure_animation_loops() -> void:
	if _animation_player == null:
		return
	for anim_name_str: String in _animation_player.get_animation_list():
		var anim_name: StringName = StringName(anim_name_str)
		var anim: Animation = _animation_player.get_animation(anim_name)
		if anim == null:
			continue
		anim.loop_mode = Animation.LOOP_LINEAR if RacketTiltSolver.is_looping_action(anim_name) else Animation.LOOP_NONE


func play_action(
	action_name: StringName,
	blend_time: float = 0.12,
	loop_override: bool = false,
	lock_duration: float = 0.0
) -> void:
	_ensure_initialized()
	if _animation_player == null or not _animation_player.has_animation(action_name):
		return
	_hold_loop_override = loop_override
	var should_restart: bool = (
		_animation_player.current_animation == String(action_name)
		and not RacketTiltSolver.is_looping_action(action_name)
	)
	_current_action = action_name
	if action_name == &"idle_ready" and _tilt_modifier != null:
		_tilt_modifier.clear_contact_pose()
	if _tilt_modifier != null:
		_tilt_modifier.invalidate_cached_racket_pose()
	if action_name == _FOREHAND_LOAD:
		_animation_player.play_section(action_name, 0.0, _FOREHAND_LOAD_END, blend_time, 1.5)
	else:
		_animation_player.play(action_name, maxf(blend_time, 0.0))
	if should_restart:
		_animation_player.seek(0.0, true)
	if lock_duration > 0.0:
		_stroke_lock_timer = maxf(_stroke_lock_timer, lock_duration)


func play_shot(req: ShotRequest, res: ShotResult, is_backhand: bool = false) -> StringName:
	_ensure_initialized()
	var is_smash: bool = res != null and res.is_smash
	var action_name: StringName = RacketTiltSolver.action_for_shot(
		req.mode,
		req.topspin_input,
		req.sidespin_input,
		req.stroke_distance,
		is_backhand,
		is_smash
	)
	if res != null and res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP:
		action_name = &"off_balance_stumble"
	var delta_deg: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(
		action_name,
		req.mode,
		req.topspin_input,
		req.sidespin_input,
		is_backhand,
		is_smash
	)
	if _tilt_modifier != null:
		_tilt_modifier.blend_mode = RacketTiltModifier.BlendMode.ADDITIVE
		_tilt_modifier.override_weight = 1.0
		_tilt_modifier.target_tilt_degrees = delta_deg
	var prepared := _current_action == _FOREHAND_LOAD and action_name == &"fh_drive_topspin"
	play_action(action_name, 0.045 if prepared else 0.10, false)
	var anim: Animation = (
		_animation_player.get_animation(action_name)
		if (_animation_player != null and _animation_player.has_animation(action_name))
		else null
	)
	if _animation_player != null and anim != null:
		var contact_t: float = RacketTiltSolver.contact_time_for_action(action_name)
		if contact_t > 0.0:
			var seek_t: float = clampf(maxf(0.0, contact_t - 0.025), 0.0, maxf(0.0, anim.length - 0.01))
			_animation_player.seek(seek_t, true)
	if _tilt_modifier != null:
		if res != null and res.face_normal.length_squared() > 0.5:
			if action_name == &"fh_drive_topspin":
				_tilt_modifier.trigger_contact_pose(res.contact_point, res.face_normal, false, 0.012, 0.105)
			else:
				_tilt_modifier.trigger_contact_pose(res.contact_point, res.face_normal, is_backhand)
			_tilt_modifier.apply_contact_pose_immediate()
		else:
			_tilt_modifier.clear_contact_pose()
	_stroke_lock_timer = minf(anim.length * 0.72, 0.62) if anim != null else 0.45
	return action_name


func play_whiff_swing(
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	stroke_distance: float,
	is_backhand: bool
) -> StringName:
	_ensure_initialized()
	var action_name: StringName = RacketTiltSolver.action_for_shot(
		mode,
		topspin_input,
		sidespin_input,
		stroke_distance,
		is_backhand,
		false
	)
	var delta_deg: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(
		action_name,
		mode,
		topspin_input,
		sidespin_input,
		is_backhand,
		false
	)
	if _tilt_modifier != null:
		_tilt_modifier.clear_contact_pose()
		_tilt_modifier.blend_mode = RacketTiltModifier.BlendMode.ADDITIVE
		_tilt_modifier.override_weight = 1.0
		_tilt_modifier.target_tilt_degrees = delta_deg
	var prepared := _current_action == _FOREHAND_LOAD and action_name == &"fh_drive_topspin"
	play_action(action_name, 0.08, false)
	if prepared:
		_animation_player.seek(_FOREHAND_LOAD_END, true)
	_stroke_lock_timer = 0.28
	return action_name


func sync_footwork(fw_state: PlayerFootworkState, dt: float, preparing_topspin: bool = false) -> void:
	_ensure_initialized()
	_stroke_lock_timer = maxf(0.0, _stroke_lock_timer - maxf(dt, 0.0))

	var target_pos: Vector3 = Vector3(fw_state.position_xz.x, fw_state.foot_plant_hop_y, fw_state.position_xz.y)
	position = position.lerp(target_pos, clampf(1.0 - exp(-22.0 * maxf(dt, 0.0)), 0.0, 1.0))

	var target_yaw: float = fw_state.facing_yaw_rad + PI
	var lean_pitch: float = deg_to_rad(fw_state.body_lean_deg.x * 0.28)
	var lean_roll: float = deg_to_rad(fw_state.body_lean_deg.y * 0.30)
	var rot_blend: float = clampf(1.0 - exp(-14.0 * maxf(dt, 0.0)), 0.0, 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, rot_blend)
	rotation.x = lerpf(rotation.x, lean_pitch, rot_blend)
	rotation.z = lerpf(rotation.z, lean_roll, rot_blend)

	var urgent_footwork: bool = (
		fw_state.tier == PlayerFootworkState.Tier.DIVE
		or fw_state.tier == PlayerFootworkState.Tier.STUMBLE
	)
	if _stroke_lock_timer > 0.0 and not urgent_footwork:
		return

	var desired: StringName = fw_state.recommended_action
	if preparing_topspin and desired == &"aim_lock" and fw_state.stance == TableSpec.Stance.FOREHAND:
		desired = _FOREHAND_LOAD
	if desired != _current_action:
		var blend_s: float = 0.08 if urgent_footwork else 0.12
		play_action(desired, blend_s, false)
		if urgent_footwork:
			_stroke_lock_timer = 0.32


func set_spin_tilt(
	mode: TableSpec.ShotMode,
	topspin_input: float,
	sidespin_input: float,
	is_backhand: bool = false,
	is_smash: bool = false,
	immediate: bool = false,
	blend_mode: RacketTiltModifier.BlendMode = RacketTiltModifier.BlendMode.OVERRIDE
) -> Vector3:
	_ensure_initialized()
	var tilt_deg: Vector3 = (
		RacketTiltSolver.solve_additive_delta_degrees(_current_action, mode, topspin_input, sidespin_input, is_backhand, is_smash)
		if blend_mode == RacketTiltModifier.BlendMode.ADDITIVE
		else RacketTiltSolver.solve_tilt_degrees(mode, topspin_input, sidespin_input, is_backhand, is_smash)
	)
	if _tilt_modifier != null:
		_tilt_modifier.clear_contact_pose()
		if immediate:
			_tilt_modifier.apply_tilt_immediate(tilt_deg, 1.0, blend_mode)
		else:
			_tilt_modifier.blend_mode = blend_mode
			_tilt_modifier.override_weight = 1.0
			_tilt_modifier.target_tilt_degrees = tilt_deg
	return tilt_deg


func get_racket_blade_world_position() -> Vector3:
	_ensure_initialized()
	if _tilt_modifier != null:
		return _tilt_modifier.get_racket_world_transform() * RacketTiltModifier.RACKET_BLADE_CENTER_LOCAL
	if _skeleton == null:
		return RacketTiltModifier.get_node_world_transform(self).origin
	var tilt_idx: int = _skeleton.find_bone("RacketTilt")
	if tilt_idx < 0:
		return RacketTiltModifier.get_node_world_transform(_skeleton).origin
	var world_xf: Transform3D = RacketTiltModifier.get_node_world_transform(_skeleton) * RacketTiltModifier.compute_bone_global_pose(_skeleton, tilt_idx)
	return world_xf * RacketTiltModifier.RACKET_BLADE_CENTER_LOCAL


func get_racket_face_world_normal(is_backhand: bool = false) -> Vector3:
	_ensure_initialized()
	var local_normal: Vector3 = (
		RacketTiltModifier.RACKET_BACKHAND_LOCAL_NORMAL
		if is_backhand
		else RacketTiltModifier.RACKET_FOREHAND_LOCAL_NORMAL
	)
	if _tilt_modifier != null:
		return (_tilt_modifier.get_racket_world_transform().basis * local_normal).normalized()
	if _skeleton == null:
		return Vector3(0.0, 0.0, -1.0)
	var tilt_idx: int = _skeleton.find_bone("RacketTilt")
	if tilt_idx < 0:
		return Vector3(0.0, 0.0, -1.0)
	var world_xf: Transform3D = RacketTiltModifier.get_node_world_transform(_skeleton) * RacketTiltModifier.compute_bone_global_pose(_skeleton, tilt_idx)
	return (world_xf.basis * local_normal).normalized()


func get_tilt_blend_mode() -> RacketTiltModifier.BlendMode:
	_ensure_initialized()
	if _tilt_modifier == null:
		return RacketTiltModifier.BlendMode.ADDITIVE
	return _tilt_modifier.blend_mode


func set_speed_scale(playback_scale: float) -> void:
	_ensure_initialized()
	var clamped_scale: float = maxf(playback_scale, 0.0)
	if _animation_player != null:
		_animation_player.speed_scale = clamped_scale
	if _tilt_modifier != null:
		_tilt_modifier.set_time_scale(clamped_scale)


func set_body_tint(tint: Color) -> void:
	_ensure_initialized()
	_body_tint = tint
	_apply_body_material()


func set_body_silhouette_alpha(alpha: float) -> void:
	_ensure_initialized()
	_silhouette_alpha = clampf(alpha, 0.0, 1.0)
	_apply_body_material()


func _apply_body_material() -> void:
	if _player_body == null:
		return
	if _body_silhouette_material == null or _body_opaque_material == null:
		_prepare_silhouette_material()
	if _silhouette_alpha >= 0.99:
		if _body_tint.is_equal_approx(Color.WHITE):
			_player_body.material_override = null
		else:
			_body_opaque_material.albedo_color = _body_tint
			_player_body.material_override = _body_opaque_material
		return
	var sil_col: Color = Color(0.72, 0.82, 0.96, _silhouette_alpha)
	if not _body_tint.is_equal_approx(Color.WHITE):
		sil_col = Color(_body_tint.r * 1.15, _body_tint.g * 1.15, _body_tint.b * 1.15, _silhouette_alpha)
	_body_silhouette_material.albedo_color = sil_col
	_player_body.material_override = _body_silhouette_material


func get_skeleton() -> Skeleton3D:
	_ensure_initialized()
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	_ensure_initialized()
	return _animation_player


func get_tilt_modifier() -> RacketTiltModifier:
	_ensure_initialized()
	return _tilt_modifier


func get_current_action() -> StringName:
	_ensure_initialized()
	return _current_action


func get_current_tilt_degrees() -> Vector3:
	_ensure_initialized()
	if _tilt_modifier == null:
		return Vector3.ZERO
	return _tilt_modifier.current_tilt_degrees


func _on_animation_finished(anim_name: StringName) -> void:
	if _animation_player == null or anim_name == _FOREHAND_LOAD:
		return
	if _hold_loop_override and anim_name == _current_action:
		_animation_player.play(_current_action, 0.08)
		return
	if not RacketTiltSolver.is_looping_action(anim_name):
		_current_action = &"idle_ready"
		if _tilt_modifier != null:
			_tilt_modifier.clear_contact_pose()
			if _tilt_modifier.blend_mode == RacketTiltModifier.BlendMode.ADDITIVE:
				_tilt_modifier.target_tilt_degrees = Vector3.ZERO
		_animation_player.play(&"idle_ready", _RETURN_TO_IDLE_BLEND)
