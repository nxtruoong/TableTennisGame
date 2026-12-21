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
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.04, 0.06, 0.10, 0.96)
		lbl.pixel_size = 0.0032
		add_child(lbl)
		_slots.append({
			"label": lbl,
			"age": _LIFETIME,
			"lifetime": _LIFETIME,
			"start_pos": Vector3.ZERO,
			"color": Color.WHITE,
			"rise": 0.34,
			"tag": &"",
		})


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled:
		for slot: Dictionary in _slots:
			(slot["label"] as Label3D).visible = false
			slot["age"] = float(slot["lifetime"])


func spawn(
	text: String,
	world_pos: Vector3,
	color: Color,
	scale_mult: float = 1.0,
	lifetime: float = _LIFETIME,
	rise_override: float = -1.0,
	replace_tag: StringName = &""
) -> void:
	_ensure_initialized()
	if not _enabled or text.is_empty():
		return
	var slot: Dictionary = {}
	if replace_tag != &"":
		for existing: Dictionary in _slots:
			if existing["tag"] == replace_tag and float(existing["age"]) < float(existing["lifetime"]):
				slot = existing
				break
	if slot.is_empty():
		slot = _slots[_cursor]
		_cursor = (_cursor + 1) % _slots.size()

	var clamped_scale: float = clampf(scale_mult, 0.75, 1.85)
	var eff_life: float = maxf(lifetime, 0.25)
	var lbl: Label3D = slot["label"] as Label3D
	lbl.text = text
	lbl.position = world_pos + Vector3(0.0, 0.14, 0.0)
	lbl.scale = Vector3.ONE * clamped_scale
	lbl.modulate = color
	lbl.visible = true
	slot["age"] = 0.0
	slot["lifetime"] = eff_life
	slot["start_pos"] = lbl.position
	slot["color"] = color
	slot["rise"] = rise_override if rise_override >= 0.0 else 0.34 * clampf(scale_mult, 0.8, 1.3)
	slot["tag"] = replace_tag


func step_callouts(dt: float) -> void:
	_ensure_initialized()
	for slot: Dictionary in _slots:
		var life: float = maxf(float(slot["lifetime"]), 0.01)
		var age: float = float(slot["age"])
		if age >= life:
			continue
		age += dt
		slot["age"] = age
		var lbl: Label3D = slot["label"] as Label3D
		if age >= life:
			lbl.visible = false
			continue
		var u: float = clampf(age / life, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - u) * (1.0 - u)
		var base_pos: Vector3 = slot["start_pos"] as Vector3
		lbl.position = base_pos + Vector3(0.0, float(slot["rise"]) * ease_out, 0.0)
		var col: Color = slot["color"] as Color
		var alpha: float = 1.0 if u < 0.55 else clampf(1.0 - (u - 0.55) / 0.45, 0.0, 1.0)
		lbl.modulate = Color(col.r, col.g, col.b, alpha)
