extends RefCounted
## A deckhand searches outwards in square rings from the rail. Visit a limited
## number of cells and live slots at once, even in a sea full of non-metal.
## A long search can resume at the next cell. No sorting the whole catchment.

const RULES: CrewDef = preload("res://data/crew.tres")
const MISS := Vector2i(-1, -1)

var tool: CleanupTool
var rail: Vector2
var outward: Vector2
var aim := Vector2.ZERO
var cursor: int = 0
var types := PackedInt32Array()
var keys := PackedInt32Array()

# A large strike can span ticks. Keep only the search position, never a
# promise to pay for a piece that another tool might take in the meantime.
var continuing: bool = false
var mesh_radius: float = 0.0
var _next_cell: int = 0
var _left: int = 0
var _mesh: bool = false
var _scooped: bool = false
var _radius: float = 0.0
var _reach: float = 0.0


## Re-centre the fishing line on the side of the hull, not the deckhand's
## boots. A wider ship mustn't use up all of the reach before touching water.
func place(boat: BoatDef, feet: Vector3, at: Vector3, heading: float) -> void:
	var side: float = signf(feet.x)
	outward = Vector2(side, 0.0).rotated(-heading)
	var edge: float = maxf(absf(feet.x), boat.waterline_half_width)
	rail = HullShape.to_world(Vector2(side * edge, feet.z), at.x, at.z, heading)


## Returns true for a viable aim (search), or for a real catch (strike).
## Only a successful remove_piece can put a piece in the payout list.
func scan(field: TrashField, strike: bool, hovered: Vector2i, pending: Array[Vector2i],
		budget: int = RULES.pieces_per_tick, perks: PerksDef = null) -> bool:
	types.clear()
	keys.clear()
	mesh_radius = 0.0
	if not continuing:
		_reach = RULES.reach(tool)
		_radius = tool.area_radius()
		_next_cell = 0
		_mesh = false
		_scooped = false
		_left = RULES.capacity(tool) if strike else 1
	var reach: float = _reach
	var radius: float = _radius
	if _mesh:
		mesh_radius = radius
	var cone: bool = tool.def.area == ToolDef.Area.CONE
	var center: Vector2 = aim if strike else rail
	# During a vacuum gulp, spiral out from the aimed piece, not the apex:
	# even a distant target is checked before this tick's budget runs out.
	var span: float = reach if not strike or cone else radius
	# Once the last piece is gone, don't keep searching empty rings.
	if field.remaining == 0:
		continuing = false
		cursor = 0
		return false
	var ring: int = ceili(span / field.cell_size)
	var width: int = ring * 2 + 1
	var end: int = width * width
	var home: Vector2i = field.world_to_cell(center.x, center.y)
	var facing: Vector2 = (aim - rail).normalized()
	var spread: float = cos(tool.cone_half_angle())
	var slots: int = RULES.slots_per_search
	var first: int = _next_cell if strike else cursor
	continuing = false
	var last: int = mini(first + RULES.cells_per_search, end)
	var slack: float = field.cell_size * sqrt(0.5)
	for j: int in range(first, last):
		if slots <= 0:
			last = j
			break
		var c: Vector2i = home + _offset(j)
		if not field.in_bounds(c):
			continue
		var cell: int = field.index_of(c)
		var bits: int = field.alive[cell]
		if bits == 0:
			continue
		var middle: Vector2 = field.cell_center(c)
		if (middle - rail).dot(outward) < -slack or middle.distance_to(rail) > reach + slack:
			continue
		for s: int in TrashField.SLOTS:
			if (bits >> s) & 1 == 0:
				continue
			slots -= 1
			if (_mesh or tool.def.metal_only) and not field.types[field.slot_type(cell, s)].is_metal:
				continue
			var point: Vector2 = field.slot_position(cell, s)
			var offset: Vector2 = point - rail
			if offset.dot(outward) < 0.0 or offset.length_squared() > reach * reach:
				continue
			if strike:
				if cone and offset.normalized().dot(facing) < spread:
					continue
				if not cone and point.distance_squared_to(aim) > radius * radius:
					continue
			var piece := Vector2i(cell, s)
			if piece == hovered or pending.has(piece):
				continue # Let the captain finish their reach first.
			if not strike:
				aim = point
				cursor = 0
				return true
			var ty: int = field.remove_piece(cell, s)
			if ty >= 0:
				types.append(ty)
				keys.append(cell * TrashField.SLOTS + s)
				_scooped = true
				_left -= 1
				if _left == 0:
					_finish_sweep(perks)
					return true
				if types.size() >= budget:
					# Revisit this cell: some live slots may still be waiting.
					_next_cell = j
					continuing = true
					return true
	if not strike:
		cursor = last if last < end else 0
	elif last < end:
		_next_cell = last
		continuing = true
	else:
		_finish_sweep(perks)
	return not types.is_empty()


## Only a real scoop gets a second, metal-only pass. The new pass uses
## the same aim, the same protections for the captain and the same budget.
func _finish_sweep(perks: PerksDef) -> void:
	if _mesh or tool.def.kind != &"net" or not tool.progress.perk(Progress.PERK_NET_MAGNET):
		return
	if not _scooped or perks == null or perks.net_magnet_pieces <= 0:
		return
	_mesh = true
	_radius *= perks.net_magnet_radius
	_next_cell = 0
	_left = perks.net_magnet_pieces
	continuing = true


## Index 0 is the middle, indices 1..8 its neighbours, 9..24 the next
## ring, and so on. Walk each side once, starting at the top left.
static func _offset(i: int) -> Vector2i:
	if i == 0:
		return Vector2i.ZERO
	var r: int = floori((sqrt(float(i)) + 1.0) * 0.5)
	var side: int = 2 * r
	var k: int = i - (side - 1) * (side - 1)
	if k < side:
		return Vector2i(k - r, -r)
	if k < side * 2:
		return Vector2i(r, k - side - r)
	if k < side * 3:
		return Vector2i(r - (k - side * 2), r)
	return Vector2i(-r, r - (k - side * 3))
