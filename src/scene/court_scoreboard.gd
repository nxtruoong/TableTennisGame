class_name CourtScoreboard
extends Node3D

var _built: bool = false
var _header_label: Label3D = null
var _score_label: Label3D = null
var _status_label: Label3D = null
var _serve_dot_player: MeshInstance3D = null
var _serve_dot_ai: MeshInstance3D = null
var _dot_on_mat: StandardMaterial3D = null
var _dot_off_mat: StandardMaterial3D = null


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var stand_mat: StandardMaterial3D = StandardMaterial3D.new()
	stand_mat.albedo_color = Color("#181D27")
	stand_mat.roughness = 0.55

	var desk: MeshInstance3D = MeshInstance3D.new()
	var desk_mesh: BoxMesh = BoxMesh.new()
	desk_mesh.size = Vector3(0.68, 0.72, 0.36)
	desk.mesh = desk_mesh
	desk.position = Vector3(0.0, 0.36, 0.0)
	desk.material_override = stand_mat
	add_child(desk)

	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_color = Color("#0C1018")
	board_mat.roughness = 0.35

	var board: MeshInstance3D = MeshInstance3D.new()
	var board_mesh: BoxMesh = BoxMesh.new()
	board_mesh.size = Vector3(1.04, 0.48, 0.06)
	board.mesh = board_mesh
	board.position = Vector3(0.0, 0.96, 0.0)
	board.material_override = board_mat
	add_child(board)

	var trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#2C8CFF")
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#2C8CFF") * 0.6
	var trim: MeshInstance3D = MeshInstance3D.new()
	var trim_mesh: BoxMesh = BoxMesh.new()
	trim_mesh.size = Vector3(1.06, 0.025, 0.07)
	trim.mesh = trim_mesh
	trim.position = Vector3(0.0, 1.20, 0.0)
	trim.material_override = trim_mat
	add_child(trim)

	_header_label = Label3D.new()
	_header_label.text = "PLAYER  VS  AI"
	_header_label.font_size = 22
	_header_label.pixel_size = 0.0020
	_header_label.modulate = Color("#B8C9E8")
	_header_label.position = Vector3(0.0, 1.12, 0.036)
	_header_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(_header_label)

	_score_label = Label3D.new()
	_score_label.text = "0  -  0"
	_score_label.font_size = 44
	_score_label.pixel_size = 0.0024
	_score_label.modulate = Color("#FFFFFF")
	_score_label.position = Vector3(0.0, 0.96, 0.036)
	add_child(_score_label)

	_status_label = Label3D.new()
	_status_label.text = "SHOWCASE"
	_status_label.font_size = 20
	_status_label.pixel_size = 0.0019
	_status_label.modulate = Color("#FFD54F")
	_status_label.position = Vector3(0.0, 0.80, 0.036)
	add_child(_status_label)

	_dot_on_mat = StandardMaterial3D.new()
	_dot_on_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_on_mat.albedo_color = Color("#FFD54F")
	_dot_on_mat.emission_enabled = true
	_dot_on_mat.emission = Color("#FFD54F") * 1.4

	_dot_off_mat = StandardMaterial3D.new()
	_dot_off_mat.albedo_color = Color("#2B3240")

	var dot_mesh: SphereMesh = SphereMesh.new()
	dot_mesh.radius = 0.020
	dot_mesh.height = 0.040

	_serve_dot_player = MeshInstance3D.new()
	_serve_dot_player.mesh = dot_mesh
	_serve_dot_player.position = Vector3(-0.43, 0.96, 0.036)
	_serve_dot_player.material_override = _dot_on_mat
	add_child(_serve_dot_player)

	_serve_dot_ai = MeshInstance3D.new()
	_serve_dot_ai.mesh = dot_mesh
	_serve_dot_ai.position = Vector3(0.43, 0.96, 0.036)
	_serve_dot_ai.material_override = _dot_off_mat
	add_child(_serve_dot_ai)


func sync_match(rally: RallyState, ai_style_name: String, mode_label: String, is_match: bool) -> void:
	_ensure_built()
	if not is_match:
		_header_label.text = mode_label.to_upper()
		_score_label.text = "LIVE"
		_status_label.text = ai_style_name.to_upper()
		_serve_dot_player.material_override = _dot_off_mat
		_serve_dot_ai.material_override = _dot_off_mat
		return

	var short_ai: String = ai_style_name.split(" ")[0].to_upper()
	_header_label.text = "PLAYER  vs  %s" % short_ai
	if rally.games_to_win > 1:
		_score_label.text = "[%d] %d - %d [%d]" % [rally.player_games, rally.player_score, rally.opponent_score, rally.opponent_games]
	else:
		_score_label.text = "%d  -  %d" % [rally.player_score, rally.opponent_score]
	_serve_dot_player.material_override = _dot_on_mat if rally.server == TableSpec.CourtSide.PLAYER else _dot_off_mat
	_serve_dot_ai.material_override = _dot_on_mat if rally.server == TableSpec.CourtSide.OPPONENT else _dot_off_mat

	if rally.phase == RallyState.Phase.MATCH_OVER:
		_status_label.text = "WINNER: %s" % TableSpec.CourtSide.keys()[rally.winner]
		_status_label.modulate = Color("#4CE890")
	elif rally.phase == RallyState.Phase.GAME_OVER:
		_status_label.text = "GAME SET (%d-%d)" % [rally.player_games, rally.opponent_games]
		_status_label.modulate = Color("#4CE890")
	elif rally.phase == RallyState.Phase.LET_SERVE:
		_status_label.text = "LET SERVE"
		_status_label.modulate = Color("#FFD54F")
	elif rally.phase == RallyState.Phase.POINT_OVER:
		var p_won: bool = rally.last_point_winner == TableSpec.CourtSide.PLAYER
		_status_label.text = "PLAYER POINT!" if p_won else "AI POINT!"
		_status_label.modulate = Color("#4CE890") if p_won else Color("#FF6E5C")
	elif rally.phase == RallyState.Phase.WAITING_SERVE:
		var serve_str: String = "YOUR SERVE" if rally.server == TableSpec.CourtSide.PLAYER else "AI SERVING"
		if rally.player_score >= 10 and rally.opponent_score >= 10:
			_status_label.text = "DEUCE | %s" % serve_str
			_status_label.modulate = Color("#FF6E5C")
		else:
			_status_label.text = serve_str
			_status_label.modulate = Color("#FFD54F") if rally.server == TableSpec.CourtSide.PLAYER else Color("#66E0FF")
	elif rally.player_score >= 10 and rally.opponent_score >= 10:
		_status_label.text = "DEUCE | HITS: %d" % rally.rally_hits
		_status_label.modulate = Color("#FF6E5C")
	else:
		_status_label.text = "RALLY HITS: %d" % rally.rally_hits
		_status_label.modulate = Color("#FFD54F")
