class_name StrikeZoneVisual
extends Node3D

var _outer_ring: MeshInstance3D = null
var _outer_mat: StandardMaterial3D = null
var _sweet_disc: MeshInstance3D = null
var _sweet_mat: StandardMaterial3D = null
var _balance_bar: MeshInstance3D = null
var _balance_mat: StandardMaterial3D = null
var _stamina_bar: MeshInstance3D = null
var _stamina_mat: StandardMaterial3D = null
var _split_ring: MeshInstance3D = null
var _split_mat: StandardMaterial3D = null


func _ready() -> void:
	_ensure_meshes()


func _ensure_meshes() -> void:
	if _outer_ring != null:
		return
	_build_meshes()


func _build_meshes() -> void:
	_outer_ring = MeshInstance3D.new()
	var outer_torus: TorusMesh = TorusMesh.new()
	outer_torus.inner_radius = PlayerFootworkSim.COMFORT_REACH_RADIUS - 0.025
	outer_torus.outer_radius = PlayerFootworkSim.COMFORT_REACH_RADIUS
	outer_torus.rings = 48
	outer_torus.ring_segments = 12
	_outer_ring.mesh = outer_torus
	_outer_ring.position.y = 0.008
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat.albedo_color = Color(0.22, 0.90, 1.0, 0.42)
	_outer_ring.material_override = _outer_mat
	add_child(_outer_ring)

	_sweet_disc = MeshInstance3D.new()
	var sweet_torus: TorusMesh = TorusMesh.new()
	sweet_torus.inner_radius = 0.01
	sweet_torus.outer_radius = PlayerFootworkSim.BASE_SWEET_SPOT_RADIUS
	sweet_torus.rings = 36
	sweet_torus.ring_segments = 8
	_sweet_disc.mesh = sweet_torus
	_sweet_disc.scale = Vector3(1.0, 0.08, 1.0)
	_sweet_disc.position.y = 0.010
	_sweet_mat = StandardMaterial3D.new()
	_sweet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sweet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sweet_mat.albedo_color = Color(1.0, 0.84, 0.30, 0.36)
	_sweet_disc.material_override = _sweet_mat
	add_child(_sweet_disc)

	_balance_bar = MeshInstance3D.new()
	var bar_box: BoxMesh = BoxMesh.new()
	bar_box.size = Vector3(0.72, 0.006, 0.055)
	_balance_bar.mesh = bar_box
	_balance_bar.position = Vector3(0.0, 0.012, 0.42)
	_balance_mat = StandardMaterial3D.new()
	_balance_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_balance_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_balance_mat.albedo_color = Color(0.20, 0.92, 0.56, 0.85)
	_balance_bar.material_override = _balance_mat
	add_child(_balance_bar)

	_stamina_bar = MeshInstance3D.new()
	var stam_box: BoxMesh = BoxMesh.new()
	stam_box.size = Vector3(0.72, 0.005, 0.032)
	_stamina_bar.mesh = stam_box
	_stamina_bar.position = Vector3(0.0, 0.011, 0.53)
	_stamina_mat = StandardMaterial3D.new()
	_stamina_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stamina_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stamina_mat.albedo_color = Color(0.26, 0.76, 1.0, 0.80)
	_stamina_bar.material_override = _stamina_mat
	add_child(_stamina_bar)

	_split_ring = MeshInstance3D.new()
	var split_torus: TorusMesh = TorusMesh.new()
	split_torus.inner_radius = 0.28
	split_torus.outer_radius = 0.32
	split_torus.rings = 32
	split_torus.ring_segments = 8
	_split_ring.mesh = split_torus
	_split_ring.position.y = 0.014
	_split_ring.visible = false
	_split_mat = StandardMaterial3D.new()
	_split_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_split_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_split_mat.albedo_color = Color(1.0, 0.96, 0.72, 0.75)
	_split_ring.material_override = _split_mat
	add_child(_split_ring)


func sync_state(fw_state: PlayerFootworkState, eval: StrikeReachEval) -> void:
	_ensure_meshes()
	position = Vector3(fw_state.position_xz.x, 0.0, fw_state.position_xz.y)

	var ring_color: Color = Color(0.22, 0.90, 1.0, 0.40)
	var bar_color: Color = Color(0.20, 0.92, 0.56, 0.88)
	if fw_state.balance < PlayerFootworkSim.OFF_BALANCE_THRESHOLD or fw_state.tier == PlayerFootworkState.Tier.STUMBLE:
		ring_color = Color(1.0, 0.24, 0.20, 0.72)
		bar_color = Color(1.0, 0.24, 0.20, 0.95)
	elif fw_state.balance < 0.72 or fw_state.tier == PlayerFootworkState.Tier.RECOVERY:
		ring_color = Color(1.0, 0.72, 0.14, 0.56)
		bar_color = Color(1.0, 0.72, 0.14, 0.92)
	elif fw_state.sidestep_tilt_timer > 0.0:
		ring_color = Color(1.0, 0.86, 0.32, 0.62)

	_outer_mat.albedo_color = ring_color
	var radius_scale: float = (
		PlayerFootworkSim.MAX_DIVE_REACH_RADIUS / PlayerFootworkSim.COMFORT_REACH_RADIUS
		if fw_state.tier == PlayerFootworkState.Tier.DIVE
		else 1.0
	)
	_outer_ring.scale = Vector3(radius_scale, 1.0, radius_scale)

	var sweet_offset: Vector2 = eval.sweet_spot_center_xz - fw_state.position_xz
	_sweet_disc.position = Vector3(sweet_offset.x, 0.010, sweet_offset.y)
	var sweet_scale: float = (
		PlayerFootworkSim.TILTED_SWEET_SPOT_RADIUS / PlayerFootworkSim.BASE_SWEET_SPOT_RADIUS
		if eval.sidestep_tilted
		else 1.0
	)
	_sweet_disc.scale = Vector3(sweet_scale, 0.08, sweet_scale)
	_sweet_mat.albedo_color = (
		Color(1.0, 0.90, 0.28, 0.62)
		if eval.in_sweet_spot
		else (Color(1.0, 0.84, 0.30, 0.46) if eval.sidestep_tilted else Color(0.45, 0.86, 1.0, 0.26))
	)

	var bal_frac: float = clampf(fw_state.balance, 0.05, 1.0)
	_balance_bar.scale = Vector3(bal_frac, 1.0, 1.0)
	var bar_z: float = 0.46 if fw_state.side == TableSpec.CourtSide.PLAYER else -0.46
	_balance_bar.position = Vector3(0.0, 0.012, bar_z)
	_balance_mat.albedo_color = bar_color

	var stam_frac: float = clampf(fw_state.stamina, 0.05, 1.0)
	_stamina_bar.scale = Vector3(stam_frac, 1.0, 1.0)
	_stamina_bar.position = Vector3(0.0, 0.011, bar_z + (0.065 if fw_state.side == TableSpec.CourtSide.PLAYER else -0.065))
	_stamina_mat.albedo_color = (
		Color(1.0, 0.62, 0.18, 0.88)
		if fw_state.stamina < PlayerFootworkSim.LOW_STAMINA_THRESHOLD
		else Color(0.26, 0.76, 1.0, 0.80)
	)

	if fw_state.split_step_timer > 0.0:
		var u_split: float = 1.0 - clampf(fw_state.split_step_timer / PlayerFootworkSim.SPLIT_STEP_DURATION, 0.0, 1.0)
		_split_ring.visible = true
		var s_pulse: float = lerpf(0.85, 1.45, u_split)
		_split_ring.scale = Vector3(s_pulse, 1.0, s_pulse)
		_split_mat.albedo_color = Color(1.0, 0.96, 0.72, (1.0 - u_split) * 0.82)
	else:
		_split_ring.visible = false
