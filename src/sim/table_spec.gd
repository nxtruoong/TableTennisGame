class_name TableSpec
extends RefCounted

const TABLE_LENGTH: float = 2.74
const HALF_LENGTH: float = 1.37
const TABLE_WIDTH: float = 1.525
const HALF_WIDTH: float = 0.7625
const TABLE_HEIGHT: float = 0.76

const NET_HEIGHT: float = 0.1525
const NET_TOP_Y: float = 0.9125
const NET_HALF_WIDTH: float = 0.915
const NET_CORD_RADIUS: float = 0.012

const BALL_RADIUS: float = 0.02
const BALL_MASS: float = 0.0027

const GRAVITY: float = 9.81
const AIR_DENSITY: float = 1.225
const DRAG_COEFF_BASE: float = 0.46
const DRAG_COEFF_SPIN_GAIN: float = 0.10
const DRAG_COEFF_SPIN_HALF_SP: float = 0.50
const LIFT_COEFF_MAX: float = 0.45
const SPIN_TORQUE_COEFF: float = 0.08
const SPIN_SELF_SPEED_FACTOR: float = 0.40

const TABLE_RESTITUTION: float = 0.87
const TABLE_RESTITUTION_SPEED_DROP: float = 0.006
const TABLE_FRICTION: float = 0.36
const TABLE_TANGENTIAL_RESTITUTION: float = 0.14
const EDGE_BAND: float = 0.025
const NET_CORD_RESTITUTION: float = 0.45
const NET_MESH_DAMPING: float = 0.15
const FLOOR_RESTITUTION: float = 0.65

const FIXED_DT: float = 1.0 / 240.0

enum CourtSide {
	NONE,
	PLAYER,
	OPPONENT,
}

enum ContactType {
	NONE,
	TABLE_SURFACE,
	TABLE_EDGE,
	NET_CORD,
	NET_MESH,
	FLOOR,
}

enum ShotMode {
	DRIVE,
	CHOP,
	PUSH,
	FLAT_HIT,
}

enum Stance {
	FOREHAND,
	BACKHAND,
	PUSH,
}

enum ShotQuality {
	SWEET_SPOT,
	CLEAN,
	EARLY,
	LATE,
	OFF_BALANCE_POPUP,
	SPIN_MISMATCH,
}


static func side_for_z(z: float) -> CourtSide:
	if z > 0.0:
		return CourtSide.PLAYER
	if z < 0.0:
		return CourtSide.OPPONENT
	return CourtSide.NONE


static func is_within_table_xz(x: float, z: float) -> bool:
	return absf(x) <= HALF_WIDTH and absf(z) <= HALF_LENGTH


static func is_on_table_edge(x: float, z: float) -> bool:
	var ax: float = absf(x)
	var az: float = absf(z)
	if ax > HALF_WIDTH + BALL_RADIUS or az > HALF_LENGTH + BALL_RADIUS:
		return false
	return ax >= HALF_WIDTH - EDGE_BAND or az >= HALF_LENGTH - EDGE_BAND


static func spin_for_travel_direction(
	topspin_rads: float,
	sidespin_right_rads: float,
	dir_z: float,
	corkscrew_right_rads: float = 0.0
) -> Vector3:
	return Vector3(dir_z * topspin_rads, -sidespin_right_rads, -corkscrew_right_rads)


static func topspin_along_travel(spin: Vector3, dir_z: float) -> float:
	return dir_z * spin.x


static func sidespin_right_rate(spin: Vector3) -> float:
	return -spin.y


static func corkscrew_right_rate(spin: Vector3) -> float:
	return -spin.z
