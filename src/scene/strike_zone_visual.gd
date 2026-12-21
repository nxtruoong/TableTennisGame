class_name StrikeZoneVisual
extends Node3D

const _ZONE_SHADER: Shader = preload("res://assets/shaders/strike_zone_fade.gdshader")
const _HIT_PLANE_Y: float = TableSpec.TABLE_HEIGHT + 0.012
const _SWEET_PLANE_Y: float = TableSpec.TABLE_HEIGHT + 0.018

var _strike_zone_mesh: MeshInstance3D = null
var _strike_zone_mat: ShaderMaterial = null
var _outer_ring: MeshInstance3D = null
var _outer_mat: StandardMaterial3D = null
var _sweet_disc: MeshInstance3D = null
var _sweet_mat: ShaderMaterial = null
var _balance_bar: MeshInstance3D = null
var _balance_mat: StandardMaterial3D = null
var _stamina_bar: MeshInstance3D = null
var _stamina_mat: StandardMaterial3D = null
var _split_ring: MeshInstance3D = null
var _split_mat: StandardMaterial3D = null

var _current_zone_color: Color = Color(0.98, 0.99, 1.0, 0.92)
var _current_sweet_color: Color = Color(0.24, 0.96, 0.48, 0.92)
var _current_zone_radii_xz: Vector2 = Vector2(PlayerFootworkSim.COMFORT_REACH_RADIUS, PlayerFootworkSim.COMFORT_REACH_RADIUS)
var _current_sweet_radii_xz: Vector2 = Vector2(PlayerFootworkSim.BASE_SWEET_SPOT_RADIUS, PlayerFootworkSim.BASE_SWEET_SPOT_RADIUS)
var _current_zone_offset_xz: Vector2 = Vector2.ZERO
var _current_sweet_offset_xz: Vector2 = Vector2.ZERO


func _ready() -> void:
	_ensure_meshes()


func _ensure_meshes() -> void:
	if _strike_zone_mesh != null:
		return
	_build_meshes()


func _build_meshes() -> void:
	var unit_quad: PlaneMesh = PlaneMesh.new()
	unit_quad.size = Vector2(2.0, 2.0)

	_strike_zone_mesh = MeshInstance3D.new()
	_strike_zone_mesh.mesh = unit_quad
	_strike_zone_mesh.position.y = _HIT_PLANE_Y
	_strike_zone_mesh.scale = Vector3(
		_current_zone_radii_xz.x,
		1.0,
		_current_zone_radii_xz.y
	)
	_strike_zone_mat = ShaderMaterial.new()
	_strike_zone_mat.shader = _ZONE_SHADER
	_strike_zone_mat.render_priority = -1
	_strike_zone_mat.set_shader_parameter("zone_color", _current_zone_color)
	_strike_zone_mat.set_shader_parameter("fill_alpha", 0.18)
	_strike_zone_mat.set_shader_parameter("rim_alpha", 0.16)
	_strike_zone_mat.set_shader_parameter("rim_width", 0.08)
	_strike_zone_mesh.material_override = _strike_zone_mat
	add_child(_strike_zone_mesh)

	_outer_ring = MeshInstance3D.new()
	var outer_torus: TorusMesh = TorusMesh.new()
	outer_torus.inner_radius = PlayerFootworkSim.COMFORT_REACH_RADIUS - 0.016
	outer_torus.outer_radius = PlayerFootworkSim.COMFORT_REACH_RADIUS
	outer_torus.rings = 48
	outer_torus.ring_segments = 10
	_outer_ring.mesh = outer_torus
	_outer_ring.position.y = 0.010
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat.albedo_color = Color(0.98, 0.99, 1.0, 0.16)
	_outer_ring.material_override = _outer_mat
	add_child(_outer_ring)

	_sweet_disc = MeshInstance3D.new()
	_sweet_disc.mesh = unit_quad
	_sweet_disc.position.y = _SWEET_PLANE_Y
	_sweet_disc.scale = Vector3(
		_current_sweet_radii_xz.x,
		1.0,
		_current_sweet_radii_xz.y
	)
	_sweet_mat = ShaderMaterial.new()
	_sweet_mat.shader = _ZONE_SHADER
	_sweet_mat.render_priority = 0
	_sweet_mat.set_shader_parameter("zone_color", _current_sweet_color)
	_sweet_mat.set_shader_parameter("fill_alpha", 0.28)
	_sweet_mat.set_shader_parameter("rim_alpha", 0.22)
	_sweet_mat.set_shader_parameter("rim_width", 0.14)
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

	var zone_color: Color = Color(0.98, 0.99, 1.0, 0.92)
	var zone_fill: float = 0.18
	var zone_rim: float = 0.16
	var bar_color: Color = Color(0.20, 0.92, 0.56, 0.88)
	if fw_state.balance < PlayerFootworkSim.OFF_BALANCE_THRESHOLD or fw_state.tier == PlayerFootworkState.Tier.STUMBLE:
		zone_color = Color(1.0, 0.32, 0.28, 0.95)
		zone_fill = 0.22
		zone_rim = 0.24
		bar_color = Color(1.0, 0.24, 0.20, 0.95)
	elif fw_state.balance < 0.72 or fw_state.tier == PlayerFootworkState.Tier.RECOVERY:
		zone_color = Color(1.0, 0.88, 0.56, 0.94)
		zone_fill = 0.20
		zone_rim = 0.20
		bar_color = Color(1.0, 0.72, 0.14, 0.92)
	elif fw_state.sidestep_tilt_timer > 0.0:
		zone_color = Color(0.98, 1.0, 0.98, 0.98)
		zone_fill = 0.22
		zone_rim = 0.22

	_current_zone_color = zone_color
	var zone_offset: Vector2 = eval.strike_zone_center_xz - fw_state.position_xz
	_current_zone_offset_xz = zone_offset
	_current_zone_radii_xz = eval.strike_zone_radius_xz
	_strike_zone_mesh.position = Vector3(zone_offset.x, _HIT_PLANE_Y, zone_offset.y)
	_strike_zone_mesh.scale = Vector3(_current_zone_radii_xz.x, 1.0, _current_zone_radii_xz.y)
	_strike_zone_mat.set_shader_parameter("zone_color", zone_color)
	_strike_zone_mat.set_shader_parameter("fill_alpha", zone_fill)
	_strike_zone_mat.set_shader_parameter("rim_alpha", zone_rim)

	_outer_ring.position = Vector3(zone_offset.x, 0.010, zone_offset.y)
	_outer_ring.scale = Vector3(
		_current_zone_radii_xz.x / PlayerFootworkSim.COMFORT_REACH_RADIUS,
		1.0,
		_current_zone_radii_xz.y / PlayerFootworkSim.COMFORT_REACH_RADIUS
	)
	_outer_mat.albedo_color = Color(zone_color.r, zone_color.g, zone_color.b, 0.16)

	var sweet_offset: Vector2 = eval.sweet_spot_center_xz - fw_state.position_xz
	_current_sweet_offset_xz = sweet_offset
	_current_sweet_radii_xz = eval.sweet_spot_radius_xz
	_sweet_disc.position = Vector3(sweet_offset.x, _SWEET_PLANE_Y, sweet_offset.y)
	_sweet_disc.scale = Vector3(_current_sweet_radii_xz.x, 1.0, _current_sweet_radii_xz.y)

	var sweet_color: Color = Color(0.24, 0.96, 0.48, 0.92)
	var sweet_fill: float = 0.28
	var sweet_rim: float = 0.22
	if eval.in_sweet_spot:
		sweet_color = Color(0.34, 1.0, 0.56, 1.0)
		sweet_fill = 0.40
		sweet_rim = 0.34
	elif eval.sidestep_tilted:
		sweet_color = Color(0.26, 1.0, 0.54, 0.98)
		sweet_fill = 0.34
		sweet_rim = 0.28

	_current_sweet_color = sweet_color
	_sweet_mat.set_shader_parameter("zone_color", sweet_color)
	_sweet_mat.set_shader_parameter("fill_alpha", sweet_fill)
	_sweet_mat.set_shader_parameter("rim_alpha", sweet_rim)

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


func get_strike_zone_color() -> Color:
	_ensure_meshes()
	return _current_zone_color


func get_sweet_spot_color() -> Color:
	_ensure_meshes()
	return _current_sweet_color


func get_strike_zone_radii_xz() -> Vector2:
	_ensure_meshes()
	return _current_zone_radii_xz


func get_sweet_spot_radii_xz() -> Vector2:
	_ensure_meshes()
	return _current_sweet_radii_xz


func get_strike_zone_offset_xz() -> Vector2:
	_ensure_meshes()
	return _current_zone_offset_xz


func get_sweet_spot_offset_xz() -> Vector2:
	_ensure_meshes()
	return _current_sweet_offset_xz


func get_strike_zone_radius() -> float:
	_ensure_meshes()
	return maxf(_current_zone_radii_xz.x, _current_zone_radii_xz.y)


func get_sweet_spot_radius() -> float:
	_ensure_meshes()
	return maxf(_current_sweet_radii_xz.x, _current_sweet_radii_xz.y)
