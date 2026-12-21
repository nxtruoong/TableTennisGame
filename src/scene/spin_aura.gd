class_name SpinAura
extends RefCounted

const COLOR_TOPSPIN: Color = Color("#FF6B1A")
const COLOR_BACKSPIN: Color = Color("#00D4FF")
const COLOR_LEFT_SIDESPIN: Color = Color("#E040FB")
const COLOR_RIGHT_SIDESPIN: Color = Color("#64DD17")
const COLOR_NEUTRAL: Color = Color("#E8EEF5")


static func color_for_spin(spin: Vector3, dir_z: float) -> Color:
	var topspin: float = TableSpec.topspin_along_travel(spin, dir_z)
	var sidespin_right: float = -spin.y
	var top_w: float = absf(topspin)
	var side_w: float = absf(sidespin_right)
	var total: float = top_w + side_w
	if total < 25.0:
		return COLOR_NEUTRAL

	var pitch_color: Color = COLOR_TOPSPIN if topspin >= 0.0 else COLOR_BACKSPIN
	var yaw_color: Color = COLOR_RIGHT_SIDESPIN if sidespin_right >= 0.0 else COLOR_LEFT_SIDESPIN
	var blended: Color = (pitch_color * top_w + yaw_color * side_w) / total
	var intensity: float = clampf(total / 220.0, 0.25, 1.0)
	return COLOR_NEUTRAL.lerp(blended, intensity)


static func spin_intensity(spin: Vector3) -> float:
	return clampf(spin.length() / 280.0, 0.0, 1.0)
