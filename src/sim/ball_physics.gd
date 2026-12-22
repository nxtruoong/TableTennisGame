class_name BallPhysics
extends RefCounted

const _BALL_AREA: float = PI * TableSpec.BALL_RADIUS * TableSpec.BALL_RADIUS
const _AERO_BASE_FACTOR: float = (0.5 * TableSpec.AIR_DENSITY * _BALL_AREA) / TableSpec.BALL_MASS
const _BALL_INERTIA: float = (2.0 / 3.0) * TableSpec.BALL_MASS * TableSpec.BALL_RADIUS * TableSpec.BALL_RADIUS
const _SPIN_TORQUE_FACTOR: float = (
	0.5 * TableSpec.AIR_DENSITY * _BALL_AREA * TableSpec.BALL_RADIUS * TableSpec.BALL_RADIUS * TableSpec.SPIN_TORQUE_COEFF
) / _BALL_INERTIA
const _HOLLOW_SPHERE_TANGENTIAL_MASS: float = (
	TableSpec.BALL_MASS / (1.0 + (TableSpec.BALL_MASS * TableSpec.BALL_RADIUS * TableSpec.BALL_RADIUS) / _BALL_INERTIA)
)
const _TABLE_PLANE_Y: float = TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS
const _FLOOR_PLANE_Y: float = TableSpec.BALL_RADIUS
const _NET_CORD_TOP_Y: float = TableSpec.NET_TOP_Y + TableSpec.BALL_RADIUS
const _NET_CORD_CENTER_Y: float = TableSpec.NET_TOP_Y - TableSpec.NET_CORD_RADIUS
const _NET_CORD_BOTTOM_Y: float = TableSpec.NET_TOP_Y - 2.0 * TableSpec.NET_CORD_RADIUS
const _MAX_SUB_COLLISIONS: int = 4
const _FLOOR_FRICTION: float = 0.25
const _FLOOR_REST_HEIGHT_EPS: float = 0.0005
const _FLOOR_REST_VERTICAL_SPEED_EPS: float = 0.05
const _FLOOR_ROLL_DAMP_RATE: float = 2.5
const _AIR_KINEMATIC_VISCOSITY := 1.5e-5
const _SLIP_FRICTION_GAIN: float = 0.38
const _SLIP_FRICTION_REF_SPEED: float = 15.0
const _TORSIONAL_SPIN_DAMP: float = 0.08
const _POS_EPS: float = 0.00005


static func step(
	state: BallState, dt: float = TableSpec.FIXED_DT, table_spin_impact: float = 1.0
) -> StepResult:
	var next_state: BallState = state.duplicate_state()
	var events: Array[CollisionEvent] = []
	if dt <= 0.0:
		return StepResult.new(next_state, events)

	var rem_dt: float = dt
	var elapsed_frac: float = 0.0

	for _iter: int in range(_MAX_SUB_COLLISIONS):
		if rem_dt <= 1e-7:
			break

		var p0: Vector3 = next_state.position
		var v0: Vector3 = next_state.velocity
		var w0: Vector3 = next_state.spin

		if _is_resting_on_floor(next_state):
			_step_floor_roll(next_state, rem_dt)
			break

		var integrated: Array[Vector3] = _integrate_rk4(p0, v0, w0, rem_dt)
		var p1: Vector3 = integrated[0]
		var v1: Vector3 = integrated[1]
		var w1: Vector3 = integrated[2]

		var best_t: float = 2.0
		var best_kind: TableSpec.ContactType = TableSpec.ContactType.NONE
		var best_pos: Vector3 = Vector3.ZERO

		var net_hit: Dictionary = _detect_net_hit(p0, p1)
		if net_hit["hit"]:
			var t_net: float = net_hit["t"]
			if t_net < best_t:
				best_t = t_net
				best_kind = net_hit["kind"]
				best_pos = net_hit["pos"]

		if p0.y >= _TABLE_PLANE_Y - 1e-6 and p1.y <= _TABLE_PLANE_Y and p1.y < p0.y:
			var t_table: float = clampf((p0.y - _TABLE_PLANE_Y) / (p0.y - p1.y), 0.0, 1.0)
			var table_pos: Vector3 = p0.lerp(p1, t_table)
			table_pos.y = _TABLE_PLANE_Y
			var in_table: bool = TableSpec.is_within_table_xz(table_pos.x, table_pos.z)
			var on_edge: bool = TableSpec.is_on_table_edge(table_pos.x, table_pos.z)
			if (in_table or on_edge) and t_table < best_t:
				best_t = t_table
				best_kind = TableSpec.ContactType.TABLE_EDGE if on_edge else TableSpec.ContactType.TABLE_SURFACE
				best_pos = table_pos

		if p0.y >= _FLOOR_PLANE_Y - 1e-6 and p1.y <= _FLOOR_PLANE_Y and p1.y < p0.y:
			var t_floor: float = clampf((p0.y - _FLOOR_PLANE_Y) / (p0.y - p1.y), 0.0, 1.0)
			if t_floor < best_t:
				best_t = t_floor
				best_kind = TableSpec.ContactType.FLOOR
				best_pos = p0.lerp(p1, t_floor)
				best_pos.y = _FLOOR_PLANE_Y

		if best_kind == TableSpec.ContactType.NONE:
			next_state.position = p1
			next_state.velocity = v1
			next_state.spin = w1
			break

		var hit_v: Vector3 = v0.lerp(v1, best_t)
		var hit_w: Vector3 = w0.lerp(w1, best_t)
		var event_frac: float = elapsed_frac + best_t * (rem_dt / dt)

		match best_kind:
			TableSpec.ContactType.NET_MESH:
				var approach_sign: float = 1.0 if p0.z > 0.0 else -1.0
				var net_side: TableSpec.CourtSide = TableSpec.side_for_z(p0.z)
				next_state.touched_net = true
				next_state.position = Vector3(best_pos.x, best_pos.y, approach_sign * 0.002)
				next_state.velocity = Vector3(
					hit_v.x * 0.45,
					minf(hit_v.y * 0.35, 0.2),
					-hit_v.z * TableSpec.NET_MESH_DAMPING
				)
				next_state.spin = hit_w * 0.4
				events.append(CollisionEvent.new(best_kind, net_side, best_pos, event_frac))

			TableSpec.ContactType.NET_CORD:
				var approach_sign: float = 1.0 if p0.z > 0.0 else -1.0
				var travel_dir_z: float = -approach_sign
				var net_side: TableSpec.CourtSide = TableSpec.side_for_z(p0.z)
				next_state.touched_net = true
				var cord_topspin: float = TableSpec.topspin_along_travel(hit_w, travel_dir_z)
				var cord_sidespin: float = TableSpec.sidespin_right_rate(hit_w)
				var spin_climb_shift: float = clampf(cord_topspin / 420.0, -0.85, 1.0) * (TableSpec.NET_CORD_RADIUS * 1.10)
				var roll_over_y: float = _NET_CORD_CENTER_Y - spin_climb_shift
				var side_kick_x: float = clampf(cord_sidespin * TableSpec.BALL_RADIUS * 0.16, -0.75, 0.75)
				if best_pos.y >= roll_over_y:
					var graze_span: float = maxf(_NET_CORD_TOP_Y - roll_over_y, 0.001)
					var graze: float = clampf((best_pos.y - roll_over_y) / graze_span, 0.0, 1.0)
					var topspin_drive: float = clampf(cord_topspin / 360.0, -0.4, 1.0)
					var forward_keep: float = clampf(lerpf(0.38, 0.72, graze) + topspin_drive * 0.14, 0.25, 0.86)
					next_state.position = Vector3(
						best_pos.x,
						maxf(best_pos.y, TableSpec.NET_TOP_Y + TableSpec.BALL_RADIUS * 0.5),
						-approach_sign * 0.002
					)
					var upward_kick: float = (
						TableSpec.NET_CORD_RESTITUTION
						* absf(hit_v.z)
						* lerpf(0.28, 0.12, graze)
						* (1.0 - maxf(topspin_drive, 0.0) * 0.22)
					)
					next_state.velocity = Vector3(
						hit_v.x * 0.75 + side_kick_x,
						maxf(hit_v.y * 0.5, 0.0) + upward_kick,
						hit_v.z * forward_keep
					)
					next_state.spin = hit_w * (0.58 if cord_topspin > 80.0 else 0.65)
				else:
					var backspin_pop: float = clampf(-cord_topspin / 360.0, 0.0, 1.0)
					next_state.position = Vector3(best_pos.x, best_pos.y, approach_sign * 0.002)
					next_state.velocity = Vector3(
						hit_v.x * 0.65 + side_kick_x * 0.5,
						absf(hit_v.y) * 0.4 + 0.6 + backspin_pop * 0.65,
						-hit_v.z * TableSpec.NET_CORD_RESTITUTION * (1.0 + backspin_pop * 0.20)
					)
					next_state.spin = hit_w * 0.55
				events.append(CollisionEvent.new(best_kind, net_side, best_pos, event_frac))

			TableSpec.ContactType.TABLE_SURFACE, TableSpec.ContactType.TABLE_EDGE:
				var hit_side: TableSpec.CourtSide = TableSpec.side_for_z(best_pos.z)
				if hit_side == TableSpec.CourtSide.NONE:
					hit_side = TableSpec.side_for_z(p0.z)
				if hit_side == TableSpec.CourtSide.PLAYER:
					next_state.bounces_player_side += 1
				elif hit_side == TableSpec.CourtSide.OPPONENT:
					next_state.bounces_opponent_side += 1

				var is_edge := best_kind == TableSpec.ContactType.TABLE_EDGE
				var normal := _edge_normal(best_pos) if is_edge else Vector3.UP
				var bounce := _table_rebound(hit_v, hit_w, normal, is_edge, table_spin_impact)
				next_state.position = best_pos + normal * _POS_EPS
				next_state.velocity = bounce[0]
				next_state.spin = bounce[1]
				var event := CollisionEvent.new(best_kind, hit_side, best_pos, event_frac)
				event.table_velocity_in = hit_v
				event.table_spin_in = hit_w
				event.table_velocity_out = bounce[0]
				events.append(event)

			TableSpec.ContactType.FLOOR:
				var floor_side: TableSpec.CourtSide = TableSpec.side_for_z(best_pos.z)
				next_state.is_live = false
				if absf(hit_v.y) < 0.08:
					next_state.position = best_pos
					next_state.velocity = Vector3(hit_v.x * 0.85, 0.0, hit_v.z * 0.85)
					next_state.spin = hit_w * 0.85
				else:
					var floor_bounce: Array[Vector3] = apply_surface_impulse(
						hit_v,
						hit_w,
						Vector3.UP,
						TableSpec.FLOOR_RESTITUTION,
						_FLOOR_FRICTION,
						0.0,
						0.0,
						TableSpec.FLOOR_RESTITUTION,
						_SLIP_FRICTION_GAIN
					)
					next_state.position = best_pos + Vector3.UP * _POS_EPS
					next_state.velocity = floor_bounce[0]
					next_state.spin = floor_bounce[1]
				events.append(CollisionEvent.new(best_kind, floor_side, best_pos, event_frac))

		rem_dt = maxf(0.0, rem_dt * (1.0 - best_t))
		elapsed_frac = event_frac

	return StepResult.new(next_state, events)


static func simulate_until_first_bounce(
	initial_state: BallState,
	max_time: float = 2.5,
	dt: float = TableSpec.FIXED_DT,
	table_spin_impact: float = 1.0
) -> Dictionary:
	var cur: BallState = initial_state.duplicate_state()
	var all_events: Array[CollisionEvent] = []
	var elapsed: float = 0.0
	var apex_y: float = cur.position.y
	var crossed_net: bool = false
	var net_clearance: float = -INF
	var hit_net: bool = false
	var net_contact_type: TableSpec.ContactType = TableSpec.ContactType.NONE
	var bounced_on_table: bool = false
	var bounced_side: TableSpec.CourtSide = TableSpec.CourtSide.NONE
	var landing_position: Vector3 = cur.position
	var crossed_table_plane: bool = false
	var table_plane_xz: Vector2 = Vector2(cur.position.x, cur.position.z)
	var table_plane_time: float = 0.0

	var max_steps: int = int(ceilf(max_time / maxf(dt, 1e-6)))
	for _i: int in range(max_steps):
		var prev_pos: Vector3 = cur.position
		var prev_vel: Vector3 = cur.velocity
		var res: StepResult = step(cur, dt, table_spin_impact)
		cur = res.state
		var next_elapsed: float = elapsed + dt
		if cur.position.y > apex_y:
			apex_y = cur.position.y

		for ev: CollisionEvent in res.events:
			all_events.append(ev)
			if ev.contact_type == TableSpec.ContactType.NET_CORD or ev.contact_type == TableSpec.ContactType.NET_MESH:
				hit_net = true
				net_contact_type = ev.contact_type
				if not crossed_net:
					net_clearance = ev.position.y - _NET_CORD_TOP_Y

		if not crossed_net and ((prev_pos.z > 0.0 and cur.position.z <= 0.0) or (prev_pos.z < 0.0 and cur.position.z >= 0.0)):
			var frac_z: float = prev_pos.z / (prev_pos.z - cur.position.z)
			var y_at_net: float = lerpf(prev_pos.y, cur.position.y, frac_z)
			crossed_net = true
			if not hit_net:
				net_clearance = y_at_net - _NET_CORD_TOP_Y

		if not crossed_table_plane and prev_pos.y >= _TABLE_PLANE_Y and cur.position.y <= _TABLE_PLANE_Y and cur.position.y < prev_pos.y:
			var frac_y: float = clampf((prev_pos.y - _TABLE_PLANE_Y) / (prev_pos.y - cur.position.y), 0.0, 1.0)
			var cross_pos: Vector3 = prev_pos.lerp(cur.position, frac_y)
			crossed_table_plane = true
			table_plane_xz = Vector2(cross_pos.x, cross_pos.z)
			table_plane_time = elapsed + frac_y * dt

		for ev: CollisionEvent in res.events:
			if ev.contact_type == TableSpec.ContactType.TABLE_SURFACE or ev.contact_type == TableSpec.ContactType.TABLE_EDGE:
				bounced_on_table = true
				bounced_side = ev.side
				landing_position = ev.position
				if not crossed_table_plane:
					crossed_table_plane = true
					table_plane_xz = Vector2(ev.position.x, ev.position.z)
					table_plane_time = elapsed + ev.time_fraction * dt
				return {
					"bounced_on_table": bounced_on_table,
					"bounced_side": bounced_side,
					"landing_position": landing_position,
					"landing_xz": Vector2(landing_position.x, landing_position.z),
					"crossed_table_plane": crossed_table_plane,
					"table_plane_xz": table_plane_xz,
					"table_plane_time": table_plane_time,
					"flight_time": elapsed + ev.time_fraction * dt,
					"hit_net": hit_net,
					"net_contact_type": net_contact_type,
					"crossed_net": crossed_net,
					"net_clearance": net_clearance,
					"apex_y": apex_y,
					"table_event": ev,
					"pre_bounce_velocity": ev.table_velocity_in,
					"final_state": cur,
					"events": all_events,
				}
			if ev.contact_type == TableSpec.ContactType.FLOOR:
				landing_position = ev.position
				return {
					"bounced_on_table": false,
					"bounced_side": TableSpec.CourtSide.NONE,
					"landing_position": landing_position,
					"landing_xz": Vector2(landing_position.x, landing_position.z),
					"crossed_table_plane": crossed_table_plane,
					"table_plane_xz": table_plane_xz,
					"table_plane_time": table_plane_time,
					"flight_time": elapsed + ev.time_fraction * dt,
					"hit_net": hit_net,
					"net_contact_type": net_contact_type,
					"crossed_net": crossed_net,
					"net_clearance": net_clearance,
					"apex_y": apex_y,
					"pre_bounce_velocity": prev_vel,
					"final_state": cur,
					"events": all_events,
				}

		elapsed = next_elapsed

	return {
		"bounced_on_table": false,
		"bounced_side": TableSpec.CourtSide.NONE,
		"landing_position": cur.position,
		"landing_xz": Vector2(cur.position.x, cur.position.z),
		"crossed_table_plane": crossed_table_plane,
		"table_plane_xz": table_plane_xz,
		"table_plane_time": table_plane_time,
		"flight_time": elapsed,
		"hit_net": hit_net,
		"net_contact_type": net_contact_type,
		"crossed_net": crossed_net,
		"net_clearance": net_clearance,
		"apex_y": apex_y,
		"pre_bounce_velocity": cur.velocity,
		"final_state": cur,
		"events": all_events,
	}


static func simulate_serve_trajectory(
	initial_state: BallState,
	max_time: float = 2.5,
	dt: float = TableSpec.FIXED_DT,
	table_spin_impact: float = 1.0
) -> Dictionary:
	var cur: BallState = initial_state.duplicate_state()
	var striker: TableSpec.CourtSide = cur.last_hit_by
	if striker == TableSpec.CourtSide.NONE:
		striker = TableSpec.side_for_z(cur.position.z)
	var receiver: TableSpec.CourtSide = (
		TableSpec.CourtSide.OPPONENT
		if striker == TableSpec.CourtSide.PLAYER
		else TableSpec.CourtSide.PLAYER
	)

	var all_events: Array[CollisionEvent] = []
	var elapsed: float = 0.0
	var own_bounces: int = 0
	var own_bounce_xz: Vector2 = Vector2.ZERO
	var crossed_net: bool = false
	var hit_net: bool = false
	var net_contact_type: TableSpec.ContactType = TableSpec.ContactType.NONE
	var net_clearance: float = -INF
	var receiver_bounced: bool = false
	var receiver_landing_pos: Vector3 = cur.position
	var crossed_receiver_plane: bool = false
	var receiver_plane_xz: Vector2 = Vector2(cur.position.x, cur.position.z)
	var receiver_plane_time: float = 0.0

	var max_steps: int = int(ceilf(max_time / maxf(dt, 1e-6)))
	for _i: int in range(max_steps):
		var prev_pos: Vector3 = cur.position
		var res: StepResult = step(cur, dt, table_spin_impact)
		cur = res.state
		var next_elapsed: float = elapsed + dt

		for ev: CollisionEvent in res.events:
			all_events.append(ev)
			if ev.contact_type == TableSpec.ContactType.NET_CORD or ev.contact_type == TableSpec.ContactType.NET_MESH:
				hit_net = true
				net_contact_type = ev.contact_type
				if not crossed_net:
					net_clearance = ev.position.y - _NET_CORD_TOP_Y

		if not crossed_net and ((prev_pos.z > 0.0 and cur.position.z <= 0.0) or (prev_pos.z < 0.0 and cur.position.z >= 0.0)):
			var frac_z: float = prev_pos.z / (prev_pos.z - cur.position.z)
			var y_at_net: float = lerpf(prev_pos.y, cur.position.y, frac_z)
			crossed_net = true
			if not hit_net:
				net_clearance = y_at_net - _NET_CORD_TOP_Y

		if crossed_net and not crossed_receiver_plane and prev_pos.y >= _TABLE_PLANE_Y and cur.position.y <= _TABLE_PLANE_Y and cur.position.y < prev_pos.y:
			var frac_y: float = clampf((prev_pos.y - _TABLE_PLANE_Y) / (prev_pos.y - cur.position.y), 0.0, 1.0)
			var cross_pos: Vector3 = prev_pos.lerp(cur.position, frac_y)
			crossed_receiver_plane = true
			receiver_plane_xz = Vector2(cross_pos.x, cross_pos.z)
			receiver_plane_time = elapsed + frac_y * dt

		for ev: CollisionEvent in res.events:
			if ev.contact_type == TableSpec.ContactType.TABLE_SURFACE or ev.contact_type == TableSpec.ContactType.TABLE_EDGE:
				if ev.side == striker:
					own_bounces += 1
					if own_bounces == 1:
						own_bounce_xz = Vector2(ev.position.x, ev.position.z)
					elif own_bounces >= 2:
						return {
							"own_bounces": own_bounces,
							"own_bounce_xz": own_bounce_xz,
							"receiver_bounced": false,
							"receiver_landing_xz": Vector2(ev.position.x, ev.position.z),
							"crossed_receiver_plane": crossed_receiver_plane,
							"receiver_plane_xz": receiver_plane_xz,
							"receiver_plane_time": receiver_plane_time,
							"flight_time": elapsed + ev.time_fraction * dt,
							"hit_net": hit_net,
							"net_contact_type": net_contact_type,
							"crossed_net": crossed_net,
							"net_clearance": net_clearance,
							"final_state": cur,
							"events": all_events,
						}
				elif ev.side == receiver:
					receiver_bounced = true
					receiver_landing_pos = ev.position
					if not crossed_receiver_plane:
						crossed_receiver_plane = true
						receiver_plane_xz = Vector2(ev.position.x, ev.position.z)
						receiver_plane_time = elapsed + ev.time_fraction * dt
					return {
						"own_bounces": own_bounces,
						"own_bounce_xz": own_bounce_xz,
						"receiver_bounced": true,
						"receiver_landing_xz": Vector2(receiver_landing_pos.x, receiver_landing_pos.z),
						"crossed_receiver_plane": crossed_receiver_plane,
						"receiver_plane_xz": receiver_plane_xz,
						"receiver_plane_time": receiver_plane_time,
						"flight_time": elapsed + ev.time_fraction * dt,
						"hit_net": hit_net,
						"net_contact_type": net_contact_type,
						"crossed_net": crossed_net,
						"net_clearance": net_clearance,
						"final_state": cur,
						"events": all_events,
					}
			elif ev.contact_type == TableSpec.ContactType.FLOOR:
				return {
					"own_bounces": own_bounces,
					"own_bounce_xz": own_bounce_xz,
					"receiver_bounced": false,
					"receiver_landing_xz": Vector2(ev.position.x, ev.position.z),
					"crossed_receiver_plane": crossed_receiver_plane,
					"receiver_plane_xz": receiver_plane_xz,
					"receiver_plane_time": receiver_plane_time,
					"flight_time": elapsed + ev.time_fraction * dt,
					"hit_net": hit_net,
					"net_contact_type": net_contact_type,
					"crossed_net": crossed_net,
					"net_clearance": net_clearance,
					"final_state": cur,
					"events": all_events,
				}

		elapsed = next_elapsed

	return {
		"own_bounces": own_bounces,
		"own_bounce_xz": own_bounce_xz,
		"receiver_bounced": receiver_bounced,
		"receiver_landing_xz": Vector2(cur.position.x, cur.position.z),
		"crossed_receiver_plane": crossed_receiver_plane,
		"receiver_plane_xz": receiver_plane_xz,
		"receiver_plane_time": receiver_plane_time,
		"flight_time": elapsed,
		"hit_net": hit_net,
		"net_contact_type": net_contact_type,
		"crossed_net": crossed_net,
		"net_clearance": net_clearance,
		"final_state": cur,
		"events": all_events,
	}


static func drag_coeff_for_spin_param(sp: float) -> float:
	var clamped_sp: float = maxf(sp, 0.0)
	return TableSpec.DRAG_COEFF_BASE + TableSpec.DRAG_COEFF_SPIN_GAIN * (
		clamped_sp / (clamped_sp + TableSpec.DRAG_COEFF_SPIN_HALF_SP)
	)


static func lift_coeff_for_spin_param(sp: float) -> float:
	if sp <= 1e-6:
		return 0.0
	return minf(sp / (1.0 + 2.0 * sp), TableSpec.LIFT_COEFF_MAX)


static func aerodynamic_acceleration(vel: Vector3, spin: Vector3) -> Vector3:
	var speed: float = vel.length()
	if speed <= 1e-6:
		return Vector3.ZERO
	var sp_total: float = (TableSpec.BALL_RADIUS * spin.length()) / speed
	var c_d: float = drag_coeff_for_spin_param(sp_total)
	var drag: Vector3 = -_AERO_BASE_FACTOR * c_d * speed * vel

	var magnus: Vector3 = Vector3.ZERO
	var cross_wv: Vector3 = spin.cross(vel)
	var cross_len: float = cross_wv.length()
	if cross_len > 1e-9:
		var sp_perp: float = (TableSpec.BALL_RADIUS * cross_len) / (speed * speed)
		var c_l: float = lift_coeff_for_spin_param(sp_perp)
		# Approximate the measured lift valley only at high Reynolds numbers.
		var reynolds := 2.0 * TableSpec.BALL_RADIUS * speed / _AIR_KINEMATIC_VISCOSITY
		if reynolds > 60000.0:
			var valley := 1.0 - smoothstep(0.0, 0.20, absf(sp_perp - 0.5))
			c_l *= 1.0 - 0.92 * smoothstep(60000.0, 90000.0, reynolds) * valley
		var lift_dir: Vector3 = cross_wv / cross_len
		magnus = (_AERO_BASE_FACTOR * c_l * speed * speed) * lift_dir
	return drag + magnus


static func _acceleration(vel: Vector3, spin: Vector3) -> Vector3:
	return Vector3(0.0, -TableSpec.GRAVITY, 0.0) + aerodynamic_acceleration(vel, spin)


static func _spin_acceleration(vel: Vector3, spin: Vector3) -> Vector3:
	var eff_speed: float = vel.length() + TableSpec.SPIN_SELF_SPEED_FACTOR * TableSpec.BALL_RADIUS * spin.length()
	return -_SPIN_TORQUE_FACTOR * eff_speed * spin


static func _integrate_rk4(p: Vector3, v: Vector3, w: Vector3, h: float) -> Array[Vector3]:
	var half_h: float = 0.5 * h
	var k1_p: Vector3 = v
	var k1_v: Vector3 = _acceleration(v, w)
	var k1_w: Vector3 = _spin_acceleration(v, w)

	var v2: Vector3 = v + half_h * k1_v
	var w2: Vector3 = w + half_h * k1_w
	var k2_p: Vector3 = v2
	var k2_v: Vector3 = _acceleration(v2, w2)
	var k2_w: Vector3 = _spin_acceleration(v2, w2)

	var v3: Vector3 = v + half_h * k2_v
	var w3: Vector3 = w + half_h * k2_w
	var k3_p: Vector3 = v3
	var k3_v: Vector3 = _acceleration(v3, w3)
	var k3_w: Vector3 = _spin_acceleration(v3, w3)

	var v4: Vector3 = v + h * k3_v
	var w4: Vector3 = w + h * k3_w
	var k4_p: Vector3 = v4
	var k4_v: Vector3 = _acceleration(v4, w4)
	var k4_w: Vector3 = _spin_acceleration(v4, w4)

	var sixth_h: float = h / 6.0
	var p1: Vector3 = p + sixth_h * (k1_p + 2.0 * k2_p + 2.0 * k3_p + k4_p)
	var v1: Vector3 = v + sixth_h * (k1_v + 2.0 * k2_v + 2.0 * k3_v + k4_v)
	var w1: Vector3 = w + sixth_h * (k1_w + 2.0 * k2_w + 2.0 * k3_w + k4_w)
	return [p1, v1, w1]


static func _detect_net_hit(p0: Vector3, p1: Vector3) -> Dictionary:
	var crosses: bool = (p0.z > 0.0 and p1.z <= 0.0) or (p0.z < 0.0 and p1.z >= 0.0)
	if not crosses:
		return {"hit": false}

	var t: float = clampf(p0.z / (p0.z - p1.z), 0.0, 1.0)
	var hit_pos: Vector3 = p0.lerp(p1, t)
	hit_pos.z = 0.0
	if absf(hit_pos.x) > TableSpec.NET_HALF_WIDTH + TableSpec.BALL_RADIUS:
		return {"hit": false}
	if hit_pos.y < TableSpec.TABLE_HEIGHT or hit_pos.y > _NET_CORD_TOP_Y:
		return {"hit": false}

	var kind: TableSpec.ContactType = (
		TableSpec.ContactType.NET_CORD
		if hit_pos.y >= _NET_CORD_BOTTOM_Y
		else TableSpec.ContactType.NET_MESH
	)
	return {
		"hit": true,
		"t": t,
		"kind": kind,
		"pos": hit_pos,
	}


static func _table_rebound(
	velocity: Vector3, spin: Vector3, normal: Vector3, is_edge: bool, spin_impact: float
) -> Array[Vector3]:
	var spun := _table_impulse(velocity, spin, normal, is_edge)
	var gain := clampf(spin_impact, 0.0, 2.5)
	if is_equal_approx(gain, 1.0) or spin.is_zero_approx():
		return spun

	# Amplify the change from spin at contact. Keep the incoming spin in flight
	# and blend the rotation response between the two calculated rebounds.
	var flat := _table_impulse(velocity, Vector3.ZERO, normal, is_edge)
	return [
		flat[0].lerp(spun[0], gain),
		(flat[1] + spin).lerp(spun[1], minf(1.0, gain)),
	]


static func _table_impulse(velocity: Vector3, spin: Vector3, normal: Vector3, is_edge: bool) -> Array[Vector3]:
	var approach := maxf(0.0, -velocity.dot(normal))
	var tangent := velocity.slide(normal)
	var surface := spin.cross(-normal * TableSpec.BALL_RADIUS)
	var slip := tangent + surface
	# Inaba et al. report signed contact speed in km/h. Overspin reverses the slip.
	var travel := tangent.normalized()
	var signed_slip := slip.dot(travel)
	var friction := clampf(0.2526 + 0.0011 * 3.6 * signed_slip, 0.19, 0.36)
	var restitution := clampf(0.99 - 0.019 * approach, 0.72, 0.91)
	# Keep spin readable at rally speeds. Fade the gameplay adjustment out for hard impacts.
	var rally := 1.0 - smoothstep(3.5, 6.5, approach)
	var rolling := -surface.dot(travel)
	var bias := rally * clampf(rolling / 5.0, -1.0, 1.0)
	var grip := smoothstep(2.0, 2.8, approach) * smoothstep(0.0, 1.0, signed_slip)
	friction *= 1.0 - 0.38 * bias * grip
	restitution = minf(0.95, restitution - 0.045 * bias)
	return apply_surface_impulse(
		velocity, spin, normal,
		restitution * 0.78 if is_edge else restitution,
		friction * 0.45 if is_edge else friction,
		0.04 if is_edge else TableSpec.TABLE_TANGENTIAL_RESTITUTION
	)


static func table_spin_kick(event: CollisionEvent) -> Vector3:
	var is_edge := event.contact_type == TableSpec.ContactType.TABLE_EDGE
	var normal := _edge_normal(event.position) if is_edge else Vector3.UP
	var flat := _table_impulse(event.table_velocity_in, Vector3.ZERO, normal, is_edge)
	return event.table_velocity_out - flat[0]


static func _edge_normal(hit_pos: Vector3) -> Vector3:
	var tilt: Vector3 = Vector3.ZERO
	var ax: float = absf(hit_pos.x)
	var az: float = absf(hit_pos.z)
	var x_thresh: float = TableSpec.HALF_WIDTH - TableSpec.EDGE_BAND
	var z_thresh: float = TableSpec.HALF_LENGTH - TableSpec.EDGE_BAND
	if ax >= x_thresh:
		var ratio_x: float = clampf((ax - x_thresh) / (TableSpec.EDGE_BAND + TableSpec.BALL_RADIUS), 0.0, 1.0)
		tilt.x = signf(hit_pos.x) * (0.18 + 0.25 * ratio_x)
	if az >= z_thresh:
		var ratio_z: float = clampf((az - z_thresh) / (TableSpec.EDGE_BAND + TableSpec.BALL_RADIUS), 0.0, 1.0)
		tilt.z = signf(hit_pos.z) * (0.18 + 0.25 * ratio_z)
	return (Vector3.UP + tilt).normalized()


static func apply_surface_impulse(
	vel: Vector3,
	spin: Vector3,
	normal: Vector3,
	restitution: float,
	friction: float,
	tangential_restitution: float = 0.0,
	restitution_speed_drop: float = 0.0,
	min_restitution: float = 0.65,
	slip_friction_gain: float = 0.0
) -> Array[Vector3]:
	var v_n: float = vel.dot(normal)
	if v_n >= 0.0:
		return [vel, spin]

	var impact_speed_n: float = -v_n
	var eff_restitution: float = restitution
	if restitution_speed_drop > 0.0:
		eff_restitution = clampf(
			restitution - restitution_speed_drop * impact_speed_n,
			min_restitution,
			restitution + 0.02
		)

	var r: Vector3 = -normal * TableSpec.BALL_RADIUS
	var v_tan: Vector3 = vel - normal * v_n
	var spin_surface_vel: Vector3 = spin.cross(r)

	var j_n: float = TableSpec.BALL_MASS * (1.0 + eff_restitution) * impact_speed_n
	var v_slip := v_tan + spin_surface_vel
	var slip_speed: float = v_slip.length()

	var j_t: Vector3 = Vector3.ZERO
	if slip_speed > 1e-6:
		var j_stick: float = (1.0 + tangential_restitution) * _HOLLOW_SPHERE_TANGENTIAL_MASS * slip_speed
		var slip_grip: float = 1.0 + slip_friction_gain * clampf(slip_speed / _SLIP_FRICTION_REF_SPEED, 0.0, 1.6)
		var j_max: float = friction * slip_grip * j_n
		j_t = -(v_slip / slip_speed) * minf(j_stick, j_max)

	var v_post: Vector3 = vel + (normal * j_n + j_t) / TableSpec.BALL_MASS
	var w_post: Vector3 = spin + r.cross(j_t) / _BALL_INERTIA
	var w_normal: float = w_post.dot(normal)
	w_post -= normal * (w_normal * _TORSIONAL_SPIN_DAMP)
	return [v_post, w_post]


static func _is_resting_on_floor(state: BallState) -> bool:
	return (
		not state.is_live
		and state.position.y <= _FLOOR_PLANE_Y + _FLOOR_REST_HEIGHT_EPS
		and absf(state.velocity.y) < _FLOOR_REST_VERTICAL_SPEED_EPS
	)


static func _step_floor_roll(state: BallState, dt: float) -> void:
	state.position.y = _FLOOR_PLANE_Y
	state.velocity.y = 0.0
	var damp: float = maxf(0.0, 1.0 - _FLOOR_ROLL_DAMP_RATE * dt)
	state.position.x += state.velocity.x * dt
	state.position.z += state.velocity.z * dt
	state.velocity.x *= damp
	state.velocity.z *= damp
	state.spin *= damp
