class_name ToonFx
extends Node3D
## The toon effects kit (spec 14.3, 14.4): puffy cartoon smoke with curly
## tails, explosions, impact flashes, wind streaks and comic speed lines.
## Numbers live in res://data/fx.tres (FxDef).
##
## How it stays fast: every kind of effect is ONE MultiMesh (one batch) for
## the whole game. When an effect is born we write a few numbers for it (where,
## how fast, when, how long) and the GPU animates it from the game clock until
## it is gone. So 300 puffs cost the CPU nothing after they are born.
##
## Use it through Juice: `juice.fx.smoke(...)`, `juice.fx.boom(...)`...

## Smoke kinds (colors in FxDef).
enum Smoke { STEAM, SMOKE, SOOT, FIRE, DUST }

const SMOKE_SHADER: Shader = preload("res://shaders/fx_smoke.gdshader")
const SMOKE_OUTLINE_SHADER: Shader = preload("res://shaders/fx_smoke_outline.gdshader")
const CURL_SHADER: Shader = preload("res://shaders/fx_curl.gdshader")
const FLASH_SHADER: Shader = preload("res://shaders/fx_flash.gdshader")
const STREAK_SHADER: Shader = preload("res://shaders/fx_streak.gdshader")
const SPEED_LINES_SHADER: Shader = preload("res://shaders/ui/speed_lines.gdshader")

## Numbers per instance in a MultiMesh buffer: 12 transform + 4 color + 4 custom.
const STRIDE: int = 20
## A puff is a few round lobes stuck together.
const PUFF_LOBES: Array[Vector4] = [
	Vector4(0.0, 0.0, 0.0, 0.5),
	Vector4(0.32, 0.12, 0.1, 0.32),
	Vector4(-0.26, 0.16, -0.14, 0.3),
]
const PUFF_RINGS: int = 7
const PUFF_SEGMENTS: int = 11
## Points along a curl tail and along a wind streak.
const CURL_POINTS: int = 40
const STREAK_POINTS: int = 72

## One batch: a MultiMesh plus our CPU copy of its numbers.
class Batch:
	var mmi: MultiMeshInstance3D
	var buf := PackedFloat32Array()
	var count: int = 0
	var next: int = 0
	var dirty: bool = false
	## The game clock (unwrapped) when the last thing in it dies.
	var busy_until: float = -1.0

## The kit in use right now, for things that have no Juice to hand (the Recycler).
static var current: ToonFx

var def: FxDef
var _view: FirstPersonCamera
var _rig: CameraRig
var _wind: Wind
var _boat: Boat
var _puffs: Batch
var _curls: Batch
var _flashes: Batch
var _streaks: Batch
var _batches: Array[Batch] = []
var _rng := RandomNumberGenerator.new()
var _streak_timer: float = 1.0
var _gust_carry: float = 0.0
var _lines: ColorRect
var _lines_mat: ShaderMaterial
var _lines_strength: float = 0.0
var _lines_hold: float = 0.0
var _clock: float = 0.0


func setup(fx_def: FxDef, wind: Wind, boat: Boat, view: FirstPersonCamera, rig: CameraRig) -> void:
	def = fx_def
	_wind = wind
	_boat = boat
	_view = view
	_rig = rig
	_rng.seed = 90210
	top_level = true
	_puffs = _make_batch("Puffs", _puff_mesh(), _smoke_material(), def.puff_pool)
	_curls = _make_batch("Curls", _curl_mesh(), _curl_material(), def.curl_pool)
	_flashes = _make_batch("Flashes", _quad_mesh(), _flash_material(), def.flash_pool)
	_streaks = _make_batch("Streaks", _streak_mesh(), _streak_material(), def.streak_pool)
	_batches = [_puffs, _curls, _flashes, _streaks]
	_build_speed_lines()
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


# =============================================================================
# The kit
# =============================================================================

## One puff. `velocity` = how fast it is thrown (m/s, it slows down by `drag`),
## `rise` = how fast it floats up (m/s), `curl` = give it a curly tail,
## `delay` = seconds before it appears.
func puff(where: Vector3, velocity: Vector3, kind: int, size: float, life: float,
		rise: float = 0.4, drag: float = -1.0, curl: bool = false, delay: float = 0.0) -> void:
	if def == null:
		return
	if drag < 0.0:
		drag = def.puff_drag
	var seed_value: float = _rng.randf_range(0.02, 0.98)
	var bs := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
	var color := Color(velocity.x, velocity.y, velocity.z, float(kind) + seed_value)
	var custom := Color(fposmod(_now() + delay, World.WORLD_TIME_WRAP), life, rise, drag)
	_write(_puffs, Transform3D(bs, where), color, custom, life + delay)
	if curl:
		var cb := Basis.IDENTITY.scaled(Vector3.ONE * size * def.curl_scale)
		_write(_curls, Transform3D(cb, where), color, custom, life + delay)


## A little cloud of puffs: `count` puffs about `size` m across, thrown out at
## up to `speed` m/s (mostly upward), each living about `life` seconds.
func smoke(where: Vector3, kind: int, count: int, size: float, life: float,
		speed: float = 0.8, rise: float = 0.5, spread: float = 0.25) -> void:
	for i: int in count:
		var dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.0),
				_rng.randf_range(-1.0, 1.0)).normalized()
		var at: Vector3 = where + Vector3(_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread) * 0.5, _rng.randf_range(-spread, spread))
		var s: float = size * _rng.randf_range(0.7, 1.25)
		var l: float = life * _rng.randf_range(0.8, 1.2)
		puff(at, dir * speed * _rng.randf_range(0.5, 1.0), kind, s, l, rise,
				-1.0, _rng.randf() < def.curl_share)


## A cartoon explosion: a flash, a ball of fire puffs thrown out in a ring,
## soot rising after, a few wind streaks, and a shake if the camera is close.
## `size` 1 = a depth charge; `kind` FIRE for booms, STEAM for water blasts.
## `shake` = false when the caller shakes the camera itself.
func boom(where: Vector3, size: float = 1.0, kind: int = Smoke.FIRE, shake: bool = true) -> void:
	if def == null:
		return
	flash(where + Vector3.UP * 0.4 * size, size)
	var n: int = clampi(roundi(def.boom_puffs * sqrt(size)), 4, floori(def.puff_pool / 3.0))
	for i: int in n:
		var a: float = TAU * float(i) / float(n) + _rng.randf_range(-0.2, 0.2)
		var up: float = _rng.randf_range(0.15, 0.9)
		var dir := Vector3(cos(a), up, sin(a)).normalized()
		var speed: float = def.boom_speed * size * _rng.randf_range(0.6, 1.1)
		var s: float = def.boom_puff_size * size * _rng.randf_range(0.75, 1.3)
		puff(where + dir * 0.2 * size, dir * speed, kind, s,
				def.boom_life * _rng.randf_range(0.8, 1.15), 0.6, def.puff_drag,
				_rng.randf() < def.curl_share)
	# A slower column rolls up the middle once the fireball has popped.
	var after: int = Smoke.SMOKE if kind == Smoke.FIRE else kind
	for i: int in 4:
		var v := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.5, 2.6), _rng.randf_range(-0.4, 0.4))
		puff(where, v * size, after, def.boom_puff_size * size * 1.1, def.boom_life * 1.3, 0.8,
				def.puff_drag * 0.7, i == 0, def.boom_life * 0.22)
	event_streaks(where)
	if shake:
		_shake_from(where, def.boom_shake * size)


## A spiky impact flash (white core, yellow rim, then a racing ring).
func flash(where: Vector3, size: float = 1.0, color: Color = Color(-1, -1, -1)) -> void:
	if def == null:
		return
	var c: Color = def.flash_color if color.r < 0.0 else color
	var bs := Basis.IDENTITY.scaled(Vector3.ONE * def.flash_size * size)
	_write(_flashes, Transform3D(bs, where), c, Color(_now(), def.flash_time, 0.0,
			_rng.randf()), def.flash_time)


## A handful of wind streaks whipping out from a big event.
func event_streaks(where: Vector3) -> void:
	if def == null or not Settings.wind_streaks:
		return
	for i: int in def.event_streaks:
		var a: float = _rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var at: Vector3 = where + dir * _rng.randf_range(1.0, 3.0) + Vector3.UP * _rng.randf_range(0.5, 2.5)
		_streak(at, dir, def.streak_speed * 1.6, def.streak_life * 0.7, _rng.randf() < 0.5)


## Comic speed lines around the screen edge: `strength` 0..1, held `seconds`,
## then they fade out.
func speed_lines(strength: float, seconds: float) -> void:
	_lines_strength = maxf(_lines_strength, strength)
	_lines_hold = maxf(_lines_hold, seconds)


## How many puffs are alive right now (tests and the F1 overlay).
func puffs_alive() -> int:
	var n: int = 0
	var now: float = _now()
	for i: int in _puffs.count:
		var o: int = i * STRIDE
		var age: float = _age(now, _puffs.buf[o + 16])
		if age >= 0.0 and age < _puffs.buf[o + 17]:
			n += 1
	return n


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	if def == null:
		return
	_clock += delta
	_ambient_streaks(delta)
	var t: float = WaveMath.shader_time
	for b: Batch in _batches:
		if b.dirty:
			RenderingServer.multimesh_set_buffer(b.mmi.multimesh.get_rid(), b.buf)
			b.dirty = false
		b.mmi.visible = t < b.busy_until
	_update_speed_lines(delta)


func _ambient_streaks(delta: float) -> void:
	if not Settings.wind_streaks or _wind == null or not GameState.is_playing():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var t: float = WaveMath.shader_time
	var wind_dir2: Vector2 = _wind.direction_at(t)
	var wind_dir := Vector3(wind_dir2.x, 0.0, wind_dir2.y)
	# Nitro Gust: streaks rush past the boat from bow to stern.
	if _boat != null and _boat.is_boosting():
		_gust_carry += delta * def.gust_streaks_per_second
		var back: Vector3 = _boat.global_transform.basis.z
		back.y = 0.0
		back = back.normalized()
		while _gust_carry >= 1.0:
			_gust_carry -= 1.0
			var side: Vector3 = back.cross(Vector3.UP)
			var gust_at: Vector3 = cam.global_position - back * _rng.randf_range(6.0, 14.0) \
					+ side * _rng.randf_range(-5.0, 5.0) + Vector3.UP * _rng.randf_range(-0.5, 3.0)
			_streak(gust_at, back, def.streak_speed * 2.2, def.streak_life * 0.6, _rng.randf() < 0.3)
	if def.streak_gap <= 0.0:
		return
	_streak_timer -= delta * (0.35 + _wind.strength_at(t))
	if _streak_timer > 0.0:
		return
	_streak_timer = def.streak_gap * _rng.randf_range(0.5, 1.5)
	# Somewhere in front of the camera, upwind, so it blows across the view.
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var dist: float = _rng.randf_range(def.streak_near, def.streak_far)
	var lateral: Vector3 = fwd.cross(Vector3.UP) * _rng.randf_range(-0.6, 0.6) * dist
	var at: Vector3 = cam.global_position + fwd * dist + lateral - wind_dir * def.streak_length * 0.6
	at.y = WaveMath.height_at(at.x, at.z, t) + _rng.randf_range(def.streak_height_min, def.streak_height_max)
	_streak(at, wind_dir, def.streak_speed, def.streak_life, _rng.randf() < def.streak_loop_share)


func _streak(at: Vector3, dir: Vector3, speed: float, life: float, loop: bool) -> void:
	var x: Vector3 = dir.normalized()
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	var loop_scale: float = _rng.randf_range(0.8, 1.2) if loop else _rng.randf_range(0.1, 0.25)
	var length: float = def.streak_length * _rng.randf_range(0.7, 1.2)
	var bs := Basis(x * length, Vector3.UP * length * loop_scale, z * length * _rng.randf_range(0.1, 0.3) * (1.0 if _rng.randf() < 0.5 else -1.0))
	var v: Vector3 = x * speed
	_write(_streaks, Transform3D(bs, at), Color(v.x, v.y, v.z, 0.0),
			Color(_now(), life, def.streak_width * _rng.randf_range(0.7, 1.3), _rng.randf()), life)


func _update_speed_lines(delta: float) -> void:
	if _lines_strength <= 0.0:
		return
	if _lines_hold > 0.0:
		_lines_hold -= delta
	else:
		_lines_strength = maxf(_lines_strength - delta / maxf(def.speed_lines_fade, 0.01), 0.0)
	_lines.visible = _lines_strength > 0.001
	_lines_mat.set_shader_parameter(&"strength", _lines_strength)
	_lines_mat.set_shader_parameter(&"now", _clock)
	_lines_mat.set_shader_parameter(&"aspect", _lines.size.x / maxf(_lines.size.y, 1.0))


# =============================================================================
# Helpers
# =============================================================================

## The game clock as the shaders see it (world_time, wrapped).
func _now() -> float:
	return fposmod(WaveMath.shader_time, World.WORLD_TIME_WRAP)


static func _age(now: float, born: float) -> float:
	var a: float = now - born
	if a < -World.WORLD_TIME_WRAP * 0.5:
		a += World.WORLD_TIME_WRAP
	return a


## Writes one effect into the next slot of a batch (the oldest gets reused).
func _write(b: Batch, xf: Transform3D, color: Color, custom: Color, life: float) -> void:
	var o: int = b.next * STRIDE
	b.next = (b.next + 1) % b.count
	var bs: Basis = xf.basis
	b.buf[o] = bs.x.x
	b.buf[o + 1] = bs.y.x
	b.buf[o + 2] = bs.z.x
	b.buf[o + 3] = xf.origin.x
	b.buf[o + 4] = bs.x.y
	b.buf[o + 5] = bs.y.y
	b.buf[o + 6] = bs.z.y
	b.buf[o + 7] = xf.origin.y
	b.buf[o + 8] = bs.x.z
	b.buf[o + 9] = bs.y.z
	b.buf[o + 10] = bs.z.z
	b.buf[o + 11] = xf.origin.z
	b.buf[o + 12] = color.r
	b.buf[o + 13] = color.g
	b.buf[o + 14] = color.b
	b.buf[o + 15] = color.a
	b.buf[o + 16] = custom.r
	b.buf[o + 17] = custom.g
	b.buf[o + 18] = custom.b
	b.buf[o + 19] = custom.a
	b.dirty = true
	b.busy_until = maxf(b.busy_until, WaveMath.shader_time + life + 0.1)
	b.mmi.visible = true


func _shake_from(where: Vector3, amount: float) -> void:
	if amount <= 0.0:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var near: float = 1.0 - clampf(cam.global_position.distance_to(where) / def.boom_shake_range, 0.0, 1.0)
	if near <= 0.0:
		return
	if _rig != null:
		_rig.shake(amount * near)
	if _view != null:
		_view.kick(amount * near * 2.0)
	speed_lines(0.6 * near, 0.15)


func _make_batch(batch_name: String, mesh: Mesh, mat: Material, count: int) -> Batch:
	var b := Batch.new()
	b.count = maxi(count, 1)
	b.buf.resize(b.count * STRIDE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = b.count
	# Effects drift anywhere, so never let the camera cull the batch.
	mm.custom_aabb = AABB(Vector3(-5000.0, -500.0, -5000.0), Vector3(10000.0, 1000.0, 10000.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.visible = false
	add_child(mmi)
	b.mmi = mmi
	RenderingServer.multimesh_set_buffer(mm.get_rid(), b.buf)
	return b


func _smoke_material() -> ShaderMaterial:
	var outline := ShaderMaterial.new()
	outline.shader = SMOKE_OUTLINE_SHADER
	_motion_params(outline)
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	_motion_params(mat)
	_smoke_colors(mat)
	mat.set_shader_parameter(&"fire_hot_color", def.fire_hot_color)
	mat.set_shader_parameter(&"fire_warm_color", def.fire_warm_color)
	mat.set_shader_parameter(&"fire_glow_share", def.fire_glow_share)
	mat.next_pass = outline
	return mat


func _curl_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CURL_SHADER
	_motion_params(mat)
	_smoke_colors(mat)
	return mat


func _flash_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLASH_SHADER
	mat.set_shader_parameter(&"ring_color", def.flash_ring_color)
	return mat


func _streak_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STREAK_SHADER
	mat.set_shader_parameter(&"streak_color", def.streak_color)
	return mat


func _motion_params(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"wind_drift", def.puff_wind_drift)
	mat.set_shader_parameter(&"swell_share", def.puff_swell_share)
	mat.set_shader_parameter(&"growth", def.puff_growth)


func _smoke_colors(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"steam_color", def.steam_color)
	mat.set_shader_parameter(&"smoke_color", def.smoke_color)
	mat.set_shader_parameter(&"soot_color", def.soot_color)
	mat.set_shader_parameter(&"dust_color", def.dust_color)


func _build_speed_lines() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FxSpeedLines"
	layer.layer = 5
	add_child(layer)
	_lines_mat = ShaderMaterial.new()
	_lines_mat.shader = SPEED_LINES_SHADER
	_lines = ColorRect.new()
	_lines.material = _lines_mat
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.visible = false
	layer.add_child(_lines)


# =============================================================================
# Meshes (built once)
# =============================================================================

## A puff: three smooth round lobes (smooth normals, so the toon band is a clean curve).
func _puff_mesh() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	for lobe: Vector4 in PUFF_LOBES:
		var c := Vector3(lobe.x, lobe.y, lobe.z)
		var r: float = lobe.w
		var start: int = pos.size()
		for ring: int in PUFF_RINGS + 1:
			var phi: float = PI * float(ring) / float(PUFF_RINGS)
			for seg: int in PUFF_SEGMENTS + 1:
				var theta: float = TAU * float(seg) / float(PUFF_SEGMENTS)
				var n := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
				pos.append(c + n * r)
				nrm.append(n)
		var row: int = PUFF_SEGMENTS + 1
		for ring: int in PUFF_RINGS:
			for seg: int in PUFF_SEGMENTS:
				var a: int = start + ring * row + seg
				var b2: int = a + row
				idx.append_array([a, b2, a + 1, a + 1, b2, b2 + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A curl tail: a tapering ribbon that heads out from the puff, then winds
## into a spiral (one and a half turns), in the XY plane.
func _curl_mesh() -> ArrayMesh:
	var center := Vector2(0.42, 0.42)
	var pts := PackedVector2Array()
	for i: int in CURL_POINTS:
		var t: float = float(i) / float(CURL_POINTS - 1)
		var ang: float = -PI * 0.5 + t * TAU * 1.5
		var rad: float = 0.42 * (1.0 - 0.78 * t)
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	var widths := PackedFloat32Array()
	for i: int in CURL_POINTS:
		var t: float = float(i) / float(CURL_POINTS - 1)
		widths.append(lerpf(0.24, 0.07, t))
	return _ribbon_2d(pts, widths)


## A flat ribbon around a 2D line (for the curls).
func _ribbon_2d(pts: PackedVector2Array, widths: PackedFloat32Array) -> ArrayMesh:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var n: int = pts.size()
	for i: int in n:
		var prev: Vector2 = pts[maxi(i - 1, 0)]
		var nxt: Vector2 = pts[mini(i + 1, n - 1)]
		var tangent: Vector2 = (nxt - prev).normalized()
		var side := Vector2(-tangent.y, tangent.x) * widths[i] * 0.5
		var t: float = float(i) / float(n - 1)
		pos.append(Vector3(pts[i].x - side.x, pts[i].y - side.y, 0.0))
		pos.append(Vector3(pts[i].x + side.x, pts[i].y + side.y, 0.0))
		uv.append(Vector2(t, 0.0))
		uv.append(Vector2(t, 1.0))
		if i > 0:
			var a: int = (i - 1) * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A wind streak path, 1 unit long along +X: a lazy wave with a
## loop-the-loop in the middle (instances squash the loop flat for plain streaks).
func _streak_mesh() -> ArrayMesh:
	var path := PackedVector3Array()
	for i: int in STREAK_POINTS:
		var s: float = float(i) / float(STREAK_POINTS - 1)
		var p := Vector3(s, 0.035 * sin(s * 11.0), 0.02 * sin(s * 7.0 + 1.0))
		var k: float = clampf((s - 0.42) / 0.22, 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			p.x -= 0.09 * sin(TAU * k)
			p.y += 0.09 * (1.0 - cos(TAU * k))
		path.append(p)
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var custom := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i: int in STREAK_POINTS:
		var tangent: Vector3 = (path[mini(i + 1, STREAK_POINTS - 1)] - path[maxi(i - 1, 0)]).normalized()
		var t: float = float(i) / float(STREAK_POINTS - 1)
		for edge: int in 2:
			pos.append(path[i])
			uv.append(Vector2(t, float(edge)))
			custom.append_array([tangent.x, tangent.y, tangent.z, 0.0])
		if i > 0:
			var a: int = (i - 1) * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	var flags: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


## A unit square centred on the origin (for flashes), UV 0..1.
func _quad_mesh() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0),
			Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.0, 1.0), Vector2(1.0, 1.0),
			Vector2(1.0, 0.0), Vector2(0.0, 0.0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
