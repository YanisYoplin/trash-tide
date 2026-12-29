extends Node3D
## A shared follow-up to eligible catches. Only feed() can arm the
## coil. A jump pays for live trash, never a planned amount or another charge.

const Rules = preload("res://scripts/resources/StormCoilDef.gd")
const DEF: Rules = preload("res://data/storm_coil.tres")
const BOLT: Shader = preload("res://shaders/storm_coil.gdshader")

var pieces_collected: int = 0
var strikes: int = 0

var _big: BigTools
var _stored: int = 0
var _latest := Vector2.ZERO
var _armed: bool = false
var _origin := Vector2.ZERO
var _left: int = 0
var _step: int = 0
var _wait: float = 0.0
var _job: ClearJob
var _types := PackedInt32Array()
var _keys := PackedInt32Array()
var _bolts: Array[MeshInstance3D] = []
var _ages := PackedFloat32Array()


func setup(big: BigTools) -> void:
	name = "StormCoil"
	_big = big
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Reuse one strip per overlapping flash. The shader folds its fourteen
	# segments into a different zigzag each time, without rebuilding the mesh.
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.subdivide_depth = 13
	var mat := ShaderMaterial.new()
	mat.shader = BOLT
	for i: int in ceili(DEF.bolt_seconds / DEF.jump_seconds):
		var bolt := MeshInstance3D.new()
		bolt.name = "Arc%d" % i
		bolt.mesh = strip
		bolt.material_override = mat
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.visible = false
		add_child(bolt)
		_bolts.append(bolt)
		_ages.append(0.0)
	set_process(false)


func _cost() -> int:
	return maxi(1, roundi(GameState.progress.stat(&"arc_charge", 600.0)))


func charge() -> float:
	if _stored == 0 or GameState.progress == null:
		return 0.0
	return minf(1.0, float(_stored) / float(_cost()))


## One ship-wide charge. The captain and deckhands contribute actual catches,
## never button presses, other automated machines or lightning itself.
func feed(where: Vector3, pieces: int) -> void:
	if pieces <= 0 or _big == null or not GameState.simulation_running():
		return
	if GameState.progress == null or GameState.progress.stat(&"storm_coil", 0.0) <= 0.0:
		return
	_latest = Vector2(where.x, where.z)
	var cost: int = _cost()
	# At most one armed shot, plus a partial refill. A giant laser can't leave
	# a backlog of free-running chains after the captain stops collecting.
	_stored += pieces
	if _stored >= cost:
		_stored = cost + _stored % cost
		_armed = true
		set_process(true)


func _process(delta: float) -> void:
	if _big == null or not GameState.simulation_running():
		return
	var glowing: bool = _fade(delta)
	_wait = maxf(0.0, _wait - delta)
	if _job == null and _wait > 0.0:
		return
	if _job == null and _left == 0 and not _armed:
		set_process(glowing)
		return
	var field: TrashField = _big.field
	var budget: int = _big.late.pieces_per_frame - field.pending_removed.size()
	if budget <= 0:
		return
	if _job == null:
		if _left == 0:
			_origin = _latest
			_left = roundi(GameState.progress.stat(&"storm_coil", 0.0))
			_step = 0
			_armed = false
		var target: Vector2 = _target(field, GameState.progress.stat(&"arc_reach", 18.0))
		if target == Vector2.INF or _left <= 0:
			# Keep an unused charge but don't keep searching while idle. A
			# new real catch will give the coil a fresh place to try from.
			_left = 0
			_wait = DEF.rest_seconds
			return
		if _step == 0:
			_stored = maxi(0, _stored - _cost())
		var limit: int = roundi(GameState.progress.stat(&"arc_load", 80.0))
		_job = ClearJob.new(field, target, DEF.patch_radius, limit, &"storm_coil")
		_left -= 1
		_wait = DEF.jump_seconds if _left > 0 else DEF.rest_seconds
	_types.clear()
	_keys.clear()
	var first: bool = _job.taken == 0
	var n: int = _job.step(field, budget, _types, _keys)
	if n > 0:
		var at: Vector3 = _surface(_job.center)
		if first:
			_zap(_surface(_origin), at)
			_origin = _job.center
			_step += 1
			strikes += 1
		pieces_collected += n
		_big.haul(_types, at, &"storm_coil", 0.0)
	if _job.is_done():
		_job = null


## Score only occupied cells in this hop's circle. Prefer thick patches about
## one visible jump away, but still reach a lone bottle on either side of it.
## No whole-ocean query, per-piece scan or sort of distant candidates.
func _target(field: TrashField, reach: float) -> Vector2:
	var lo: Vector2i = field.world_to_cell(_origin.x - reach, _origin.y - reach).max(Vector2i.ZERO)
	var hi: Vector2i = field.world_to_cell(_origin.x + reach, _origin.y + reach).min(Vector2i.ONE * (field.size - 1))
	var best := Vector2.INF
	var high: float = 0.0
	var reach_sq: float = reach * reach
	var spread_sq: float = DEF.patch_radius * DEF.patch_radius
	for z: int in range(lo.y, hi.y + 1):
		var dz: float = field.origin.y + (float(z) + 0.5) * field.cell_size - _origin.y
		for x: int in range(lo.x, hi.x + 1):
			var amount: int = field.count[z * field.size + x]
			if amount == 0 or float(amount) <= high:
				continue
			var dx: float = field.origin.x + (float(x) + 0.5) * field.cell_size - _origin.x
			var d2: float = dx * dx + dz * dz
			if d2 > reach_sq:
				continue
			var gap: float = sqrt(d2) - DEF.preferred_jump
			var score: float = float(amount) / (1.0 + gap * gap / spread_sq)
			if score > high:
				high = score
				best = field.cell_center(Vector2i(x, z))
	return best


func _surface(p: Vector2) -> Vector3:
	return Vector3(p.x, WaveMath.height_at(p.x, p.y, WaveMath.shader_time), p.y)


func _zap(from: Vector3, to: Vector3) -> void:
	var i: int = strikes % _bolts.size()
	var bolt: MeshInstance3D = _bolts[i]
	var span: Vector3 = to - from
	bolt.global_position = (from + to) * 0.5 + Vector3.UP * DEF.spark_height
	# Culling must use the folded ribbon's bounds, not the unit plane.
	bolt.custom_aabb = AABB(-span * 0.5, Vector3.ZERO).expand(span * 0.5).grow(6.0)
	bolt.set_instance_shader_parameter(&"span", span)
	bolt.set_instance_shader_parameter(&"spark", float(strikes))
	bolt.set_instance_shader_parameter(&"age", 0.0)
	_ages[i] = 0.0
	bolt.visible = true
	if _big.juice != null:
		_big.juice.pulse_ring(to, DEF.patch_radius, true)
		if _big.juice.fx != null:
			_big.juice.fx.flash(to + Vector3.UP * DEF.spark_height, DEF.flash_size, Color("56efff"))
	if _step == 0:
		AudioBus.play(&"magnet_pulse", 0.0, DEF.pulse_db)
	# Real sparks, crackling where the bolt lands. The game picks any of the
	# twelve at any pitch and never quite on the beat, so a long chain sounds like
	# lightning and not like a song (YanisYoplin's wish: no tunes in the gear).
	AudioBus.play_soon_at(randf() * DEF.zap_late, &"zap", to)


func _fade(delta: float) -> bool:
	var glowing: bool = false
	for i: int in _bolts.size():
		var bolt: MeshInstance3D = _bolts[i]
		if not bolt.visible:
			continue
		_ages[i] += delta
		if _ages[i] >= DEF.bolt_seconds:
			bolt.visible = false
		else:
			bolt.set_instance_shader_parameter(&"age", _ages[i] / DEF.bolt_seconds)
			glowing = true
	return glowing
