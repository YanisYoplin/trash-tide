extends RefCounted
## One ship's course. Use the field's live chunk totals to choose a bank,
## then inspect just that bank. Searches and net sweeps can both pause at
## the budget boundary. Neither keeps a copy of the ocean or owns any trash.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const Order = FleetLog.Order
const RULES = FleetLog.RULES
const Cast = preload("res://scripts/systems/CrewCast.gd")

var order: int = Order.DOCK
var cell: int = -1
var scanned: int = 0
var types := PackedInt32Array()
var _zone: Rect2i
var _rejected := PackedByteArray()
var _aim: Vector2
var _chunk: int = -1
var _box: Rect2i
var _cursor: int = 0
var _best: int = -1
var _cost: float = INF
var _net: int = 0


func reset(field: TrashField, next_order: int) -> void:
	order = next_order
	cell = -1
	_chunk = -1
	_net = 0
	_rejected.resize(field.chunk_counts.size())
	_rejected.fill(0)
	_zone = Rect2i(Vector2i.ZERO, Vector2i.ONE * field.size)
	# North on the map is -Z. Clip BOTH navigation and the net to the
	# assigned rectangle, including chunks that straddle the dividing line.
	if order >= Order.NORTH_WEST and order <= Order.SOUTH_EAST:
		var half: int = field.size >> 1
		var east: bool = order == Order.NORTH_EAST or order == Order.SOUTH_EAST
		var south: bool = order == Order.SOUTH_WEST or order == Order.SOUTH_EAST
		_zone.position = Vector2i(half if east else 0, half if south else 0)
		_zone.size = Vector2i(field.size - half if east else half, field.size - half if south else half)


func allowed(field: TrashField, point: Vector2, captain: Vector2) -> bool:
	if order == Order.ESCORT:
		return point.distance_squared_to(captain) <= RULES.escort_distance * RULES.escort_distance
	return _zone.has_point(field.world_to_cell(point.x, point.y))


## Pick a chunk. One chunk of travel in the score keeps the preferences
## meaningful even when standing right on the edge of a different bank.
## Prefer unclaimed work, but let several ships share the final patch.
func _choose(field: TrashField, captain: Vector2, claims: PackedInt32Array) -> int:
	var side: int = field.chunks_per_side
	var span: float = field.cell_size * field.chunk_size
	var eye: Vector2 = (_aim - field.origin) / span - Vector2.ONE * 0.5
	var bounds: Rect2i = _zone
	if order == Order.ESCORT:
		var r: float = RULES.escort_distance
		var lo: Vector2i = field.world_to_cell(captain.x - r, captain.y - r)
		var hi: Vector2i = field.world_to_cell(captain.x + r, captain.y + r)
		bounds = bounds.intersection(Rect2i(lo, hi - lo + Vector2i.ONE))
	if not bounds.has_area():
		return -1
	var first: int = field.chunk_of_index(field.index_of(bounds.position))
	var last: int = field.chunk_of_index(field.index_of(bounds.end - Vector2i.ONE))
	var winner: int = -1
	var cheapest: float = INF
	@warning_ignore("integer_division")
	for z: int in range(first / side, last / side + 1):
		var dz2: float = (z - eye.y) * (z - eye.y)
		for x: int in range(first % side, last % side + 1):
			var chunk: int = z * side + x
			var pieces: int = field.chunk_counts[chunk]
			if pieces == 0 or _rejected[chunk] != 0:
				continue
			var cost: float = 1.0 + dz2 + (x - eye.x) * (x - eye.x)
			if order == Order.DENSE:
				cost /= float(pieces * pieces)
			elif order == Order.STRAYS:
				cost *= pieces
			if cost >= cheapest:
				continue
			if claims.has(chunk):
				cost *= RULES.separation * RULES.separation / (field.cell_size * field.cell_size)
			if cost < cheapest:
				winner = chunk
				cheapest = cost
	return winner


## True when finished (cell == -1 means rest before trying again). A chunk
## full of protected catches must not keep us from finding the next one.
func seek(field: TrashField, aim: Vector2, captain: Vector2, claims: PackedInt32Array,
		targets: PackedVector2Array, player: PlayerControl, budget: int) -> bool:
	scanned = 0
	if _chunk < 0:
		_aim = aim
		_chunk = _choose(field, captain, claims)
		if _chunk < 0:
			_rejected.fill(0)
			return true
		_box = field.chunk_rect(_chunk).intersection(_zone)
		_cursor = 0
		_best = -1
		_cost = INF
	var end: int = mini(_box.get_area(), _cursor + budget)
	var gap2: float = RULES.separation * RULES.separation
	var span: float = field.chunk_size * field.cell_size
	var area: float = span * span
	for j: int in range(_cursor, end):
		@warning_ignore("integer_division")
		var c: Vector2i = _box.position + Vector2i(j % _box.size.x, j / _box.size.x)
		var index: int = field.index_of(c)
		var n: int = field.count[index]
		if n == 0:
			continue
		var point: Vector2 = field.cell_center(c)
		if order == Order.ESCORT and not allowed(field, point, captain):
			continue
		var cost: float = point.distance_squared_to(_aim)
		# Within a bank, put the requested kind of catch first, then travel.
		if order == Order.DENSE:
			cost += (TrashField.SLOTS - n) * area
		elif order == Order.STRAYS:
			cost += (n - 1) * area
		if cost >= _cost:
			continue
		for goal: Vector2 in targets:
			if goal.is_finite():
				cost += maxf(0.0, gap2 - goal.distance_squared_to(point))
		if cost < _cost and _available(field, index, player):
			_cost = cost
			_best = index
	scanned = end - _cursor
	_cursor = end
	if end < _box.get_area():
		return false
	_rejected[_chunk] = 1
	_chunk = -1
	if _best < 0 or field.count[_best] == 0:
		return false
	cell = _best
	_rejected.fill(0)
	return true


static func _reserved(player: PlayerControl, piece: Vector2i) -> bool:
	if player == null:
		return false
	if piece == player.hovered() or player._pending.has(piece):
		return true
	for job: PlayerControl.CraneJob in player._crane_jobs:
		if job.targets.has(piece):
			return true
	return false


static func _available(field: TrashField, index: int, player: PlayerControl) -> bool:
	var bits: int = field.alive[index]
	for slot: int in TrashField.SLOTS:
		if (bits >> slot) & 1 and not _reserved(player, Vector2i(index, slot)):
			return true
	return false


## Work outwards from the ship. Resume at the last partially emptied cell
## rather than rechecking hundreds of empty cells on each pull of a wide net.
## True means this station is finished. Only successful removals enter types.
func sweep(field: TrashField, at: Vector2, radius: float, captain: Vector2,
		player: PlayerControl, budget: int, limit: int) -> bool:
	types.clear()
	scanned = 0
	var width: int = ceili(radius / field.cell_size) * 2 + 1
	var origin_cell: Vector2i = field.world_to_cell(at.x, at.y)
	var slack: float = field.cell_size * sqrt(0.5)
	while _net < width * width and scanned < budget:
		var c: Vector2i = origin_cell + Cast._offset(_net)
		_net += 1
		scanned += 1
		if not _zone.has_point(c):
			continue
		var index: int = field.index_of(c)
		var bits: int = field.alive[index]
		if bits == 0:
			continue
		var center: Vector2 = field.cell_center(c)
		var dist: float = at.distance_to(center)
		if dist > radius + slack or (order == Order.ESCORT and not allowed(field, center, captain)):
			continue
		for slot: int in TrashField.SLOTS:
			if (bits >> slot) & 1 == 0:
				continue
			if dist + slack > radius and at.distance_squared_to(field.slot_position(index, slot)) > radius * radius:
				continue
			if _reserved(player, Vector2i(index, slot)):
				continue
			var ty: int = field.remove_piece(index, slot)
			if ty >= 0:
				types.append(ty)
			if types.size() >= limit:
				if field.count[index] > 0:
					_net -= 1
				return false
	return _net >= width * width
