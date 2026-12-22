class_name ActLitterbug
extends ChatAct
## Litterbug (sabotage, tier 1): a little seaplane buzzes past towing a banner
## with the viewer's name, tossing a trail of bottles out of its window.

## Metres the plane flies before and after the trail.
const LEAD_IN: float = 70.0
const LEAD_OUT: float = 60.0
## The tow rope's end on the plane's tail (model units).
const TOW_AT := Vector3(0.0, 2.75, 2.9)
## The middle of the banner cloth, from its pole (model units).
const BANNER_MIDDLE := Vector3(0.0, 0.0, 4.5)
## Where the propeller sits on the model, and how fast it spins (rad/s).
const PROP_AT := Vector3(0.0, 2.6, -3.65)
const PROP_SPIN: float = 45.0
## Pieces seen falling (the rest just appear on the water).
const SHOWN: int = 60

var _plane: MeshInstance3D
var _prop: MeshInstance3D
var _banner: MeshInstance3D
var _start := Vector2.ZERO
var _end := Vector2.ZERO
var _dir := Vector2(1.0, 0.0)
var _length: float = 0.0
var _shifted: bool = false
var _loop: int = 0
var _shown: int = 0


func begin() -> void:
	_plane = ev.prop("Seaplane", StreamModels.seaplane)
	_prop = ev.prop("SeaplaneProp", StreamModels.propeller)
	_banner = ev.prop("SeaplaneBanner", StreamModels.banner)
	var home: Vector2 = ev.boat_xz()
	var a: float = rng.randf() * TAU
	var out := Vector2(cos(a), sin(a))
	var mid: Vector2 = ev.in_sea(home + out * rng.randf_range(def.distance_min, def.distance_max))
	_dir = Vector2(-out.y, out.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	_length = def.length * minf(area_scale(), 2.0)
	_start = mid - _dir * _length * 0.5
	_end = mid + _dir * _length * 0.5
	var r: float = def.radius
	var amount: int = quota
	var per: int = def.per_cell
	var s0: Vector2 = _start
	var s1: Vector2 = _end
	var make := func(offset: Vector2) -> ChatEvents.Dump: return ev.dump_path(PackedVector2Array([s0 + offset, s1 + offset]), r, amount, per)
	plan(make, mid - home)
	for n: MeshInstance3D in [_plane, _prop, _banner]:
		n.visible = true
	_loop = AudioBus.make_loop(&"seaplane", _plane)
	AudioBus.set_loop(_loop, 1.0)
	_place(-LEAD_IN)


func _place(along: float) -> void:
	var p: Vector2 = _start + _dir * along
	var y: float = def.height + sin(t * 1.3) * 0.8
	var bank: float = sin(t * 0.9) * 0.08
	var b: Basis = ChatAct.facing(_dir, def.model_scale) * Basis(Vector3.FORWARD, bank)
	var xf := Transform3D(b, Vector3(p.x, y, p.y))
	_plane.global_transform = xf
	_prop.global_transform = xf * Transform3D(Basis(Vector3.FORWARD, t * PROP_SPIN), PROP_AT)
	# The banner hangs from the tail by its rope, in the plane's own space.
	var pole: Vector3 = TOW_AT - StreamModels.BANNER_TOW
	_banner.global_transform = xf * Transform3D(Basis.IDENTITY, pole)
	show_tag(xf * (pole + BANNER_MIDDLE + Vector3.UP * 2.0))


func update(delta: float) -> bool:
	t += delta
	var ready: bool = planned()
	if ready and not _shifted:
		_shifted = true
		_start += shift()
		_end += shift()
	var along: float = t * def.speed - LEAD_IN
	_place(along)
	if ready:
		var p: Vector2 = _start + _dir * along
		var from := Vector3(p.x, def.height - 0.5, p.y)
		var show: int = maxi(SHOWN - _shown, 0)
		var before: int = pending_falls
		ev.land(self, dump, along, from, show)
		_shown += pending_falls - before
	return ready and along >= _length + LEAD_OUT and dump.done()


func _cleanup() -> void:
	for n: MeshInstance3D in [_plane, _prop, _banner]:
		n.visible = false
	AudioBus.free_loop(_loop)
