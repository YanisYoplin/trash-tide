class_name Autopilot
extends RefCounted
## Steers the boat while you're away from the tiller (Phase 5.5, a shop
## upgrade with two levels):
##
##   level 0  nothing: let go of the tiller and the boat coasts to a stop
##   level 1  Cruise Control: keeps the speed and heading you left it on
##            (the boat hands it the sail setting for that speed)
##   level 2  Trash Seeker: sails to the nearest trash by itself and stops
##            with it floating right next to the hull, so you can grab it
##
## The boat asks command() every tick it isn't steered by hand; it answers
## (throttle, steer), the same numbers the keys would give.
##
## Pure logic: no nodes, no autoloads (the tests and the pace bot use it).

var def: DeckDef
var field: TrashField
## 0 = off, 1 = Cruise Control, 2 = Trash Seeker.
var level: int = 0

## What Cruise Control holds (set when you let go of the tiller).
var held_throttle: float = 0.0
var held_heading: float = 0.0
## Where the Trash Seeker is heading (world x, z), or INF.
var target := Vector2.INF

var _search_left: float = 0.0
var _cells := PackedInt32Array()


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
## `where` = the boat's position, `heading` its heading, `d` its data,
## `speed` how fast it's going forward (m/s; the Trash Seeker brakes with it).
func command(where: Vector3, heading: float, d: BoatDef, delta: float, speed: float = 0.0) -> Vector2:
	if def == null or level <= 0:
		return Vector2.ZERO
	if level == 1 or field == null:
		return Vector2(held_throttle, _steer_to(heading, held_heading))
	return _seek(where, heading, d, delta, speed)


## Steering that turns `heading` toward `goal` (radians), gently.
func _steer_to(heading: float, goal: float) -> float:
	# Heading grows to the left (counter-clockwise), steer + turns right.
	return clampf(-angle_difference(heading, goal) * def.cruise_hold_gain, -1.0, 1.0)


func _seek(where: Vector3, heading: float, d: BoatDef, delta: float, speed: float) -> Vector2:
	var here := Vector2(where.x, where.z)
	_search_left -= delta
	if target == Vector2.INF or _search_left <= 0.0 or not _has_trash(target):
		_search_left = def.seek_every
		target = _nearest_trash(here, d)
	if target == Vector2.INF:
		return Vector2.ZERO
	var to: Vector2 = target - here
	# Close enough: the trash floats right beside the hull, within your reach.
	var seg: Vector4 = HullShape.hull_segment(d, where, heading)
	var gap: float = HullShape.distance_to_segment(target, seg) - d.waterline_half_width
	# Like a driver: go no faster than you could still stop from in the
	# water left before the trash (v = sqrt(2 x braking x distance)), using
	# only part of the boat's brakes. Big ships brake late and gently.
	var room: float = maxf(gap - def.seek_stop_gap, 0.0)
	var safe: float = sqrt(2.0 * d.brake * def.seek_brake_share * room)
	if gap <= def.seek_stop_gap or speed > safe + def.seek_speed_slack:
		# Arrived (or too fast): brake, but never back up.
		return Vector2(-def.seek_brake_throttle if speed > def.seek_speed_slack else 0.0, 0.0)
	# Heading points where the bow does: bow = (-sin h, -cos h).
	var goal: float = atan2(-to.x, -to.y)
	var steer: float = _steer_to(heading, goal)
	var top: float = maxf(d.max_speed * def.seek_throttle, 0.1)
	var slow: float = clampf(safe / top, def.seek_min_throttle, 1.0)
	# Turn on the spot-ish before charging off sideways.
	var facing: float = clampf(cos(angle_difference(heading, goal)), 0.2, 1.0)
	return Vector2(def.seek_throttle * slow * facing, steer)


## The nearest cell with trash in it, outside the hull, within seek_radius.
func _nearest_trash(here: Vector2, d: BoatDef) -> Vector2:
	field.cells_in_circle(here, def.seek_radius, _cells)
	var inside: float = d.waterline_half_width
	for i: int in _cells:
		var c: Vector2 = field.cell_center(field.cell_of_index(i))
		if c.distance_to(here) > inside:
			return c
	return Vector2.INF


func _has_trash(spot: Vector2) -> bool:
	var cell: Vector2i = field.world_to_cell(spot.x, spot.y)
	return field.in_bounds(cell) and field.count[field.index_of(cell)] > 0
