class_name ActTrashnado
extends ChatAct
## TRASHNADO (sabotage, tier 5): a cartoon tornado full of junk spins up out
## of the sea and wanders about for StreamEventDef.duration seconds, flinging
## trash everywhere it goes. Its path is planned up front (so the
## never-trapped check can look at the whole dump) and keeps well away from
## your boat.

const TORNADO_SHADER: Shader = preload("res://shaders/tornado.gdshader")
## Metres per path step, and the most it turns per step (radians).
const STEP: float = 6.0
const WANDER: float = 0.55
## The path keeps this far from your boat, beyond the dump's own keep-out (m).
const CLEAR_EXTRA: float = 10.0
## Seconds to spin up and to fade away.
const GROW: float = 1.6
## Pieces seen flung out of it per second (the rest land unseen).
const FLING_RATE: float = 14.0
## Dust puffs whirling round its foot per second.
const DUST_RATE: float = 22.0
## Storm-cloud puffs boiling round its top per second.
const CLOUD_RATE: float = 12.0
## How fast the ring of junk whirls round it (radians per second).
const DEBRIS_SPIN: float = 2.4

var _funnel: MeshInstance3D
var _debris: MeshInstance3D
var _cloud: float = 0.0
var _mat: ShaderMaterial
var _path := PackedVector2Array()
var _along := PackedFloat32Array()
var _length: float = 0.0
var _t0: float = -1.0
var _end_t: float = -1.0
var _loop: int = 0
var _fling: float = 0.0
var _dust: float = 0.0
var _ripple: float = 0.0
var _pos := Vector2.ZERO


func begin() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = TORNADO_SHADER
	_funnel = ev.prop("Trashnado", StreamModels.tornado, _mat)
	_mat = _funnel.material_override as ShaderMaterial
	_debris = ev.prop("TrashnadoDebris", StreamModels.tornado_debris)
	var home: Vector2 = ev.boat_xz()
	var start: Vector2 = ev.pick_spot(def.distance_min, def.distance_max, false)
	_build_path(start, home)
	var r: float = def.radius * minf(area_scale(), 1.5)
	var amount: int = quota
	var per: int = def.per_cell
	var path: PackedVector2Array = _path
	var make := func(offset: Vector2) -> ChatEvents.Dump: return _make_dump(path, offset, r, amount, per)
	plan(make, start - home)
	_pos = start
	_funnel.visible = true
	_debris.visible = true
	_place(0.0)
	_loop = AudioBus.make_loop(&"tornado", _funnel)
	AudioBus.set_loop(_loop, 1.0)


func _make_dump(path: PackedVector2Array, offset: Vector2, r: float, amount: int, per: int) -> ChatEvents.Dump:
	var moved := PackedVector2Array()
	for p: Vector2 in path:
		moved.append(p + offset)
	return ev.dump_path(moved, r, amount, per)


## A wandering path StreamEventDef.duration x speed metres long that turns
## away whenever it gets close to your boat or the edge of the sea.
func _build_path(start: Vector2, home: Vector2) -> void:
	var total: float = def.duration * def.speed
	var steps: int = maxi(ceili(total / STEP), 2)
	var keep: float = ev.keep_out() + def.radius + CLEAR_EXTRA
	var away: Vector2 = (start - home).normalized() if start.distance_to(home) > 0.1 else Vector2.RIGHT
	var heading: float = away.rotated(PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)).angle()
	var p: Vector2 = start
	_path.append(p)
	_along.append(0.0)
	for k: int in steps:
		heading += rng.randf_range(-WANDER, WANDER)
		var next: Vector2 = p + Vector2.from_angle(heading) * STEP
		if next.distance_to(home) < keep or ev.in_sea(next) != next:
			# Turn away from the boat (or back toward the open sea).
			var out: Vector2 = (next - home).normalized() if ev.in_sea(next) == next else (ev.in_sea(next) - next).normalized()
			heading = out.angle() + rng.randf_range(-0.4, 0.4)
			next = ev.in_sea(p + Vector2.from_angle(heading) * STEP)
		_path.append(next)
		_along.append(_along[_along.size() - 1] + p.distance_to(next))
		p = next
	_length = _along[_along.size() - 1]


## The point `d` metres along the path.
func _point_at(d: float) -> Vector2:
	if d <= 0.0:
		return _path[0]
	for k: int in range(1, _along.size()):
		if _along[k] >= d:
			var span: float = maxf(_along[k] - _along[k - 1], 0.001)
			return _path[k - 1].lerp(_path[k], (d - _along[k - 1]) / span)
	return _path[_path.size() - 1]


func _place(grow: float) -> void:
	var sea: float = ev.sea_y(_pos.x, _pos.y)
	var r: float = def.radius * minf(area_scale(), 1.5) * 2.0 * def.model_scale
	var b := Basis.from_scale(Vector3(r, def.height * def.model_scale, r))
	_funnel.global_transform = Transform3D(b, Vector3(_pos.x, sea - 0.5, _pos.y))
	_mat.set_shader_parameter(&"grow", grow)
	# The junk ring is built for a funnel TORNADO_DEBRIS_SIZE; stretch it to
	# this one and spin it.
	var size: Vector2 = StreamModels.TORNADO_DEBRIS_SIZE
	var db := Basis(Vector3.UP, t * DEBRIS_SPIN).scaled(Vector3(r / size.x, def.height * def.model_scale / size.y, r / size.x) * maxf(grow, 0.001))
	_debris.global_transform = Transform3D(db, Vector3(_pos.x, sea - 0.5, _pos.y))


func update(delta: float) -> bool:
	t += delta
	if _t0 < 0.0 and planned():
		_t0 = t
		var sh: Vector2 = shift()
		for k: int in _path.size():
			_path[k] += sh
	var travel: float = (t - _t0) * def.speed if _t0 >= 0.0 else 0.0
	_pos = _point_at(travel)
	if _end_t < 0.0 and _t0 >= 0.0 and travel >= _length and dump.done():
		_end_t = t
	var grow: float = clampf(t / GROW, 0.0, 1.0)
	if _end_t >= 0.0:
		grow = minf(grow, clampf(1.0 - (t - _end_t) / GROW, 0.0, 1.0))
	_place(grow)
	var top := Vector3(_pos.x, def.height * def.model_scale * 0.75 * grow, _pos.y)
	show_tag(top + Vector3.UP * def.height * 0.35)
	AudioBus.set_loop(_loop, grow)
	if _t0 >= 0.0:
		_fling += delta * FLING_RATE
		var show: int = floori(_fling)
		_fling -= float(show)
		ev.land(self, dump, travel, top, show)
	_whirl(delta, grow)
	return _end_t >= 0.0 and t - _end_t >= GROW


## Dust whirling round its foot and ripples on the sea.
func _whirl(delta: float, grow: float) -> void:
	var foot := Vector3(_pos.x, ev.sea_y(_pos.x, _pos.y), _pos.y)
	var r: float = def.radius * 0.35
	_dust += delta * DUST_RATE * grow
	while _dust >= 1.0:
		_dust -= 1.0
		var a: float = rng.randf() * TAU
		var at: Vector3 = foot + Vector3(cos(a), 0.3, sin(a)) * r
		var swirl := Vector3(-sin(a), 0.9, cos(a)) * rng.randf_range(4.0, 8.0)
		ev.fx.puff(at, swirl, ToonFx.Smoke.DUST, rng.randf_range(0.9, 1.8), rng.randf_range(0.6, 1.0), 1.5, -1.0, true)
	# A dark storm cloud boiling round the top hides the funnel's open mouth.
	var r_full: float = def.radius * minf(area_scale(), 1.5) * 2.0 * def.model_scale
	var top_r: float = StreamModels.tornado_radius(1.0) * r_full * grow
	var top_y: float = foot.y + def.height * def.model_scale * grow
	_cloud += delta * CLOUD_RATE * grow
	while _cloud >= 1.0:
		_cloud -= 1.0
		var ca: float = rng.randf() * TAU
		var cr: float = top_r * rng.randf_range(0.2, 1.1)
		var cat: Vector3 = Vector3(foot.x + cos(ca) * cr, top_y + rng.randf_range(-1.0, 2.0), foot.z + sin(ca) * cr)
		var cvel := Vector3(-sin(ca), 0.15, cos(ca)) * rng.randf_range(3.0, 6.0) + Vector3(cos(ca), 0.0, sin(ca)) * 1.5
		ev.fx.puff(cat, cvel, ToonFx.Smoke.SMOKE, rng.randf_range(4.0, 7.0) * maxf(grow, 0.3),
				rng.randf_range(1.3, 1.9), 0.2)
	_ripple -= delta
	if _ripple <= 0.0:
		_ripple = 0.35
		ev.ocean.add_ripple(foot, 1.0 * grow)


func _cleanup() -> void:
	_funnel.visible = false
	_debris.visible = false
	AudioBus.free_loop(_loop)
