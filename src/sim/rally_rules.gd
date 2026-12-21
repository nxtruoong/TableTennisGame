class_name RallyRules
extends RefCounted

const WIN_SCORE: int = 11
const DEUCE_THRESHOLD: int = 10
const FOCUS_DRAIN_PER_SEC: float = 0.28
const FOCUS_GAIN_SWEET: float = 0.22
const FOCUS_GAIN_CLEAN: float = 0.11
const FOCUS_GAIN_OTHER: float = 0.04
const OUT_OF_PLAY_DROP_Y: float = TableSpec.TABLE_HEIGHT - 0.18
const OUT_OF_COURT_X: float = 2.35
const OUT_OF_COURT_Z: float = 3.45
const SETTLED_BALL_SPEED: float = 0.15


static func begin_rally(state: RallyState) -> RallyState:
	var next: RallyState = state.duplicate_state()
	if next.phase == RallyState.Phase.MATCH_OVER:
		return next
	next.phase = RallyState.Phase.IN_RALLY
	next.rally_hits = 1
	next.last_point_reason = ""
	return next


static func on_shot_hit(state: RallyState, striker: TableSpec.CourtSide, quality: TableSpec.ShotQuality) -> RallyState:
	var next: RallyState = state.duplicate_state()
	next.rally_hits += 1
	if striker == TableSpec.CourtSide.PLAYER:
		match quality:
			TableSpec.ShotQuality.SWEET_SPOT:
				next.focus_meter = minf(1.0, next.focus_meter + FOCUS_GAIN_SWEET)
			TableSpec.ShotQuality.CLEAN:
				next.focus_meter = minf(1.0, next.focus_meter + FOCUS_GAIN_CLEAN)
			_:
				next.focus_meter = minf(1.0, next.focus_meter + FOCUS_GAIN_OTHER)
	return next


static func step_focus(state: RallyState, focus_active: bool, dt: float) -> RallyState:
	var next: RallyState = state.duplicate_state()
	if focus_active and dt > 0.0:
		next.focus_meter = maxf(0.0, next.focus_meter - FOCUS_DRAIN_PER_SEC * dt)
	return next


static func evaluate_ball_events(state: RallyState, ball: BallState, events: Array[CollisionEvent]) -> RallyState:
	if state.phase != RallyState.Phase.IN_RALLY:
		return state.duplicate_state()

	var striker: TableSpec.CourtSide = ball.last_hit_by
	var receiver: TableSpec.CourtSide = _other_side(striker)
	var striker_bounces: int = (
		ball.bounces_player_side
		if striker == TableSpec.CourtSide.PLAYER
		else ball.bounces_opponent_side
	)
	var receiver_bounces: int = (
		ball.bounces_opponent_side
		if receiver == TableSpec.CourtSide.OPPONENT
		else ball.bounces_player_side
	)

	for ev: CollisionEvent in events:
		if ev.contact_type == TableSpec.ContactType.TABLE_SURFACE or ev.contact_type == TableSpec.ContactType.TABLE_EDGE:
			if ball.is_serve and state.rally_hits == 1:
				if ev.side == striker:
					if striker_bounces >= 2:
						return _award_point(state, receiver, "Serve fault: double bounce own side")
				elif ev.side == receiver:
					if striker_bounces == 0:
						return _award_point(state, receiver, "Serve fault: missed own side")
					if ball.touched_net and receiver_bounces == 1:
						return _call_let_serve(state)
					if receiver_bounces >= 2:
						return _award_point(state, striker, "Ace serve (double bounce)")
			else:
				if ev.side == striker:
					if receiver_bounces >= 1:
						return _award_point(state, striker, "Ghost spin back over net")
					return _award_point(state, receiver, "Hit own side")
				if ev.side == receiver and receiver_bounces >= 2:
					return _award_point(state, striker, "Double bounce winner")

		elif ev.contact_type == TableSpec.ContactType.FLOOR:
			return _resolve_out_of_play(
				state,
				ball,
				striker,
				receiver,
				striker_bounces,
				receiver_bounces,
				"Serve fault: missed table",
				"Clean winner past receiver",
				"Shot missed table"
			)

	var dropped_below_table_outside: bool = (
		ball.position.y < OUT_OF_PLAY_DROP_Y
		and ball.velocity.y <= 0.0
		and not TableSpec.is_within_table_xz(ball.position.x, ball.position.z)
	)
	if dropped_below_table_outside:
		return _resolve_out_of_play(
			state,
			ball,
			striker,
			receiver,
			striker_bounces,
			receiver_bounces,
			"Serve fault: missed table",
			"Clean winner past receiver",
			"Shot missed table"
		)

	var past_court_bounds: bool = (
		absf(ball.position.x) > OUT_OF_COURT_X
		or absf(ball.position.z) > OUT_OF_COURT_Z
		or ball.position.length() > 5.2
	)
	if past_court_bounds:
		return _resolve_out_of_play(
			state,
			ball,
			striker,
			receiver,
			striker_bounces,
			receiver_bounces,
			"Serve fault: out long",
			"Clean winner past receiver",
			"Shot out long"
		)

	var settled_on_table: bool = (
		events.is_empty()
		and (striker_bounces + receiver_bounces) >= 1
		and not (ball.is_serve and state.rally_hits == 1 and receiver_bounces == 0 and striker_bounces < 2)
		and ball.position.y <= TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS + 0.015
		and ball.velocity.length() < SETTLED_BALL_SPEED
	)
	if settled_on_table:
		return _resolve_out_of_play(
			state,
			ball,
			striker,
			receiver,
			striker_bounces,
			receiver_bounces,
			"Serve fault: ball stopped",
			"Short spin winner",
			"Shot stopped on own side"
		)

	return state.duplicate_state()


static func prepare_next_point(state: RallyState) -> RallyState:
	var next: RallyState = state.duplicate_state()
	if next.phase == RallyState.Phase.MATCH_OVER:
		return next
	if next.phase == RallyState.Phase.GAME_OVER:
		next.player_score = 0
		next.opponent_score = 0
		next.game_first_server = _other_side(next.game_first_server)
		next.server = next.game_first_server
	next.phase = RallyState.Phase.WAITING_SERVE
	next.rally_hits = 0
	next.last_point_reason = ""
	return next


static func _resolve_out_of_play(
	state: RallyState,
	ball: BallState,
	striker: TableSpec.CourtSide,
	receiver: TableSpec.CourtSide,
	striker_bounces: int,
	receiver_bounces: int,
	serve_fault_reason: String,
	winner_reason: String,
	miss_reason: String
) -> RallyState:
	if ball.is_serve and state.rally_hits == 1:
		if striker_bounces == 1 and receiver_bounces >= 1:
			if ball.touched_net:
				return _call_let_serve(state)
			return _award_point(state, striker, "Ace serve past receiver")
		return _award_point(state, receiver, serve_fault_reason)
	if receiver_bounces >= 1:
		return _award_point(state, striker, winner_reason)
	return _award_point(state, receiver, miss_reason)


static func _call_let_serve(state: RallyState) -> RallyState:
	var next: RallyState = state.duplicate_state()
	next.phase = RallyState.Phase.LET_SERVE
	next.let_count += 1
	next.last_point_reason = "Let serve - replay"
	return next


static func _award_point(state: RallyState, point_winner: TableSpec.CourtSide, reason: String) -> RallyState:
	var next: RallyState = state.duplicate_state()
	if point_winner == TableSpec.CourtSide.PLAYER:
		next.player_score += 1
	elif point_winner == TableSpec.CourtSide.OPPONENT:
		next.opponent_score += 1
	next.last_point_winner = point_winner
	next.last_point_reason = reason

	var total_pts: int = next.player_score + next.opponent_score
	var in_deuce: bool = next.player_score >= DEUCE_THRESHOLD and next.opponent_score >= DEUCE_THRESHOLD
	if in_deuce:
		next.server = _other_side(next.server)
	elif total_pts % 2 == 0:
		next.server = _other_side(next.server)

	var lead: int = absf(next.player_score - next.opponent_score) as int
	if (next.player_score >= WIN_SCORE or next.opponent_score >= WIN_SCORE) and lead >= 2:
		var game_winner: TableSpec.CourtSide = TableSpec.CourtSide.PLAYER if next.player_score > next.opponent_score else TableSpec.CourtSide.OPPONENT
		if game_winner == TableSpec.CourtSide.PLAYER:
			next.player_games += 1
		else:
			next.opponent_games += 1
		if next.player_games >= next.games_to_win or next.opponent_games >= next.games_to_win:
			next.phase = RallyState.Phase.MATCH_OVER
			next.winner = game_winner
		else:
			next.phase = RallyState.Phase.GAME_OVER
			next.last_point_reason = "%s won Game (%d-%d)!" % [TableSpec.CourtSide.keys()[game_winner], next.player_score, next.opponent_score]
	else:
		next.phase = RallyState.Phase.POINT_OVER
	return next


static func _other_side(s: TableSpec.CourtSide) -> TableSpec.CourtSide:
	if s == TableSpec.CourtSide.PLAYER:
		return TableSpec.CourtSide.OPPONENT
	return TableSpec.CourtSide.PLAYER
