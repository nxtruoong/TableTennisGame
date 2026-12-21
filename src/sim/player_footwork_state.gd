class_name PlayerFootworkState
extends RefCounted

enum Tier {
	IDLE,
	NORMAL_STEP,
	SIDESTEP,
	DIVE,
	RECOVERY,
	STUMBLE,
}

var side: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER
var stance: TableSpec.Stance = TableSpec.Stance.FOREHAND
var position_xz: Vector2 = Vector2(0.18, 1.72)
var velocity_xz: Vector2 = Vector2.ZERO
var facing_yaw_rad: float = 0.0
var tier: Tier = Tier.IDLE
var tier_timer: float = 0.0
var sidestep_cooldown: float = 0.0
var dive_cooldown: float = 0.0
var balance: float = 1.0
var sidestep_tilt_timer: float = 0.0
var sidestep_tilt_dir: float = 0.0
var burst_dir_xz: Vector2 = Vector2.ZERO
var body_lean_deg: Vector2 = Vector2.ZERO
var recommended_action: StringName = &"idle_ready"
var last_reach_ratio: float = 0.0
var wrong_footed_timer: float = 0.0
var stamina: float = 1.0
var split_step_timer: float = 0.0
var foot_plant_hop_y: float = 0.0


func duplicate_state() -> PlayerFootworkState:
	var copy: PlayerFootworkState = PlayerFootworkState.new()
	copy.side = side
	copy.stance = stance
	copy.position_xz = position_xz
	copy.velocity_xz = velocity_xz
	copy.facing_yaw_rad = facing_yaw_rad
	copy.tier = tier
	copy.tier_timer = tier_timer
	copy.sidestep_cooldown = sidestep_cooldown
	copy.dive_cooldown = dive_cooldown
	copy.balance = balance
	copy.sidestep_tilt_timer = sidestep_tilt_timer
	copy.sidestep_tilt_dir = sidestep_tilt_dir
	copy.burst_dir_xz = burst_dir_xz
	copy.body_lean_deg = body_lean_deg
	copy.recommended_action = recommended_action
	copy.last_reach_ratio = last_reach_ratio
	copy.wrong_footed_timer = wrong_footed_timer
	copy.stamina = stamina
	copy.split_step_timer = split_step_timer
	copy.foot_plant_hop_y = foot_plant_hop_y
	return copy
