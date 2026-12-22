class_name RacketContact
extends RefCounted


class Outcome extends RefCounted:
	var velocity: Vector3 = Vector3.ZERO
	var spin: Vector3 = Vector3.ZERO
	var did_contact: bool = false
	var normal_impact_speed: float = 0.0

	func _init(
		p_velocity: Vector3 = Vector3.ZERO,
		p_spin: Vector3 = Vector3.ZERO,
		p_did_contact: bool = false,
		p_normal_impact_speed: float = 0.0
	) -> void:
		velocity = p_velocity
		spin = p_spin
		did_contact = p_did_contact
		normal_impact_speed = p_normal_impact_speed


static func resolve(incoming_velocity: Vector3, incoming_spin: Vector3, strike: RacketStrike) -> Outcome:
	var normal: Vector3 = (
		strike.face_normal.normalized()
		if strike.face_normal.length_squared() > 1e-8
		else Vector3(0.0, 0.0, -1.0)
	)
	var v_rel: Vector3 = incoming_velocity - strike.racket_velocity
	var v_n: float = v_rel.dot(normal)
	if v_n >= 0.0:
		return Outcome.new(incoming_velocity, incoming_spin, false, 0.0)

	var post_rel: Array[Vector3] = BallPhysics.apply_surface_impulse(
		v_rel,
		incoming_spin,
		normal,
		strike.restitution,
		strike.friction,
		strike.tangential_restitution,
		strike.restitution_speed_drop,
		0.56,
		0.0,
		false
	)
	return Outcome.new(post_rel[0] + strike.racket_velocity, post_rel[1], true, -v_n)
