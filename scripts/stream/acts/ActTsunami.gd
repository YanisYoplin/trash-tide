class_name ActTsunami
extends ChatAct
## TSUNAMI OF CLEAN (help, tier 5): a huge cartoon wave rears up beside your
## boat and rolls away across the sea, curling over and sweeping every piece
## of trash in its path into the Recycler. It travels StreamEventDef.length
## metres across a band StreamEventDef.width wide, then crashes down.

## Seconds to rear up and to crash down at the end.
const RISE: float = 0.9
const CRASH: float = 1.2
## Rows the sweep checks, as a share of a cell (smaller = no gaps).
const ROW_STEP: float = 0.5
## Foam puffs thrown off the crest per second.
const SPRAY_RATE: float = 24.0

var _wave: MeshInstance3D
var _origin := Vector2.ZERO
var _dir := Vector2(0.0, -1.0)
var _side := Vector2(1.0, 0.0)
var _width: float = 0.0
var _length: float = 0.0
## How far along the sweep has worked (m); trails the wave's front.
var _swept: float = 0.0
var _loop: int = 0
var _spray: float = 0.0
var _crash_t: float = -1.0
var _front: float = 0.0


func begin() -> void:
	_wave = ev.prop("TsunamiWave", StreamModels.wave)
	_wave.visible = true
	_width = def.width * minf(area_scale(), 1.6)
	_length = def.length
	_choose_direction()
	_place(0.0, 0.05)
	_loop = AudioBus.make_loop(&"tsunami_roar", _wave)
	AudioBus.set_loop(_loop, 1.0)
	AudioBus.play_at(&"splash_big", Vector3(_origin.x, 0.0, _origin.y), -3.0, 3.0)
	ev.ocean.add_ripple(Vector3(_origin.x, 0.0, _origin.y), 3.0)


## The direction (away from your boat) whose band holds the most trash.
func _choose_direction() -> void:
	var home: Vector2 = ev.boat_xz()
	var best: float = -INF
	var lanes: int = maxi(8, ev.def.max_running)
	for k: int in lanes:
		var a: float = TAU * float(k) / float(lanes)
		var d := Vector2(cos(a), sin(a))
		# Two viewers can send waves together. Don't sweep the same lane twice.
		var occupied: bool = false
		for other: ChatAct in ev._acts:
			if other is ActTsunami and other != self and (other as ActTsunami)._dir.is_equal_approx(d):
				occupied = true
				break
		if occupied:
			continue
		var o: Vector2 = home + d * def.distance_min
		var score: float = 0.0
		for j: int in 4:
			for i: int in 3:
				var p: Vector2 = o + d * _length * (float(j) + 0.5) / 4.0 + Vector2(-d.y, d.x) * _width * (float(i) - 1.0) / 3.0
				score += float(ev.field.count_near(p.x, p.y, 8.0)) if ev.in_sea(p) == p else -50.0
		score += rng.randf()
		if score > best:
			best = score
			_dir = d
			_origin = o
	_side = Vector2(-_dir.y, _dir.x)


func _place(front: float, rise: float) -> void:
	var p: Vector2 = _origin + _dir * front
	var sea: float = ev.sea_y(p.x, p.y)
	var h: float = def.height * maxf(rise, 0.02)
	var b: Basis = ChatAct.facing(_dir) * Basis.from_scale(Vector3(_width, h, def.height))
	_wave.global_transform = Transform3D(b, Vector3(p.x, sea - 0.4, p.y))


func update(delta: float) -> bool:
	t += delta
	var travel: float = maxf(t - RISE * 0.5, 0.0) * def.speed
	if _crash_t < 0.0:
		_front = minf(travel, _length)
		if travel >= _length or left() <= 0:
			_crash_t = t
	var rise: float = clampf(t / RISE, 0.0, 1.0)
	rise = 1.0 - (1.0 - rise) * (1.0 - rise)
	if _crash_t >= 0.0:
		var u: float = clampf((t - _crash_t) / CRASH, 0.0, 1.0)
		rise *= 1.0 - u * u
		_front += def.speed * 0.4 * delta
	_place(_front, rise)
	var crest: Vector2 = _origin + _dir * _front
	show_tag(Vector3(crest.x, def.height * rise + 4.0, crest.y))
	_sweep(_front)
	_throw_spray(delta, crest, rise)
	AudioBus.set_loop(_loop, rise)
	if _crash_t >= 0.0 and t - _crash_t >= CRASH:
		var at := Vector3(crest.x, 0.0, crest.y)
		for k: int in 6:
			var s: float = (float(k) / 5.0 - 0.5) * _width
			ev.juice.splash(at + Vector3(_side.x * s, 0.0, _side.y * s), 3.0)
		AudioBus.play_at(&"splash_big", at, -5.0, 3.0)
		return true
	return false


## Empties every cell the wave has passed, row by row behind its front.
func _sweep(front: float) -> void:
	var step: float = ev.field.cell_size * ROW_STEP
	var half: float = _width * 0.5
	var across: int = ceili(_width / step)
	types.clear()
	keys.clear()
	while _swept <= front and ev.take_budget > 0 and left() > types.size():
		var row: Vector2 = _origin + _dir * _swept
		for k: int in across + 1:
			var p: Vector2 = row + _side * (-half + float(k) * step)
			var cell: Vector2i = ev.field.world_to_cell(p.x, p.y)
			if not ev.field.in_bounds(cell):
				continue
			var i: int = ev.field.index_of(cell)
			if ev.field.count[i] == 0:
				continue
			var want: int = mini(ev.take_budget, left() - types.size())
			if want <= 0:
				break
			ev.take_budget -= ev.field.take_from_cell(i, Vector2.ZERO, INF, want, types, keys)
		if ev.take_budget <= 0:
			break
		_swept += step
	if not types.is_empty():
		var c: Vector2 = _origin + _dir * _swept
		ev.pay(self, types, keys, Vector3(c.x, 0.0, c.y))


func _throw_spray(delta: float, crest: Vector2, rise: float) -> void:
	_spray += delta * SPRAY_RATE * rise
	while _spray >= 1.0:
		_spray -= 1.0
		var s: float = rng.randf_range(-0.5, 0.5) * _width
		var p := Vector3(crest.x + _side.x * s, def.height * rise * 0.9, crest.y + _side.y * s)
		var throw := Vector3(_dir.x, 0.6, _dir.y) * rng.randf_range(3.0, 7.0)
		ev.fx.puff(p, throw, ToonFx.Smoke.STEAM, rng.randf_range(1.0, 2.2), rng.randf_range(0.6, 1.1), 0.5)


func _cleanup() -> void:
	_wave.visible = false
	AudioBus.free_loop(_loop)
