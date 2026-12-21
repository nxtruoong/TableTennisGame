class_name StepResult
extends RefCounted

var state: BallState = null
var events: Array[CollisionEvent] = []


func _init(p_state: BallState = null, p_events: Array[CollisionEvent] = []) -> void:
	state = p_state
	events = p_events
