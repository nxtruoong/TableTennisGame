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
const DRAG_COEFF: float = 0.47
const MAGNUS_COEFF: float = 0.000016
const SPIN_DECAY_RATE: float = 0.35

const TABLE_RESTITUTION: float = 0.86
const TABLE_FRICTION: float = 0.32
const EDGE_BAND: float = 0.025
const NET_CORD_RESTITUTION: float = 0.45
const NET_MESH_DAMPING: float = 0.15
const FLOOR_RESTITUTION: float = 0.65

const FIXED_DT: float = 1.0 / 240.0

enum Side {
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

enum ShotQuality {
	SWEET_SPOT,
	CLEAN,
	EARLY,
	LATE,
	OFF_BALANCE_POPUP,
	SPIN_MISMATCH,
}


static func side_for_z(z: float) -> TableSpec.Side:
	if z > 0.0:
		return TableSpec.Side.PLAYER
	if z < 0.0:
		return TableSpec.Side.OPPONENT
	return TableSpec.Side.NONE


static func is_within_table_xz(x: float, z: float) -> bool:
	return absf(x) <= HALF_WIDTH and absf(z) <= HALF_LENGTH


static func is_on_table_edge(x: float, z: float) -> bool:
	var ax: float = absf(x)
	var az: float = absf(z)
	if ax > HALF_WIDTH + BALL_RADIUS or az > HALF_LENGTH + BALL_RADIUS:
		return false
	return ax >= HALF_WIDTH - EDGE_BAND or az >= HALF_LENGTH - EDGE_BAND


static func spin_for_travel_direction(topspin_rate: float, sidespin_right_rate: float, dir_z: float) -> Vector3:
	return Vector3(dir_z * topspin_rate, -sidespin_right_rate, 0.0)


static func topspin_along_travel(spin: Vector3, dir_z: float) -> float:
	return dir_z * spin.x
