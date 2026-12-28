extends Node3D
## A passive Ocean+ fitting. Steering chooses the lane; once launched the
## wave keeps its heading even if the captain turns or aims another tool.

const Rules = preload("res://scripts/resources/BowBreakerDef.gd")
const DEF: Rules = preload("res://data/bow_breaker.tres")
const WAVE_SHADER: Shader = preload("res://shaders/bow_breaker.gdshader")

var pieces_collected: int = 0
var waves: int = 0

var _big: BigTools
var _boat: Boat
var _crest := MeshInstance3D.new()
var _foam := ShaderMaterial.new()
var _wait: float = 0.0
var _origin: Vector2
var _ahead: Vector2
var _reach: float
var _front: float
var _elapsed: float
var _limit: int
var _taken: int
var _next: int
var _cells := PackedInt64Array()
var _types := PackedInt32Array()
var _keys := PackedInt32Array()


func setup(big: BigTools, boat: Boat) -> void:
	name = "BowBreaker"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_big = big
	_boat = boat
	# One reusable crest. Never borrow the manual tool's preview or material.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 32
	plane.subdivide_depth = 16
	_foam.shader = WAVE_SHADER
	_crest.name = "Crest"
	_crest.mesh = plane
	_crest.material_override = _foam
	_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crest.extra_cull_margin = 8.0 # The shader curls the tail behind this plane.
	_crest.visible = false
	add_child(_crest)


func _process(delta: float) -> void:
	if _boat == null or not _boat.sailing_ok():
		return
	_wait = maxf(_wait - delta, 0.0)
	if _crest.visible:
		_advance(delta)
		return
	# Read the sail the Boat actually applied, including Cruise Control and
	# Trash Seeker. Speed alone would miss a bow jammed against a solid wall.
	if _wait > 0.0 or (_boat.throttle < DEF.min_throttle and not _boat.is_boosting()):
		return
	var p: Progress = GameState.progress
	_limit = roundi(p.stat(&"bow_breaker", 0.0))
	if _limit <= 0 or _big.field.remaining == 0:
		return
	_reach = p.stat(&"bow_range", DEF.base_range)
	if not _launch():
		_wait = DEF.retry_seconds # Empty water never spends a full reload.
		return
	_wait = p.stat(&"bow_reload", DEF.base_reload)


func _launch() -> bool:
	var d: BoatDef = _boat.boat_def
	var pos: Vector3 = _boat.global_position
	_ahead = Vector2(-sin(_boat.heading), -cos(_boat.heading))
	_origin = Vector2(pos.x, pos.z) + _ahead * (d.waterline_half_length - d.waterline_center_offset)
	# The collision bow sits a little behind the painted one (more with
	# Narrow Keel). Start there so the very cell stopping us gets swept too.
	var nose: float = 0.0
	for point: Vector2 in _boat.footprint():
		nose = maxf(nose, -point.y)
	_scan(nose - (d.waterline_half_length - d.waterline_center_offset), d.waterline_half_width)
	if _cells.is_empty():
		return false
	_front = 0.0
	_elapsed = 0.0
	_next = 0
	_taken = 0
	waves += 1
	var size := Vector3(d.waterline_half_width * 2.0, 1.0, 1.0)
	_crest.global_transform = Transform3D(Basis(Vector3.UP, _boat.heading).scaled_local(size),
			Vector3(_origin.x, 0.0, _origin.y))
	_foam.set_shader_parameter(&"travel", _front)
	_crest.visible = true
	AudioBus.play(&"perk_whoosh")
	return true


## A partly cleared cell still stops the boat. Include every cell touching
## the hull's width, ordered by distance ahead (millimetres, then cell ID).
func _scan(start: float, radius: float) -> void:
	var field: TrashField = _big.field
	var side: Vector2 = _ahead.orthogonal().abs() * radius
	var a: Vector2 = _origin + _ahead * start
	var b: Vector2 = _origin + _ahead * _reach
	var lo: Vector2 = a.min(b) - side
	var hi: Vector2 = a.max(b) + side
	var first: Vector2i = field.world_to_cell(lo.x, lo.y).max(Vector2i.ZERO)
	var last: Vector2i = field.world_to_cell(hi.x, hi.y).min(Vector2i.ONE * (field.size - 1))
	var margin: float = field.cell_size * (absf(_ahead.x) + absf(_ahead.y)) * 0.5
	_cells.clear()
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var i: int = z * field.size + x
			if field.count[i] == 0:
				continue
			var offset: Vector2 = field.cell_center(Vector2i(x, z)) - _origin
			var along: float = offset.dot(_ahead)
			if along < start - margin or along > _reach or absf(offset.cross(_ahead)) > radius + margin:
				continue
			_cells.append((int(maxf(0.0, along) * 1000.0) << 32) | i)
	_cells.sort()


func _advance(delta: float) -> void:
	var field: TrashField = _big.field
	_elapsed += delta
	_front = minf(_reach, _front + DEF.metres_per_second * delta)
	# Spread even a point-blank hit over a visible burst. Don't race past a
	# partially eaten row when another machine uses up this frame's budget.
	var allowance: int = floori(_limit * minf(1.0, _elapsed / DEF.min_travel_seconds))
	var budget: int = mini(allowance - _taken, _big.late.pieces_per_frame - field.pending_removed.size())
	_types.clear()
	_keys.clear()
	while _next < _cells.size():
		var key: int = _cells[_next]
		var along: float = float(key >> 32) / 1000.0
		if along > _front:
			break
		var i: int = key & TrashField.MASK32
		if budget > 0 and field.count[i] > 0:
			budget -= field.take_from_cell(i, _origin, INF, budget, _types, _keys)
		if field.count[i] > 0:
			_front = along
			break
		_next += 1
	var at: Vector2 = _origin + _ahead * _front
	var where := Vector3(at.x, 0.0, at.y)
	_crest.global_position = where
	_foam.set_shader_parameter(&"travel", _front)
	where += WaveMath.displacement(at.x, at.y, WaveMath.shader_time)
	if not _types.is_empty():
		_taken += _types.size()
		pieces_collected += _types.size()
		_big.haul(_types, where, &"bow_breaker", 0.0)
	if field.remaining == 0 or _taken >= _limit or (_next == _cells.size() and _elapsed >= DEF.min_travel_seconds):
		_crest.visible = false
		if _taken > 0 and _big.juice != null:
			_big.juice.splash(where, DEF.splash_strength)
