class_name CollisionEvent
extends RefCounted

var contact_type: TableSpec.ContactType = TableSpec.ContactType.NONE
var side: TableSpec.CourtSide = TableSpec.CourtSide.NONE
var position: Vector3 = Vector3.ZERO
var time_fraction: float = 0.0
var table_velocity_in: Vector3 = Vector3.ZERO
var table_spin_in: Vector3 = Vector3.ZERO
var table_velocity_out: Vector3 = Vector3.ZERO


func _init(
	p_contact_type: TableSpec.ContactType = TableSpec.ContactType.NONE,
	p_side: TableSpec.CourtSide = TableSpec.CourtSide.NONE,
	p_position: Vector3 = Vector3.ZERO,
	p_time_fraction: float = 0.0
) -> void:
	contact_type = p_contact_type
	side = p_side
	position = p_position
	time_fraction = p_time_fraction
