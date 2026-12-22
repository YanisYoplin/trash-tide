class_name Autopilot
extends RefCounted
## Steers while you're away from the tiller. Level 1 holds your speed and
## heading. Level 2 finds trash anywhere on the chart. It stops so you can
## grab it, unless the ship has booms: those need to keep moving to work.
## The boat still handles all sailing, collision and ploughing as usual.

var def: DeckDef
var field: TrashField
var level: int = 0
var held_throttle: float = 0.0
var held_heading: float = 0.0
## A real occupied cell, shown on the chart (world X/Z), or INF.
var target := Vector2.INF
## Forward reach of the mounted Sweeper Booms in metres (0 = none).
var sweep_reach: float = 0.0:
	set(value):
		sweep_reach = value
		_search_left = 0.0

var _search_left: float = 0.0


func _init(deck_def: DeckDef = null, trash_field: TrashField = null) -> void:
	def = deck_def
	field = trash_field


## You just let go of the tiller: remember how the boat was going.
func engage(throttle: float, heading: float) -> void:
	held_throttle = throttle
	held_heading = heading
	target = Vector2.INF
	_search_left = 0.0


## What to do this tick: x = throttle (-1..1), y = steer (-1..1, + = right).
func command(where: Vector3, heading: float, d: BoatDef, delta: float, speed: float = 0.0) -> Vector2:
	if def == null or level <= 0:
		return Vector2.ZERO
	if level == 1 or field == null:
		return Vector2(held_throttle, _steer_to(heading, held_heading))
	return _seek(where, heading, d, delta, speed)


func _steer_to(heading: float, goal: float) -> float:
	# Heading grows to the left (counter-clockwise), steer + turns right.
	return clampf(-angle_difference(heading, goal) * def.cruise_hold_gain, -1.0, 1.0)


func _seek(where: Vector3, heading: float, d: BoatDef, delta: float, speed: float) -> Vector2:
	var here := Vector2(where.x, where.z)
	var forward := Vector2(-sin(heading), -cos(heading))
	var brake: float = -def.seek_brake_throttle if speed > def.seek_speed_slack else 0.0
	if field.remaining == 0:
		target = Vector2.INF
		return Vector2(brake, 0.0)
	_search_left -= delta
	# Check the current cell every tick: crew or chat may take it while we
	# approach. Reconsider a *live* target less often, e.g. after a new dump.
	if _search_left <= 0.0 or target == Vector2.INF or field.pieces_at(field.world_to_cell(target.x, target.y)) == 0:
		_search_left = def.seek_every
		var aim: Vector2 = here
		if sweep_reach > 0.0:
			# Pick the next lane ahead of the arms, not a piece beside the
			# stern. This keeps the booms cutting straight through a patch.
			aim += forward * (sweep_reach + def.seek_lookahead * d.max_speed * def.seek_throttle)
			# Look down a lane wide enough for the ship rather than aiming
			# outside the chart. Strays at the very edge still count.
			var margin: Vector2 = Vector2.ONE * d.waterline_half_length
			var end: Vector2 = field.origin + Vector2.ONE * (field.size * field.cell_size)
			aim = aim.clamp(field.origin + margin, end - margin)
		target = field.nearest_trash(aim, def.seek_radius)
	if target == Vector2.INF:
		return Vector2(brake, 0.0)

	var to: Vector2 = target - here
	var goal: float = atan2(-to.x, -to.y)
	var steer: float = _steer_to(heading, goal)
	var facing: float = forward.dot(to.normalized())
	var room: float
	if sweep_reach > 0.0:
		# A stray alongside the ship can be too close for the V. Make a
		# little room astern as we turn, rather than circling it forever.
		if to.length() < d.waterline_half_length and facing >= 0.0 and _edge_room(here, -forward, d) > 0.0:
			return Vector2(-def.seek_throttle, steer)
		# Brake for the edge of the ocean, NOT the trash.
		room = _edge_room(here, forward, d)
	else:
		var seg: Vector4 = HullShape.hull_segment(d, where, heading)
		room = HullShape.distance_to_segment(target, seg) - d.waterline_half_width - def.seek_stop_gap
		if room <= 0.0:
			return Vector2(brake, 0.0)
		# A long bow can eat up several metres of the gap just by turning.
		# Leave room for it to swing before adding any more speed.
		room = minf(room, to.length() - d.waterline_half_length + d.waterline_center_offset - def.seek_stop_gap)
	# No forward creep during a U-turn: that used to pin the bow in a corner.
	if facing < cos(deg_to_rad(def.seek_turn_deg)):
		return Vector2(brake, steer)
	# Never approach faster than we can stop (v² = 2 × braking × distance).
	var safe: float = sqrt(2.0 * d.brake * def.seek_brake_share * maxf(room, 0.0))
	if speed > safe + def.seek_speed_slack:
		return Vector2(brake, steer)
	var top: float = d.max_speed * def.seek_throttle
	var slow: float = clampf(safe / top, def.seek_min_throttle, 1.0)
	var push: float = def.seek_throttle * slow * facing
	if sweep_reach > 0.0:
		push = maxf(push, def.seek_sweep_min)
	return Vector2(push, steer)


## Distance the bow can sail along this heading before hitting either wall.
func _edge_room(here: Vector2, forward: Vector2, d: BoatDef) -> float:
	var end: Vector2 = field.origin + Vector2.ONE * (field.size * field.cell_size)
	var room: float = INF
	for axis: int in 2:
		var along: float = forward[axis]
		if not is_zero_approx(along):
			var edge: float = end[axis] if along > 0.0 else field.origin[axis]
			room = minf(room, (edge - here[axis]) / along)
	return room - d.waterline_half_length + d.waterline_center_offset
