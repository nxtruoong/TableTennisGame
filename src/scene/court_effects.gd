class_name CourtEffects
extends Node3D

const _RIPPLE_POOL_SIZE: int = 6
const _RIPPLE_LIFETIME: float = 0.58

var _initialized: bool = false
var _shadow_disc: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null
var _ripples: Array[Dictionary] = []
var _ripple_cursor: int = 0
var _net_vibe_timer: float = 0.0
var _net_vibe_intensity: float = 0.0


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	_shadow_disc = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = TableSpec.BALL_RADIUS * 1.25
	cyl.bottom_radius = TableSpec.BALL_RADIUS * 1.25
	cyl.height = 0.002
	cyl.radial_segments = 24
	_shadow_disc.mesh = cyl
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.02, 0.04, 0.08, 0.58)
	_shadow_disc.material_override = _shadow_mat
	add_child(_shadow_disc)

	for _i: int in range(_RIPPLE_POOL_SIZE):
		var root: Node3D = Node3D.new()
		root.visible = false
		add_child(root)

		var ring: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.028
		torus.outer_radius = 0.042
		torus.rings = 32
		torus.ring_segments = 8
		ring.mesh = torus
		var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.emission_enabled = true
		ring.material_override = ring_mat
		root.add_child(ring)

		var kick_bar: MeshInstance3D = MeshInstance3D.new()
		var bar_mesh: BoxMesh = BoxMesh.new()
		bar_mesh.size = Vector3(0.016, 0.004, 0.14)
		kick_bar.mesh = bar_mesh
		kick_bar.position = Vector3(0.0, 0.002, 0.08)
		kick_bar.visible = false
		var kick_mat: StandardMaterial3D = StandardMaterial3D.new()
		kick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		kick_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		kick_mat.emission_enabled = true
		kick_bar.material_override = kick_mat
		root.add_child(kick_bar)

		_ripples.append({
			"root": root,
			"ring": ring,
			"ring_mat": ring_mat,
			"kick_bar": kick_bar,
			"kick_mat": kick_mat,
			"age": _RIPPLE_LIFETIME,
			"base_color": Color.WHITE,
			"max_scale": 3.4,
		})


func update_ball_shadow(ball_pos: Vector3, show_shadow: bool = true) -> void:
	_ensure_initialized()
	_shadow_disc.visible = show_shadow
	if not show_shadow:
		return

	var over_table: bool = TableSpec.is_within_table_xz(ball_pos.x, ball_pos.z) and ball_pos.y >= TableSpec.TABLE_HEIGHT - 0.01
	var surface_y: float = (TableSpec.TABLE_HEIGHT + 0.0024) if over_table else 0.003
	var height: float = maxf(0.0, ball_pos.y - surface_y)
	var spread: float = lerpf(0.95, 1.85, clampf(height / 1.15, 0.0, 1.0))
	var alpha: float = lerpf(0.68, 0.14, clampf(height / 1.25, 0.0, 1.0))

	_shadow_disc.position = Vector3(ball_pos.x, surface_y, ball_pos.z)
	_shadow_disc.scale = Vector3(spread, 1.0, spread)
	_shadow_mat.albedo_color = Color(0.02, 0.04, 0.08, alpha)


func spawn_bounce_ripple(pos: Vector3, color: Color, kick_xz: Vector2 = Vector2.ZERO, is_edge: bool = false) -> void:
	_ensure_initialized()
	var slot: Dictionary = _ripples[_ripple_cursor]
	_ripple_cursor = (_ripple_cursor + 1) % _ripples.size()

	var use_color: Color = Color(1.0, 0.86, 0.22) if is_edge else color
	var root: Node3D = slot["root"] as Node3D
	var ring: MeshInstance3D = slot["ring"] as MeshInstance3D
	var kick_bar: MeshInstance3D = slot["kick_bar"] as MeshInstance3D
	var kick_mat: StandardMaterial3D = slot["kick_mat"] as StandardMaterial3D

	root.position = Vector3(pos.x, TableSpec.TABLE_HEIGHT + 0.0035, pos.z)
	root.visible = true
	ring.scale = Vector3.ONE
	slot["age"] = 0.0
	slot["base_color"] = use_color
	slot["max_scale"] = 4.6 if is_edge else 3.4

	if kick_xz.length() > 0.35:
		kick_bar.visible = true
		var yaw: float = atan2(kick_xz.x, kick_xz.y)
		root.rotation = Vector3(0.0, yaw, 0.0)
		var bar_len: float = clampf(kick_xz.length() * 0.09, 0.7, 2.2)
		kick_bar.scale = Vector3(1.0, 1.0, bar_len)
		kick_bar.position = Vector3(0.0, 0.002, 0.07 * bar_len)
		kick_mat.albedo_color = Color(use_color.r, use_color.g, use_color.b, 0.90)
		kick_mat.emission = use_color * 1.4
	else:
		kick_bar.visible = false
		root.rotation = Vector3.ZERO


func spawn_foot_scuff(pos_xz: Vector2, is_dive: bool = false) -> void:
	_ensure_initialized()
	var slot: Dictionary = _ripples[_ripple_cursor]
	_ripple_cursor = (_ripple_cursor + 1) % _ripples.size()

	var root: Node3D = slot["root"] as Node3D
	var ring: MeshInstance3D = slot["ring"] as MeshInstance3D
	var kick_bar: MeshInstance3D = slot["kick_bar"] as MeshInstance3D
	root.position = Vector3(pos_xz.x, 0.006, pos_xz.y)
	root.rotation = Vector3.ZERO
	root.visible = true
	ring.scale = Vector3(2.2, 1.0, 2.2)
	kick_bar.visible = false
	slot["age"] = 0.0
	slot["base_color"] = Color(0.95, 0.78, 0.35) if is_dive else Color(0.70, 0.82, 0.96)
	slot["max_scale"] = 6.2 if is_dive else 4.2


func trigger_net_vibration(intensity: float = 1.0) -> void:
	_net_vibe_timer = 0.55
	_net_vibe_intensity = clampf(intensity, 0.2, 1.5)


func step_effects(dt: float, net_node: Node3D = null) -> void:
	_ensure_initialized()
	for slot: Dictionary in _ripples:
		var age: float = float(slot["age"])
		if age >= _RIPPLE_LIFETIME:
			continue
		age += dt
		slot["age"] = age
		var root: Node3D = slot["root"] as Node3D
		if age >= _RIPPLE_LIFETIME:
			root.visible = false
			continue
		var u: float = clampf(age / _RIPPLE_LIFETIME, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - u) * (1.0 - u)
		var ring: MeshInstance3D = slot["ring"] as MeshInstance3D
		var ring_mat: StandardMaterial3D = slot["ring_mat"] as StandardMaterial3D
		var kick_mat: StandardMaterial3D = slot["kick_mat"] as StandardMaterial3D
		var base_col: Color = slot["base_color"] as Color
		var s: float = lerpf(0.75, float(slot["max_scale"]), ease_out)
		ring.scale = Vector3(s, 1.0, s)
		var alpha: float = (1.0 - u) * 0.82
		ring_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, alpha)
		ring_mat.emission = base_col * (1.4 * (1.0 - u))
		kick_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, (1.0 - u) * 0.88)

	if _net_vibe_timer > 0.0:
		_net_vibe_timer = maxf(0.0, _net_vibe_timer - dt)
		if net_node != null:
			var t_elapsed: float = 0.55 - _net_vibe_timer
			var wobble: float = sin(t_elapsed * 46.0) * exp(-t_elapsed * 7.2) * 0.016 * _net_vibe_intensity
			net_node.position.z = wobble if _net_vibe_timer > 0.0 else 0.0
