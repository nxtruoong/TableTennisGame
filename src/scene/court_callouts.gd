class_name CourtCallouts
extends Node3D

const _POOL_SIZE: int = 8
const _LIFETIME: float = 0.95

var _initialized: bool = false
var _slots: Array[Dictionary] = []
var _cursor: int = 0
var _enabled: bool = true


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	for _i: int in range(_POOL_SIZE):
		var lbl: Label3D = Label3D.new()
		lbl.visible = false
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 34
		lbl.outline_size = 6
		lbl.outline_modulate = Color(0.05, 0.07, 0.12, 0.92)
		lbl.pixel_size = 0.0032
		add_child(lbl)
		_slots.append({
			"label": lbl,
			"age": _LIFETIME,
			"start_pos": Vector3.ZERO,
			"color": Color.WHITE,
			"rise": 0.34,
		})


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled:
		for slot: Dictionary in _slots:
			(slot["label"] as Label3D).visible = false
			slot["age"] = _LIFETIME


func spawn(text: String, world_pos: Vector3, color: Color, scale_mult: float = 1.0) -> void:
	_ensure_initialized()
	if not _enabled or text.is_empty():
		return
	var slot: Dictionary = _slots[_cursor]
	_cursor = (_cursor + 1) % _slots.size()

	var lbl: Label3D = slot["label"] as Label3D
	lbl.text = text
	lbl.position = world_pos + Vector3(0.0, 0.18, 0.0)
	lbl.scale = Vector3.ONE * clampf(scale_mult, 0.75, 1.5)
	lbl.modulate = color
	lbl.visible = true
	slot["age"] = 0.0
	slot["start_pos"] = lbl.position
	slot["color"] = color
	slot["rise"] = 0.34 * clampf(scale_mult, 0.8, 1.3)


func step_callouts(dt: float) -> void:
	_ensure_initialized()
	for slot: Dictionary in _slots:
		var age: float = float(slot["age"])
		if age >= _LIFETIME:
			continue
		age += dt
		slot["age"] = age
		var lbl: Label3D = slot["label"] as Label3D
		if age >= _LIFETIME:
			lbl.visible = false
			continue
		var u: float = clampf(age / _LIFETIME, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - u) * (1.0 - u)
		var base_pos: Vector3 = slot["start_pos"] as Vector3
		lbl.position = base_pos + Vector3(0.0, float(slot["rise"]) * ease_out, 0.0)
		var col: Color = slot["color"] as Color
		var alpha: float = 1.0 if u < 0.55 else clampf(1.0 - (u - 0.55) / 0.45, 0.0, 1.0)
		lbl.modulate = Color(col.r, col.g, col.b, alpha)
