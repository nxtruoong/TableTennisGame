class_name RallyStats
extends RefCounted

var total_player_hits: int = 0
var sweet_spot_hits: int = 0
var off_balance_hits: int = 0
var ai_stumbles_forced: int = 0
var max_speed_ms: float = 0.0
var max_spin_rads: float = 0.0
var longest_rally_hits: int = 0
var aces: int = 0
var edge_balls: int = 0
var net_cords: int = 0


func reset() -> void:
	total_player_hits = 0
	sweet_spot_hits = 0
	off_balance_hits = 0
	ai_stumbles_forced = 0
	max_speed_ms = 0.0
	max_spin_rads = 0.0
	longest_rally_hits = 0
	aces = 0
	edge_balls = 0
	net_cords = 0


func record_shot(striker: TableSpec.CourtSide, res: ShotResult, rally_hits: int) -> void:
	max_speed_ms = maxf(max_speed_ms, res.launch_velocity.length())
	max_spin_rads = maxf(max_spin_rads, res.launch_spin.length())
	longest_rally_hits = maxi(longest_rally_hits, rally_hits)
	if striker == TableSpec.CourtSide.PLAYER:
		total_player_hits += 1
		if res.quality == TableSpec.ShotQuality.SWEET_SPOT:
			sweet_spot_hits += 1
		elif res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP:
			off_balance_hits += 1
	elif striker == TableSpec.CourtSide.OPPONENT and res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP:
		ai_stumbles_forced += 1


func record_event(ev: CollisionEvent) -> void:
	if ev.contact_type == TableSpec.ContactType.TABLE_EDGE:
		edge_balls += 1
	elif ev.contact_type == TableSpec.ContactType.NET_CORD:
		net_cords += 1


func sweet_spot_percent() -> float:
	if total_player_hits <= 0:
		return 0.0
	return (float(sweet_spot_hits) / float(total_player_hits)) * 100.0


func max_speed_kmh() -> float:
	return max_speed_ms * 3.6


func max_spin_rps() -> float:
	return max_spin_rads / TAU
