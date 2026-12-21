class_name StrikeReachEval
extends RefCounted

var stance: TableSpec.Stance = TableSpec.Stance.FOREHAND
var reachable: bool = false
var in_sweet_spot: bool = false
var sidestep_tilted: bool = false
var is_backhand: bool = false
var reach_distance: float = 0.0
var comfort_radius: float = 0.80
var max_reach_radius: float = 1.24
var sweet_spot_center_xz: Vector2 = Vector2.ZERO
var strike_zone_center_xz: Vector2 = Vector2.ZERO
var strike_zone_radius_xz: Vector2 = Vector2(0.80, 0.80)
var sweet_spot_radius_xz: Vector2 = Vector2(0.28, 0.28)
var stretch_balance_cost: float = 0.0
var effective_balance: float = 1.0
var triggers_stumble: bool = false
