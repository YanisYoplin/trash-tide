extends Node3D
## Permanent Fleet Command ships. The chart and the rigs share these positions.
## A course is just a plan: no reserved cargo, invisible income or saved jobs.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const Search = preload("res://scripts/systems/FleetSearch.gd")
const FleetRig = preload("res://scripts/entities/FleetRig.gd")
const RULES = FleetLog.RULES
const Order = FleetLog.Order

class Ship:
	var rig: FleetRig
	var course := Search.new()
	var heading: float = 0.0
	var think: float = 0.0
	var sweep: float = 0.0
	var capacity: float = 0.0
	var working: bool = false
	var radius: float = 0.0
	var density: int = 0

var positions := PackedVector2Array()
var targets := PackedVector2Array()
var landed := PackedInt64Array()
var _ships: Array[Ship] = []
var _claims := PackedInt32Array()
var _boat: Boat
var _field: TrashField
var _big: BigTools
var _player: PlayerControl
var _book: FleetLog
var _revision: int = -1
var _captain: Vector2
var _next: int = 0
var _scans: int = 0
var _takes: int = 0
var _searched: bool = false


func setup(boat: Boat, field: TrashField, big: BigTools, player: PlayerControl) -> void:
	name = "Fleet"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 10 # After the flagship moves, like DeckCrew.
	_boat = boat
	_field = field
	_big = big
	_player = player
	var size: int = FleetLog.IDS.size()
	_ships.resize(size)
	positions.resize(size)
	targets.resize(size)
	targets.fill(Vector2.INF)
	landed.resize(size)
	_claims.resize(size)
	_claims.fill(-1)
	_refresh()


func active(i: int) -> bool:
	return i >= 0 and i < _ships.size() and _ships[i] != null and _ships[i].course.order != Order.DOCK


## Continue launches beside the flagship, in two rows with room for its hull.
func _formation(i: int) -> Vector2:
	var side: float = -1.0 if i % 2 == 0 else 1.0
	var across: float = _boat.boat_def.hull_half_width + RULES.separation
	var row: float = float(i >> 1) - float((_ships.size() >> 1) - 1) * 0.5
	var p: Vector2 = HullShape.to_world(Vector2(across * side, row * RULES.spread),
			_boat.global_position.x, _boat.global_position.z, _boat.heading)
	var lo: Vector2 = _field.cell_center(Vector2i.ZERO)
	return p.clamp(lo, -lo)


func _refresh() -> void:
	var changed: bool = _book != GameState.fleet
	_book = GameState.fleet
	_revision = _book.revision
	for i: int in _ships.size():
		var ship: Ship = _ships[i]
		if changed or not _book.owned(i):
			if ship != null:
				ship.rig.hide()
				ship.rig.queue_free()
				_ships[i] = null
				ship = null
			landed[i] = 0
			targets[i] = Vector2.INF
			_claims[i] = -1
		if not _book.owned(i):
			continue
		if ship == null:
			ship = Ship.new()
			_ships[i] = ship
			positions[i] = _formation(i)
			ship.heading = _boat.heading
			ship.rig = FleetRig.new()
			add_child(ship.rig)
			ship.rig.setup(i)
			ship.rig.pose(positions[i], ship.heading, false, false, _book.special(i))
			ship.rig.visible = _book.orders[i] != Order.DOCK
		if ship.course.order != _book.orders[i]:
			_release(i, ship)
			ship.think = 0.0
			ship.capacity = 0.0
			ship.rig.visible = ship.course.order != Order.DOCK


func _release(i: int, ship: Ship) -> void:
	ship.course.reset(_field, _book.orders[i])
	ship.working = false
	ship.sweep = 0.0
	ship.think = RULES.think_seconds
	ship.capacity -= floorf(ship.capacity) # Don't bank a haul while sailing.
	targets[i] = Vector2.INF
	_claims[i] = -1


func _physics_process(delta: float) -> void:
	if _field == null or not GameState.simulation_running() or get_tree().paused:
		return
	if _book != GameState.fleet or _revision != _book.revision:
		_refresh()
	if _book.count() == 0:
		return
	_captain = Vector2(_boat.global_position.x, _boat.global_position.z)
	_scans = RULES.scan_budget
	_takes = RULES.take_budget
	_searched = false
	# Rotate first turn so expensive wide nets cannot starve another ship.
	for k: int in _ships.size():
		var i: int = (_next + k) % _ships.size()
		if not active(i):
			continue
		var ship: Ship = _ships[i]
		var before: Vector2 = positions[i]
		_step(i, ship, delta)
		ship.rig.pose(positions[i], ship.heading, before != positions[i], ship.working, _book.special(i))
	_next = (_next + 1) % _ships.size()


func _step(i: int, ship: Ship, delta: float) -> void:
	var course: Search = ship.course
	var escort: bool = course.order == Order.ESCORT
	if _field.remaining == 0:
		if course.cell >= 0:
			_release(i, ship)
		if escort:
			_sail(i, ship, _formation(i), 0.0, delta)
		return
	if course.cell >= 0:
		# Another tool may have won the race. Once anchored, finish this
		# net even after its first cell empties, but don't plot a dead goal.
		if _field.count[course.cell] == 0:
			targets[i] = Vector2.INF
		if escort and (not course.allowed(_field, _field.cell_center(_field.cell_of_index(course.cell)), _captain)
				or (ship.working and not course.allowed(_field, positions[i], _captain))):
			_release(i, ship)
		elif not ship.working and not targets[i].is_finite():
			_release(i, ship)
	if course.cell < 0:
		ship.think -= delta
		if ship.think <= 0.0 and not _searched and _scans > 0:
			_find(i, ship)
		if course.cell < 0:
			if escort:
				_sail(i, ship, _formation(i), 0.0, delta)
			return
	if not ship.working:
		ship.density = _field.count[course.cell]
		ship.radius = _book.radius(i) * _book.radius_factor(i, ship.density)
		# Even a piece at the far corner of the target cell must be in reach.
		var stop: float = minf(ship.radius * RULES.approach,
				maxf(0.0, ship.radius - _field.cell_size * sqrt(0.5)))
		if not course.allowed(_field, positions[i], _captain):
			stop = 0.0 # Enter the assigned waters before lowering the net.
		if not _sail(i, ship, targets[i], stop, delta):
			return
		ship.working = true
		ship.sweep = RULES.sweep_seconds
	_haul(i, ship, delta)


func _find(i: int, ship: Ship) -> void:
	_searched = true # At most one chunk selection per physics tick.
	var forward := Vector2(-sin(ship.heading), -cos(ship.heading))
	# Look beyond the net, not directly underneath it. Even a fully fitted
	# ship should sail out and cut its own lane rather than camp at launch.
	var look: float = _book.radius(i) + RULES.spread
	if _field.remaining < _field.chunk_counts.size():
		look = 0.0 # With only strays left, turn back for the nearest one.
	var aim: Vector2 = positions[i] + forward * look
	if ship.course.order == Order.ESCORT:
		aim = _formation(i)
	var done: bool = ship.course.seek(_field, aim, _captain, _claims, targets, _player, _scans)
	_scans -= ship.course.scanned
	if not done:
		return
	var cell: int = ship.course.cell
	if cell < 0:
		ship.think = RULES.think_seconds
		return
	targets[i] = _field.cell_center(_field.cell_of_index(cell))
	_claims[i] = _field.chunk_of_index(cell)


func _sail(i: int, ship: Ship, goal: Vector2, stop: float, delta: float) -> bool:
	var to: Vector2 = goal - positions[i]
	var distance: float = to.length()
	if distance <= stop:
		return true
	var speed: float = _book.speed(i) * _book.speed_factor(i, distance)
	var travel: float = speed * delta
	ship.heading = lerp_angle(ship.heading, atan2(-to.x, -to.y), minf(delta / RULES.think_seconds, 1.0))
	positions[i] = positions[i].move_toward(goal, minf(travel, distance - stop))
	return travel >= distance - stop


func _haul(i: int, ship: Ship, delta: float) -> void:
	ship.sweep -= delta
	ship.capacity += delta * _book.rate(i) * _book.rate_factor(i, ship.density)
	var limit: int = mini(floori(ship.capacity), _takes)
	if ship.sweep > 0.0 or limit <= 0 or _scans <= 0:
		return
	var course: Search = ship.course
	var at: Vector2 = positions[i]
	var done: bool = course.sweep(_field, at, ship.radius, _captain, _player, _scans, limit)
	_scans -= course.scanned
	var caught: int = course.types.size()
	if caught > 0:
		_takes -= caught
		ship.capacity -= caught
		landed[i] += caught
		_book.credit(i, caught)
		# Like deckhands, explicitly count our own catch and ask for base
		# value. Weight zero alone would still inherit the captain's combo.
		GameState.count_collected(caught)
		_big.haul(course.types, Vector3(at.x, 0.0, at.y), &"fleet", 0.0, 1.0)
	if done or _field.remaining == 0:
		_release(i, ship)
	elif ship.capacity < 1.0:
		ship.sweep += RULES.sweep_seconds
