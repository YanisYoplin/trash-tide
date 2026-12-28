extends RefCounted
## One Channel Cutter shot. Lock the lane to the water at launch, not the
## moving ship. Finish each row before the next so a capped shot still opens
## a route from the boat. Only the cells on the edges need per-piece maths.

var start: Vector2
var direction: Vector2
var distance: float
var radius: float
var front: float = 0.0
var taken: int = 0
var _limit: int
var _seconds: float
var _elapsed: float = 0.0
var _cells := PackedInt64Array()
var _next: int = 0


## The crosshair can ask about a lane without making a list or touching the
## running shot. Only the click sorts cells; it never sorts individual pieces.
func has_target(field: TrashField, from: Vector2, to: Vector2, width_radius: float) -> bool:
	return _scan(field, from, to, width_radius, true)


func launch(field: TrashField, from: Vector2, to: Vector2, tool: CleanupTool) -> bool:
	start = from
	direction = from.direction_to(to)
	distance = minf(from.distance_to(to), tool.reach())
	radius = tool.area_radius()
	_limit = tool.max_pieces()
	_seconds = tool.def.strike_time
	_elapsed = 0.0
	front = 0.0
	taken = 0
	_next = 0
	_cells.clear()
	if distance <= 0.0 or radius <= 0.0:
		return false
	return _scan(field, from, from + direction * distance, radius, false)


func _scan(field: TrashField, from: Vector2, to: Vector2, r: float, probe: bool) -> bool:
	var axis: Vector2 = from.direction_to(to)
	var length: float = from.distance_to(to)
	var side: Vector2 = axis.orthogonal().abs() * r
	var lo: Vector2 = from.min(to) - side
	var hi: Vector2 = from.max(to) + side
	var first: Vector2i = field.world_to_cell(lo.x, lo.y).max(Vector2i.ZERO)
	var last: Vector2i = field.world_to_cell(hi.x, hi.y).min(Vector2i.ONE * (field.size - 1))
	# Half the cell's span when projected onto either axis of the lane.
	var margin: float = field.cell_size * (absf(axis.x) + absf(axis.y)) * 0.5
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var i: int = z * field.size + x
			if field.count[i] == 0:
				continue
			var offset: Vector2 = field.cell_center(Vector2i(x, z)) - from
			var along: float = axis.dot(offset)
			var across: float = absf(axis.cross(offset))
			if along <= -margin or along >= length + margin or across >= r + margin:
				continue
			var whole: bool = along >= margin and along <= length - margin and across <= r - margin
			# A glancing shot with no actual target shouldn't spend a cooldown.
			if not whole and (probe or _cells.is_empty()) and _edge_mask(field, i, from, axis, length, r) == 0:
				continue
			if probe:
				return true
			# Sort by distance along the route (millimetres), then cell. Store
			# the whole-cell shortcut alongside the index in the low 32 bits.
			_cells.append((int(maxf(along, 0.0) * 1000.0) << 32) | (i << 1) | int(whole))
	if probe:
		return false
	_cells.sort()
	return not _cells.is_empty()


static func _edge_mask(field: TrashField, i: int, from: Vector2, axis: Vector2, length: float, r: float) -> int:
	var bits: int = field.alive[i]
	var inside: int = 0
	for slot: int in TrashField.SLOTS:
		if (bits >> slot) & 1 == 0:
			continue
		var offset: Vector2 = field.slot_position(i, slot) - from
		var along: float = axis.dot(offset)
		if along >= 0.0 and along <= length and absf(axis.cross(offset)) <= r:
			inside |= 1 << slot
	return inside


## The visible wave waits for the real clear if the shared budget runs low.
## A drone, crew member or other tool may have got there first: only count
## live pieces, never the contents of the lane at launch.
func step(field: TrashField, delta: float, budget: int, types: PackedInt32Array, keys: PackedInt32Array) -> void:
	if is_done():
		return
	_elapsed += delta
	front = distance * minf(_elapsed / _seconds, 1.0) if _seconds > 0.0 else distance
	while _next < _cells.size():
		var key: int = _cells[_next]
		var along: float = minf(float(key >> 32) / 1000.0, distance)
		if along > front:
			break
		if budget <= 0:
			front = along
			break
		var i: int = (key & TrashField.MASK32) >> 1
		var want: int = mini(_limit - taken, budget)
		var got: int = 0
		if key & 1:
			got = field.take_from_cell(i, start, INF, want, types, keys)
		else:
			var bits: int = _edge_mask(field, i, start, direction, distance, radius)
			for slot: int in TrashField.SLOTS:
				if (bits >> slot) & 1 == 0:
					continue
				types.append(field.remove_piece(i, slot))
				keys.append(i * TrashField.SLOTS + slot)
				got += 1
				if got == want:
					break
		taken += got
		budget -= got
		if taken >= _limit:
			front = along
			break
		if got < want or field.count[i] == 0:
			_next += 1


func is_done() -> bool:
	return taken >= _limit or (front >= distance and _next >= _cells.size())
