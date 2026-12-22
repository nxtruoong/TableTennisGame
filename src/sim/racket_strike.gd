class_name RacketStrike
extends RefCounted

var face_normal: Vector3 = Vector3(0.0, 0.0, -1.0)
var racket_velocity: Vector3 = Vector3.ZERO
var contact_point: Vector3 = Vector3.ZERO
var restitution: float = 0.84
var restitution_speed_drop: float = 0.0045
var friction: float = 1.05
var tangential_restitution: float = 0.38


static func from_rubber(
	normal: Vector3,
	velocity: Vector3,
	point: Vector3,
	rubber: RubberProfile = null,
	restitution_bonus: float = 0.0,
	tangential_bonus: float = 0.0
) -> RacketStrike:
	var rub: RubberProfile = rubber if rubber != null else RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)
	var s: RacketStrike = RacketStrike.new()
	s.face_normal = normal.normalized() if normal.length_squared() > 1e-8 else Vector3(0.0, 0.0, -1.0)
	s.racket_velocity = velocity
	s.contact_point = point
	s.restitution = clampf(rub.restitution + restitution_bonus, 0.55, 0.94)
	s.restitution_speed_drop = rub.restitution_speed_drop
	s.friction = rub.friction
	s.tangential_restitution = clampf(rub.tangential_restitution + tangential_bonus, 0.0, 0.70)
	return s
