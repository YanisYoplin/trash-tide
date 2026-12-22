class_name ActWhale
extends ChatAct
## Hungry Whale (help, tier 3): a giant whale breaches near your boat, swims
## a long straight line through the trash with its mouth open, gulping
## everything in its path, then dives with a flick of its tail.

const WHALE_PARAMS: Dictionary = {
	&"swim_zone": Vector2(2.0, 7.0), &"swim_amp": 0.45, &"swim_freq": 2.0, &"swim_wave": 0.25,
	&"swim_vertical": 1.0, &"flap_zone": Vector2(1.3, 4.3), &"flap_amp": 0.22, &"flap_freq": 1.6,
}
## The model's mouth, metres in front of its middle (before scaling).
const MOUTH: float = 5.4
## Seconds to surface and to dive.
const RISE: float = 1.4
const DIVE: float = 1.8
## How deep it starts and ends (x model scale), and how high its back rides.
const DEEP: float = 2.6
const RIDE: float = -0.35
## Seconds between gulps (sound + splash).
const GULP_EVERY: float = 0.9
## Lines tried when choosing its path.
const TRIES: int = 10

var _mm: MultiMeshInstance3D
var _start := Vector2.ZERO
var _dir := Vector2(0.0, -1.0)
var _length: float = 0.0
var _gulp_wait: float = 0.0
var _diving_at: float = -1.0


func begin() -> void:
	_mm = ev.creature_multimesh("HungryWhale", CreatureModels.whale, 1, WHALE_PARAMS)
	_mm.multimesh.set_instance_custom_data(0, Color(0.0, 1.0, 1.0, 0.0))
	_mm.visible = true
	_choose_path()
	var at := Vector3(_start.x, ev.sea_y(_start.x, _start.y), _start.y)
	ev.juice.splash(at, 3.0)
	ev.fx.puff(at + Vector3.UP * 2.0, Vector3.UP * 7.0, ToonFx.Smoke.STEAM, 1.6, 1.4, 1.0)
	AudioBus.play_at(&"whale_song", at, -2.0, 3.0)
	AudioBus.play_at(&"breach", at)


## The line with the most trash along it, starting near your boat.
func _choose_path() -> void:
	var home: Vector2 = ev.boat_xz()
	var best: float = -1.0
	_length = def.length
	for k: int in TRIES:
		var a: float = rng.randf() * TAU
		var s: Vector2 = ev.in_sea(home + Vector2(cos(a), sin(a)) * rng.randf_range(def.distance_min, def.distance_max))
		var b: float = rng.randf() * TAU
		var d := Vector2(cos(b), sin(b))
		var end: Vector2 = ev.in_sea(s + d * def.length)
		var score: float = 0.0
		for j: int in 6:
			var p: Vector2 = s.lerp(end, (float(j) + 0.5) / 6.0)
			score += float(ev.field.count_near(p.x, p.y, def.radius))
		score *= s.distance_to(end) / maxf(def.length, 1.0)
		score += rng.randf()
		if score > best:
			best = score
			_start = s
			_dir = (end - s).normalized() if end.distance_to(s) > 1.0 else d
			_length = s.distance_to(end)


func update(delta: float) -> bool:
	t += delta
	var swim: float = maxf(t - RISE, 0.0)
	var along: float = minf(swim * def.speed, _length)
	if _diving_at < 0.0 and (along >= _length or left() <= 0):
		_diving_at = t
	var s: float = def.model_scale
	var mid: Vector2 = _start + _dir * along
	var depth: float = RIDE * s
	var pitch: float = 0.0
	if t < RISE:
		var u: float = t / RISE
		depth = lerpf(-DEEP * s, RIDE * s, 1.0 - (1.0 - u) * (1.0 - u))
		pitch = 0.35 * (1.0 - u)
	if _diving_at >= 0.0:
		var u: float = clampf((t - _diving_at) / DIVE, 0.0, 1.0)
		depth = lerpf(RIDE * s, -DEEP * s * 1.5, u * u)
		pitch = -0.45 * sin(u * PI)
		mid += _dir * (t - _diving_at) * def.speed * 0.5
	var sea: float = ev.sea_y(mid.x, mid.y)
	var b: Basis = ChatAct.facing(_dir, s) * Basis(Vector3.RIGHT, pitch)
	_mm.multimesh.set_instance_transform(0, Transform3D(b, Vector3(mid.x, sea + depth, mid.y)))
	show_tag(Vector3(mid.x, sea + 3.0 * s, mid.y))
	if _diving_at < 0.0 and t >= RISE:
		var mouth: Vector2 = mid + _dir * MOUTH * s
		ev.take_circle(self, mouth, def.radius * area_scale(), left(), Vector3(mouth.x, sea, mouth.y))
		_gulp_wait -= delta
		if _gulp_wait <= 0.0:
			_gulp_wait = GULP_EVERY
			var m3 := Vector3(mouth.x, sea, mouth.y)
			AudioBus.play_at(&"whale_gulp", m3, rng.randf_range(-1.5, 1.0))
			ev.juice.splash(m3, 1.6)
			ev.ocean.add_ripple(m3, 0.8)
	if _diving_at >= 0.0 and t - _diving_at >= DIVE:
		var end := Vector3(mid.x, sea, mid.y)
		ev.juice.splash(end, 2.5)
		return true
	return false


func _cleanup() -> void:
	_mm.visible = false
	_mm.multimesh.set_instance_transform(0, ChatEvents.HIDDEN)
