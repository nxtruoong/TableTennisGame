class_name CourtArenaBuilder
extends RefCounted


static func build_environment(parent: Node3D) -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0E131D")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8BA0BE")
	env.ambient_light_energy = 0.52

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58.0, 26.0, 0.0)
	key_light.light_energy = 1.48
	key_light.shadow_enabled = true
	parent.add_child(key_light)

	var rim_light: OmniLight3D = OmniLight3D.new()
	rim_light.position = Vector3(0.0, 2.95, 0.0)
	rim_light.omni_range = 9.0
	rim_light.light_energy = 0.95
	parent.add_child(rim_light)


static func build_court(parent: Node3D) -> Node3D:
	parent.add_child(_make_box(
		Vector3(14.0, 0.05, 16.0),
		Vector3(0.0, -0.030, 0.0),
		Color("#1B212D"),
		0.85
	))

	parent.add_child(_make_box(
		Vector3(6.40, 0.012, 7.60),
		Vector3(0.0, -0.004, 0.0),
		Color("#6B242E"),
		0.72
	))

	var court_line_col: Color = Color(0.92, 0.93, 0.96, 0.42)
	parent.add_child(_make_box(Vector3(4.30, 0.003, 0.03), Vector3(0.0, 0.004, 3.25), court_line_col, 0.6, true))
	parent.add_child(_make_box(Vector3(4.30, 0.003, 0.03), Vector3(0.0, 0.004, -3.25), court_line_col, 0.6, true))
	parent.add_child(_make_box(Vector3(0.03, 0.003, 6.50), Vector3(2.15, 0.004, 0.0), court_line_col, 0.6, true))
	parent.add_child(_make_box(Vector3(0.03, 0.003, 6.50), Vector3(-2.15, 0.004, 0.0), court_line_col, 0.6, true))

	var top_thickness: float = 0.04
	parent.add_child(_make_box(
		Vector3(TableSpec.TABLE_WIDTH, top_thickness, TableSpec.TABLE_LENGTH),
		Vector3(0.0, TableSpec.TABLE_HEIGHT - top_thickness * 0.5, 0.0),
		Color("#113A78"),
		0.38
	))

	parent.add_child(_make_box(
		Vector3(TableSpec.TABLE_WIDTH - 0.10, 0.06, TableSpec.TABLE_LENGTH - 0.10),
		Vector3(0.0, TableSpec.TABLE_HEIGHT - top_thickness - 0.03, 0.0),
		Color("#151B26"),
		0.55
	))

	var line_y: float = TableSpec.TABLE_HEIGHT + 0.0015
	var line_w: float = 0.02
	parent.add_child(_make_box(Vector3(TableSpec.TABLE_WIDTH, 0.002, line_w), Vector3(0.0, line_y, TableSpec.HALF_LENGTH - line_w * 0.5), Color.WHITE, 0.45))
	parent.add_child(_make_box(Vector3(TableSpec.TABLE_WIDTH, 0.002, line_w), Vector3(0.0, line_y, -TableSpec.HALF_LENGTH + line_w * 0.5), Color.WHITE, 0.45))
	parent.add_child(_make_box(Vector3(line_w, 0.002, TableSpec.TABLE_LENGTH), Vector3(TableSpec.HALF_WIDTH - line_w * 0.5, line_y, 0.0), Color.WHITE, 0.45))
	parent.add_child(_make_box(Vector3(line_w, 0.002, TableSpec.TABLE_LENGTH), Vector3(-TableSpec.HALF_WIDTH + line_w * 0.5, line_y, 0.0), Color.WHITE, 0.45))
	parent.add_child(_make_box(Vector3(0.006, 0.002, TableSpec.TABLE_LENGTH), Vector3(0.0, line_y, 0.0), Color(0.95, 0.95, 0.95), 0.45))

	var leg_h: float = TableSpec.TABLE_HEIGHT - top_thickness
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			parent.add_child(_make_box(
				Vector3(0.065, leg_h, 0.065),
				Vector3(sx * (TableSpec.HALF_WIDTH - 0.16), leg_h * 0.5, sz * (TableSpec.HALF_LENGTH - 0.24)),
				Color("#1B212C"),
				0.50
			))
		parent.add_child(_make_box(
			Vector3(0.04, 0.05, TableSpec.TABLE_LENGTH - 0.52),
			Vector3(sx * (TableSpec.HALF_WIDTH - 0.16), 0.22, 0.0),
			Color("#232A38"),
			0.50
		))
	parent.add_child(_make_box(Vector3(TableSpec.TABLE_WIDTH - 0.34, 0.05, 0.05), Vector3(0.0, 0.22, 0.0), Color("#232A38"), 0.50))

	var net_root: Node3D = Node3D.new()
	net_root.name = "NetVisualRoot"
	parent.add_child(net_root)

	var net_mat: StandardMaterial3D = StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.08, 0.10, 0.14, 0.65)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var net_mesh: MeshInstance3D = MeshInstance3D.new()
	var net_box: BoxMesh = BoxMesh.new()
	net_box.size = Vector3(TableSpec.NET_HALF_WIDTH * 2.0, TableSpec.NET_HEIGHT - 0.015, 0.006)
	net_mesh.mesh = net_box
	net_mesh.material_override = net_mat
	net_mesh.position = Vector3(0.0, TableSpec.TABLE_HEIGHT + (TableSpec.NET_HEIGHT - 0.015) * 0.5, 0.0)
	net_root.add_child(net_mesh)

	net_root.add_child(_make_box(
		Vector3(TableSpec.NET_HALF_WIDTH * 2.0, 0.015, 0.010),
		Vector3(0.0, TableSpec.NET_TOP_Y - 0.0075, 0.0),
		Color("#F5F7FA"),
		0.40
	))

	for sx: float in [-1.0, 1.0]:
		parent.add_child(_make_box(
			Vector3(0.025, TableSpec.NET_HEIGHT + 0.02, 0.025),
			Vector3(sx * TableSpec.NET_HALF_WIDTH, TableSpec.TABLE_HEIGHT + TableSpec.NET_HEIGHT * 0.5, 0.0),
			Color("#3A4252"),
			0.45
		))

	var barrier_col: Color = Color("#142238")
	var trim_col: Color = Color("#D63C42")
	var stripe_col: Color = Color("#E8EEF7")
	for sx: float in [-1.0, 1.0]:
		parent.add_child(_make_box(Vector3(0.08, 0.72, 7.6), Vector3(sx * 3.25, 0.36, 0.0), barrier_col, 0.65))
		parent.add_child(_make_box(Vector3(0.09, 0.05, 7.6), Vector3(sx * 3.25, 0.73, 0.0), trim_col, 0.50))
		parent.add_child(_make_box(Vector3(0.085, 0.04, 6.8), Vector3(sx * 3.25, 0.38, 0.0), stripe_col, 0.55))
	for sz: float in [-1.0, 1.0]:
		parent.add_child(_make_box(Vector3(6.58, 0.72, 0.08), Vector3(0.0, 0.36, sz * 3.84), barrier_col, 0.65))
		parent.add_child(_make_box(Vector3(6.58, 0.05, 0.09), Vector3(0.0, 0.73, sz * 3.84), trim_col, 0.50))
		parent.add_child(_make_box(Vector3(5.80, 0.04, 0.085), Vector3(0.0, 0.38, sz * 3.84), stripe_col, 0.55))

	var truss_mat: StandardMaterial3D = StandardMaterial3D.new()
	truss_mat.albedo_color = Color("#161B24")
	var lamp_mat: StandardMaterial3D = StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color("#F3F7FF")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("#EBF3FF") * 1.6
	for sx: float in [-0.85, 0.85]:
		var fixture: MeshInstance3D = MeshInstance3D.new()
		var fmesh: BoxMesh = BoxMesh.new()
		fmesh.size = Vector3(0.28, 0.06, 2.80)
		fixture.mesh = fmesh
		fixture.position = Vector3(sx, 3.65, 0.0)
		fixture.material_override = truss_mat
		parent.add_child(fixture)

		var panel: MeshInstance3D = MeshInstance3D.new()
		var pmesh: BoxMesh = BoxMesh.new()
		pmesh.size = Vector3(0.22, 0.02, 2.65)
		panel.mesh = pmesh
		panel.position = Vector3(sx, 3.61, 0.0)
		panel.material_override = lamp_mat
		parent.add_child(panel)

	return net_root


static func _make_box(
	size: Vector3,
	pos: Vector3,
	color: Color,
	roughness: float = 0.6,
	transparent: bool = false
) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = mat
	node.position = pos
	return node
