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


static func describe_shot_and_spin(
	req: ShotRequest,
	res: ShotResult,
	is_serve: bool = false
) -> Dictionary:
	var dir_z: float = -1.0 if req.striker == TableSpec.CourtSide.PLAYER else 1.0
	var shot_label: String = "DRIVE"
	if is_serve:
		if req.mode == TableSpec.ShotMode.PUSH:
			shot_label = "SERVE (SHORT)"
		elif req.stroke_distance >= 0.70:
			shot_label = "SERVE (FAST)"
		else:
			shot_label = "SERVE (PENDULUM)"
	else:
		match req.mode:
			TableSpec.ShotMode.FLAT_HIT:
				shot_label = "KILL SMASH" if (res != null and res.is_smash) else "FLAT HIT"
			TableSpec.ShotMode.CHOP:
				shot_label = "CHOP"
			TableSpec.ShotMode.PUSH:
				shot_label = "SHORT PUSH" if req.stroke_distance < 0.45 else "LONG PUSH"
			TableSpec.ShotMode.DRIVE:
				shot_label = "LOOP DRIVE" if (req.stroke_speed < 0.50 and req.topspin_input >= 0.55) else "DRIVE"

	var spin: Vector3 = res.launch_spin if res != null else TableSpec.spin_for_travel_direction(
		req.topspin_input * 260.0,
		req.sidespin_input * 260.0,
		dir_z
	)
	var top: float = TableSpec.topspin_along_travel(spin, dir_z)
	var side: float = TableSpec.sidespin_right_rate(spin)
	var has_top: bool = absf(top) >= 60.0
	var has_side: bool = absf(side) >= 60.0

	var spin_label: String = "NO SPIN / FLAT"
	if has_top and has_side:
		var top_short: String = "TOP" if top > 0.0 else "BACK"
		var side_part: String = "RIGHT SIDE" if side > 0.0 else "LEFT SIDE"
		spin_label = "%s + %s" % [top_short, side_part]
	elif has_top:
		if top >= 260.0:
			spin_label = "HEAVY TOPSPIN"
		elif top > 0.0:
			spin_label = "TOPSPIN"
		elif top <= -260.0:
			spin_label = "HEAVY BACKSPIN"
		else:
			spin_label = "BACKSPIN"
	elif has_side:
		spin_label = "RIGHT SIDE" if side > 0.0 else "LEFT SIDE"

	return {
		"shot_label": shot_label,
		"spin_label": spin_label,
		"callout": "%s | %s" % [shot_label, spin_label],
		"color": color_for_spin(spin, dir_z),
	}
