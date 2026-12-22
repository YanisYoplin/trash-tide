class_name ActMeteors
extends ChatAct
## Trash Meteor Shower (sabotage, tier 3): flaming clumps of junk streak down
## out of the sky one after another, trailing curly toon smoke, and each one
## bursts into a splash of trash where it hits.

## Seconds each meteor is in the air, and how slanted it comes in (m sideways
## per m of drop).
const FALL_SECONDS: float = 1.5
const SLANT: float = 0.55
## Smoke puffs per second behind each meteor.
const TRAIL_RATE: float = 30.0
## Pieces seen flying out of each burst.
const SHOWN_EACH: int = 10

var _rocks: Array[MeshInstance3D] = []
var _spots := PackedVector2Array()
var _hit_at := PackedFloat32Array()
var _from := PackedVector3Array()
var _state := PackedByteArray()
var _t0: float = -1.0
var _trail := PackedFloat32Array()
var _last_hit := Vector3.ZERO
var _shown: int = 0


func begin() -> void:
	var n: int = maxi(def.count, 1)
	var home: Vector2 = ev.boat_xz()
	var gap: float = def.duration / float(n)
	var middle := Vector2.ZERO
	var from_dir: float = rng.randf() * TAU
	for k: int in n:
		var s: Vector2 = ev.pick_spot(def.distance_min, def.distance_max, false, 4)
		_spots.append(s)
		middle += s
		_hit_at.append(FALL_SECONDS + gap * float(k) + rng.randf_range(0.0, gap * 0.5))
		_state.append(0)
		_trail.append(0.0)
		var a: float = from_dir + rng.randf_range(-0.4, 0.4)
		_from.append(Vector3(cos(a), 0.0, sin(a)) * def.height * SLANT + Vector3.UP * def.height)
		var mi: MeshInstance3D = ev.prop("Meteor%d" % k, StreamModels.meteor)
		_rocks.append(mi)
	middle /= float(n)
	var r: float = def.radius * area_scale()
	var each: int = maxi(floori(float(quota) / float(n)), 1)
	var per: int = def.per_cell
	var spots: PackedVector2Array = _spots
	var times: PackedFloat32Array = _hit_at
	var make := func(offset: Vector2) -> ChatEvents.Dump: return _make_dump(spots, times, offset, r, each, per)
	plan(make, middle - home)


func _make_dump(spots: PackedVector2Array, times: PackedFloat32Array, offset: Vector2, r: float, each: int,
		per: int) -> ChatEvents.Dump:
	var d := ChatEvents.Dump.new()
	for k: int in spots.size():
		ev.dump_disc(spots[k] + offset, r, each, per, times[k], d)
	return d


func update(delta: float) -> bool:
	t += delta
	if _t0 < 0.0:
		if not planned():
			return false
		_t0 = t
		var sh: Vector2 = shift()
		for k: int in _spots.size():
			_spots[k] += sh
	var tt: float = t - _t0
	var all_done: bool = true
	for k: int in _rocks.size():
		if _state[k] == 2:
			continue
		all_done = false
		var start: float = _hit_at[k] - FALL_SECONDS
		if tt < start:
			continue
		var s: Vector2 = _spots[k]
		var ground := Vector3(s.x, ev.sea_y(s.x, s.y), s.y)
		if _state[k] == 0:
			_state[k] = 1
			_rocks[k].visible = true
			AudioBus.play_at(&"meteor_whoosh", ground + _from[k] * 0.5, rng.randf_range(-2.0, 2.0))
		var u: float = clampf((tt - start) / FALL_SECONDS, 0.0, 1.0)
		var p: Vector3 = ground + _from[k] * (1.0 - u)
		var b := Basis(Vector3(1.0, 0.3, 0.6).normalized(), tt * 5.0).scaled(Vector3.ONE * def.model_scale * 1.3)
		_rocks[k].global_transform = Transform3D(b, p)
		_trail[k] += delta * TRAIL_RATE
		while _trail[k] >= 1.0:
			_trail[k] -= 1.0
			var back: Vector3 = _from[k].normalized() * rng.randf_range(0.5, 2.0)
			var fire: bool = rng.randf() < 0.55
			ev.fx.puff(p + back, back * 1.5, ToonFx.Smoke.FIRE if fire else ToonFx.Smoke.SOOT,
					rng.randf_range(0.9, 1.6), rng.randf_range(0.5, 1.1), 0.6, -1.0, not fire)
		if k == _first_flying():
			show_tag(p + Vector3.UP * 3.0)
		if u >= 1.0:
			_state[k] = 2
			_rocks[k].visible = false
			_last_hit = ground
			ev.fx.boom(ground + Vector3.UP * 0.5, 1.3, ToonFx.Smoke.FIRE, true)
			ev.juice.splash(ground, 3.0)
			ev.ocean.add_ripple(ground, 1.6)
			AudioBus.play_at(&"meteor_boom", ground, rng.randf_range(-1.5, 1.5))
	var show: int = maxi(SHOWN_EACH * _rocks.size() - _shown, 0)
	var before: int = pending_falls
	ev.land(self, dump, tt, _last_hit + Vector3.UP * 1.5, mini(show, SHOWN_EACH))
	_shown += pending_falls - before
	return all_done and dump.done()


func _first_flying() -> int:
	for k: int in _state.size():
		if _state[k] == 1:
			return k
	return -1


func _cleanup() -> void:
	for mi: MeshInstance3D in _rocks:
		mi.visible = false
