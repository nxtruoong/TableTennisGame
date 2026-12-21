class_name BallState
extends RefCounted

var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var spin: Vector3 = Vector3.ZERO
var bounces_player_side: int = 0
var bounces_opponent_side: int = 0
var last_hit_by: TableSpec.CourtSide = TableSpec.CourtSide.NONE
var touched_net: bool = false
var is_serve: bool = false
var is_live: bool = true


func duplicate_state() -> BallState:
	var copy: BallState = BallState.new()
	copy.position = position
	copy.velocity = velocity
	copy.spin = spin
	copy.bounces_player_side = bounces_player_side
	copy.bounces_opponent_side = bounces_opponent_side
	copy.last_hit_by = last_hit_by
	copy.touched_net = touched_net
	copy.is_serve = is_serve
	copy.is_live = is_live
	return copy
