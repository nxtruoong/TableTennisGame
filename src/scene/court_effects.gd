class_name CourtEffects
extends Node3D

const _RIPPLE_POOL_SIZE: int = 6
const _RIPPLE_LIFETIME: float = 0.58
const _CONTACT_FLASH_POOL_SIZE: int = 4
const _CONTACT_FLASH_LIFETIME: float = 0.45
const _ASSIST_ON_TINT: Color = Color(0.18, 0.94, 0.82)
const _ASSIST_OFF_TINT: Color = Color(1.0, 0.68, 0.18)

var _initialized: bool = false
var _shadow_disc: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null
var _ripples: Array[Dictionary] = []
var _ripple_cursor: int = 0
var _contact_flashes: Array[Dictionary] = []
var _contact_flash_cursor: int = 0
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

	for _j: int in range(_CONTACT_FLASH_POOL_SIZE):
		var f_root: Node3D = Node3D.new()
		f_root.visible = false
		add_child(f_root)

		var disc: MeshInstance3D = MeshInstance3D.new()
		var disc_mesh: CylinderMesh = CylinderMesh.new()
		disc_mesh.top_radius = 0.075
		disc_mesh.bottom_radius = 0.075
		disc_mesh.height = 0.0025
		disc_mesh.radial_segments = 28
		disc.mesh = disc_mesh
		disc.scale = Vector3(0.96, 1.0, 1.04)
		var disc_mat: StandardMaterial3D = StandardMaterial3D.new()
		disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		disc_mat.emission_enabled = true
		disc.material_override = disc_mat
		f_root.add_child(disc)

		var rim: MeshInstance3D = MeshInstance3D.new()
		var rim_mesh: TorusMesh = TorusMesh.new()
		rim_mesh.inner_radius = 0.068
		rim_mesh.outer_radius = 0.078
		rim_mesh.rings = 28
		rim_mesh.ring_segments = 8
		rim.mesh = rim_mesh
		rim.scale = Vector3(0.96, 1.0, 1.04)
		var rim_mat: StandardMaterial3D = StandardMaterial3D.new()
		rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rim_mat.emission_enabled = true
		rim.material_override = rim_mat
		f_root.add_child(rim)

		var normal_mat: StandardMaterial3D = StandardMaterial3D.new()
		normal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		normal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		normal_mat.emission_enabled = true

		var normal_shaft: MeshInstance3D = MeshInstance3D.new()
		var n_shaft_mesh: CylinderMesh = CylinderMesh.new()
		n_shaft_mesh.top_radius = 0.0045
		n_shaft_mesh.bottom_radius = 0.0045
		n_shaft_mesh.height = 0.13
		n_shaft_mesh.radial_segments = 10
		normal_shaft.mesh = n_shaft_mesh
		normal_shaft.position = Vector3(0.0, 0.065, 0.0)
		normal_shaft.material_override = normal_mat
		f_root.add_child(normal_shaft)

		var normal_tip: MeshInstance3D = MeshInstance3D.new()
		var n_tip_mesh: CylinderMesh = CylinderMesh.new()
		n_tip_mesh.top_radius = 0.0
		n_tip_mesh.bottom_radius = 0.013
		n_tip_mesh.height = 0.036
		n_tip_mesh.radial_segments = 12
		normal_tip.mesh = n_tip_mesh
		normal_tip.position = Vector3(0.0, 0.142, 0.0)
		normal_tip.material_override = normal_mat
		f_root.add_child(normal_tip)

		var brush_pivot: Node3D = Node3D.new()
		brush_pivot.position = Vector3(0.0, 0.004, 0.0)
		brush_pivot.visible = false
		f_root.add_child(brush_pivot)

		var brush_mat: StandardMaterial3D = StandardMaterial3D.new()
		brush_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		brush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		brush_mat.emission_enabled = true

		var brush_shaft: MeshInstance3D = MeshInstance3D.new()
		var b_shaft_mesh: CylinderMesh = CylinderMesh.new()
		b_shaft_mesh.top_radius = 0.0032
		b_shaft_mesh.bottom_radius = 0.0032
		b_shaft_mesh.height = 0.12
		b_shaft_mesh.radial_segments = 8
		brush_shaft.mesh = b_shaft_mesh
		brush_shaft.material_override = brush_mat
		brush_pivot.add_child(brush_shaft)

		var brush_tip: MeshInstance3D = MeshInstance3D.new()
		var b_tip_mesh: CylinderMesh = CylinderMesh.new()
		b_tip_mesh.top_radius = 0.0
		b_tip_mesh.bottom_radius = 0.010
		b_tip_mesh.height = 0.028
		b_tip_mesh.radial_segments = 10
		brush_tip.mesh = b_tip_mesh
		brush_tip.material_override = brush_mat
		brush_pivot.add_child(brush_tip)

		_contact_flashes.append({
			"root": f_root,
			"disc": disc,
			"rim": rim,
			"disc_mat": disc_mat,
			"rim_mat": rim_mat,
			"normal_mat": normal_mat,
			"brush_pivot": brush_pivot,
			"brush_shaft": brush_shaft,
			"brush_tip": brush_tip,
			"brush_mat": brush_mat,
			"age": _CONTACT_FLASH_LIFETIME,
			"plane_color": Color.WHITE,
			"normal_color": _ASSIST_ON_TINT,
			"brush_color": Color.WHITE,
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
		var bar_len: float = clampf(0.45 + kick_xz.length() * 0.65, 0.7, 2.2)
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


func spawn_contact_flash(
	contact_pos: Vector3,
	face_normal: Vector3,
	racket_velocity: Vector3,
	color: Color,
	assist_used: bool = true
) -> void:
	_ensure_initialized()
	if face_normal.length_squared() <= 1e-6:
		return
	var slot: Dictionary = _contact_flashes[_contact_flash_cursor]
	_contact_flash_cursor = (_contact_flash_cursor + 1) % _contact_flashes.size()

	var n: Vector3 = face_normal.normalized()
	var ref_vec: Vector3 = Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var bx: Vector3 = ref_vec.cross(n).normalized()
	var bz: Vector3 = bx.cross(n).normalized()
	var plane_basis: Basis = Basis(bx, n, bz)

	var f_root: Node3D = slot["root"] as Node3D
	f_root.position = contact_pos
	f_root.basis = plane_basis
	f_root.visible = true

	var disc: MeshInstance3D = slot["disc"] as MeshInstance3D
	var rim: MeshInstance3D = slot["rim"] as MeshInstance3D
	disc.scale = Vector3(0.96, 1.0, 1.04)
	rim.scale = Vector3(0.96, 1.0, 1.04)

	var normal_col: Color = _ASSIST_ON_TINT if assist_used else _ASSIST_OFF_TINT
	var plane_col: Color = color.lerp(normal_col, 0.28)
	var brush_col: Color = color.lightened(0.18)

	slot["age"] = 0.0
	slot["plane_color"] = plane_col
	slot["normal_color"] = normal_col
	slot["brush_color"] = brush_col

	var v_tan: Vector3 = racket_velocity - n * racket_velocity.dot(n)
	var v_tan_speed: float = v_tan.length()
	var brush_pivot: Node3D = slot["brush_pivot"] as Node3D
	if v_tan_speed > 0.35:
		brush_pivot.visible = true
		var local_tan: Vector3 = plane_basis.inverse() * v_tan
		var tan_dir_xz: Vector3 = Vector3(local_tan.x, 0.0, local_tan.z).normalized()
		var tan_side: Vector3 = tan_dir_xz.cross(Vector3.UP).normalized()
		brush_pivot.basis = Basis(tan_side, tan_dir_xz, Vector3.UP)
		var brush_len: float = clampf(0.075 + v_tan_speed * 0.011, 0.085, 0.24)
		var brush_shaft: MeshInstance3D = slot["brush_shaft"] as MeshInstance3D
		var brush_tip: MeshInstance3D = slot["brush_tip"] as MeshInstance3D
		brush_shaft.scale = Vector3(1.0, brush_len / 0.12, 1.0)
		brush_shaft.position = Vector3(0.0, brush_len * 0.5, 0.0)
		brush_tip.position = Vector3(0.0, brush_len + 0.014, 0.0)
	else:
		brush_pivot.visible = false

	_apply_contact_flash_visual(slot, 0.0)


func get_active_contact_flash_count() -> int:
	_ensure_initialized()
	var count: int = 0
	for slot: Dictionary in _contact_flashes:
		var f_root: Node3D = slot["root"] as Node3D
		if f_root.visible and float(slot["age"]) < _CONTACT_FLASH_LIFETIME:
			count += 1
	return count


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

	for f_slot: Dictionary in _contact_flashes:
		var f_age: float = float(f_slot["age"])
		if f_age >= _CONTACT_FLASH_LIFETIME:
			continue
		f_age += dt
		f_slot["age"] = f_age
		var f_root: Node3D = f_slot["root"] as Node3D
		if f_age >= _CONTACT_FLASH_LIFETIME:
			f_root.visible = false
			continue
		var f_u: float = clampf(f_age / _CONTACT_FLASH_LIFETIME, 0.0, 1.0)
		_apply_contact_flash_visual(f_slot, f_u)

	if _net_vibe_timer > 0.0:
		_net_vibe_timer = maxf(0.0, _net_vibe_timer - dt)
		if net_node != null:
			var t_elapsed: float = 0.55 - _net_vibe_timer
			var wobble: float = sin(t_elapsed * 46.0) * exp(-t_elapsed * 7.2) * 0.016 * _net_vibe_intensity
			net_node.position.z = wobble if _net_vibe_timer > 0.0 else 0.0


func _apply_contact_flash_visual(slot: Dictionary, u: float) -> void:
	var fade: float = (1.0 - u) * (1.0 - u)
	var ease_out: float = 1.0 - fade
	var plane_scale: float = lerpf(0.92, 1.08, ease_out)
	var disc: MeshInstance3D = slot["disc"] as MeshInstance3D
	var rim: MeshInstance3D = slot["rim"] as MeshInstance3D
	disc.scale = Vector3(0.96 * plane_scale, 1.0, 1.04 * plane_scale)
	rim.scale = Vector3(0.96 * plane_scale, 1.0, 1.04 * plane_scale)

	var plane_col: Color = slot["plane_color"] as Color
	var normal_col: Color = slot["normal_color"] as Color
	var brush_col: Color = slot["brush_color"] as Color

	var disc_mat: StandardMaterial3D = slot["disc_mat"] as StandardMaterial3D
	var rim_mat: StandardMaterial3D = slot["rim_mat"] as StandardMaterial3D
	var normal_mat: StandardMaterial3D = slot["normal_mat"] as StandardMaterial3D
	var brush_mat: StandardMaterial3D = slot["brush_mat"] as StandardMaterial3D

	disc_mat.albedo_color = Color(plane_col.r, plane_col.g, plane_col.b, 0.30 * fade)
	disc_mat.emission = plane_col * (0.75 * fade)
	rim_mat.albedo_color = Color(plane_col.r, plane_col.g, plane_col.b, 0.88 * fade)
	rim_mat.emission = plane_col * (1.35 * fade)
	normal_mat.albedo_color = Color(normal_col.r, normal_col.g, normal_col.b, 0.94 * fade)
	normal_mat.emission = normal_col * (1.60 * fade)
	brush_mat.albedo_color = Color(brush_col.r, brush_col.g, brush_col.b, 0.90 * fade)
	brush_mat.emission = brush_col * (1.45 * fade)
