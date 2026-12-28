extends Node3D
## The Wake Net tows two strips *outside* the stern, not a circle around the
## boat. Skim one bank or thread a channel: the same winch serves both sides.

const Rig = preload("res://scripts/entities/WakeNetRig.gd")

var _boat: Boat
var _field: TrashField
var _big: BigTools
var _late: LateGameDef
var _juice: Juice
var _tool: ToolDef
var _rig: Rig
var _width: float
var _rate: float
var _elapsed: float = 0.0
var _fraction: float = 0.0
var _splash_wait: float = 0.0
var _port_first: bool = true
var _port := PackedInt32Array()
var _starboard := PackedInt32Array()
var _types := PackedInt32Array()
var pieces_collected: int = 0


func setup(late: LateGameDef, field: TrashField, boat: Boat, big_tools: BigTools, juice: Juice) -> void:
	name = "WakeNet"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_late = late
	_field = field
	_boat = boat
	_big = big_tools
	_juice = juice
	visible = false
	refresh()


## Purchases, loading a voyage and changing hulls all use this same fitting.
func refresh() -> void:
	var p: Progress = GameState.progress
	_tool = p.tool_of_kind(&"wake_net")
	if _tool == null or _boat.boat_def.tier < _tool.min_boat_tier:
		_tool = null
		_stow()
		return
	_width = _tool.area_radius * p.stat(&"wake_width", 1.0)
	_rate = float(_tool.pieces_per_action) * p.stat(&"wake_rate", 1.0)
	if _rig == null:
		_rig = Rig.new()
		add_child(_rig)
		_port.resize(_late.pieces_per_frame)
		_starboard.resize(_late.pieces_per_frame)


func _stow() -> void:
	visible = false
	_elapsed = 0.0
	_fraction = 0.0


func _process(_delta: float) -> void:
	if visible:
		_rig.place(_boat.get_global_transform_interpolated(), _boat.boat_def, _width, _tool.reach)


func _physics_process(delta: float) -> void:
	if _tool == null:
		return
	_splash_wait -= delta
	if not _boat.sailing_ok() or _boat.velocity.length() < _late.wake_min_speed:
		if visible:
			_stow()
		return
	visible = true
	_elapsed += delta
	if _elapsed < _tool.cooldown:
		return
	_elapsed -= _tool.cooldown
	# Carry just the fractional piece (22.5 becomes 22, then 23). Empty
	# water never stores a burst of extra pulling power for the next bank.
	_fraction += _rate * _tool.cooldown
	var budget: int = mini(floori(_fraction), _late.pieces_per_frame)
	_fraction -= floorf(_fraction)
	if budget <= 0 or _field.remaining == 0:
		return
	var right := Vector2.RIGHT.rotated(-_boat.heading)
	var aft := Vector2(-right.y, right.x)
	var pos: Vector3 = _boat.global_position
	var stern := Vector2(pos.x, pos.z) + aft * _boat.boat_def.hull_half_length
	# At Nitro speeds the ship can move farther than the length of a net
	# in one tick. Include the water its mouth just crossed, without gaps.
	var travel: float = maxf(0.0, -_boat.velocity.dot(aft)) * _tool.cooldown
	# Never search beyond one extra net length, even after a speed spike.
	var depth: float = clampf(travel, _tool.reach, _tool.reach * 2.0)
	var left_count: int = _scan(stern, -right, aft, depth, budget, _port)
	var right_count: int = _scan(stern, right, aft, depth, budget, _starboard)
	if left_count + right_count > 0:
		_reel(left_count, right_count, budget)


## Bound the search to one rotated net. The grid is flat: tilting the ship,
## dipping underwater or bobbing over a crest can't change which pieces fit.
func _scan(stern: Vector2, out: Vector2, aft: Vector2, depth: float, limit: int,
		keys: PackedInt32Array) -> int:
	var half := Vector2(_width, depth) * 0.5
	var center: Vector2 = stern + out * (_boat.boat_def.hull_half_width + half.x) + aft * half.y
	var extent: Vector2 = out.abs() * half.x + aft.abs() * half.y
	var lo: Vector2i = _field.world_to_cell(center.x - extent.x, center.y - extent.y).max(Vector2i.ZERO)
	var hi: Vector2i = _field.world_to_cell(center.x + extent.x, center.y + extent.y).min(Vector2i.ONE * (_field.size - 1))
	var margin: float = _field.cell_size * (absf(out.x) + absf(out.y)) * 0.5
	var n: int = 0
	for z: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var cell := Vector2i(x, z)
			var i: int = _field.index_of(cell)
			var bits: int = _field.alive[i]
			if bits == 0:
				continue
			# Check individual positions only at the edges of the net.
			var offset: Vector2 = _field.cell_center(cell) - center
			var edge: float = maxf(absf(offset.dot(out)) - half.x, absf(offset.dot(aft)) - half.y)
			if edge > margin:
				continue
			for slot: int in TrashField.SLOTS:
				if (bits >> slot) & 1 == 0:
					continue
				if edge > -margin:
					var point: Vector2 = _field.slot_position(i, slot) - center
					if absf(point.dot(out)) > half.x or absf(point.dot(aft)) > half.y:
						continue
				keys[n] = i * TrashField.SLOTS + slot
				n += 1
				if n >= limit:
					return n
	return n


## Alternate picks until one side runs dry. The busy side gets all the spare
## capacity. Only successful removals make it into the Recycler's bulk lane.
func _reel(left_count: int, right_count: int, budget: int) -> void:
	var left: int = 0
	var right: int = 0
	var at := Vector3.ZERO
	_types.clear()
	while left + right < mini(budget, left_count + right_count):
		var key: int
		if right == right_count or (left < left_count and _port_first):
			key = _port[left]
			left += 1
		else:
			key = _starboard[right]
			right += 1
		_port_first = not _port_first
		var i: int = _field.cell_index_of_key(key)
		var slot: int = key % TrashField.SLOTS
		var ty: int = _field.remove_piece(i, slot)
		if ty >= 0:
			if _types.is_empty():
				at = _field.slot_world_position(i, slot)
				at += WaveMath.displacement(at.x, at.z, WaveMath.sim_time)
			_types.append(ty)
	if _types.is_empty():
		return
	pieces_collected += _types.size()
	_big.haul(_types, at, _tool.kind, _tool.combo_weight)
	if _juice != null and _splash_wait <= 0.0:
		# The pooled spray already plays a small positional splash.
		_juice.splash(at, _late.wake_splash_strength)
		_splash_wait = _late.wake_splash_gap
