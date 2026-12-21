class_name RallyState
extends RefCounted

enum Phase {
	WAITING_SERVE,
	IN_RALLY,
	LET_SERVE,
	POINT_OVER,
	GAME_OVER,
	MATCH_OVER,
}

var phase: Phase = Phase.WAITING_SERVE
var player_score: int = 0
var opponent_score: int = 0
var player_games: int = 0
var opponent_games: int = 0
var games_to_win: int = 1
var game_first_server: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER
var server: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER
var winner: TableSpec.CourtSide = TableSpec.CourtSide.NONE
var last_point_winner: TableSpec.CourtSide = TableSpec.CourtSide.NONE
var last_point_reason: String = ""
var rally_hits: int = 0
var let_count: int = 0
var focus_meter: float = 0.50


func duplicate_state() -> RallyState:
	var copy: RallyState = RallyState.new()
	copy.phase = phase
	copy.player_score = player_score
	copy.opponent_score = opponent_score
	copy.player_games = player_games
	copy.opponent_games = opponent_games
	copy.games_to_win = games_to_win
	copy.game_first_server = game_first_server
	copy.server = server
	copy.winner = winner
	copy.last_point_winner = last_point_winner
	copy.last_point_reason = last_point_reason
	copy.rally_hits = rally_hits
	copy.let_count = let_count
	copy.focus_meter = focus_meter
	return copy
