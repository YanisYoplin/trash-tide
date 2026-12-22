class_name ActFleet
extends ChatAct
## Cleanup Fleet (help, tier 4): five little cleanup sailboats pop up round
## your boat in a line abreast and sail lanes through the thickest trash for
## StreamEventDef.duration seconds, scooping with the nets on their bows.
## Each one turns toward fresh trash when its lane runs thin, keeps clear of
## your boat and of the edge of the sea, then they all sail off and vanish.

const COLORS: Array[Color] = [Color("e8453c"), Color("3d7ee0"), Color("ffc93c"), Color("4bbf5a"), Color("8e5bd6"),
		Color("f08a24"), Color("1fb5a8"), Color("ff6fa8")]
## How far ahead (m) a boat looks for trash, and how often (s).
const LOOK_AHEAD: float = 9.0
const RETHINK: float = 1.2
## Turning speed (radians per second).
const TURN: float = 1.4
## Keeps this far from your boat (m).
const KEEP_CLEAR: float = 9.0
## The net's middle, metres in front of a boat's middle.
const BOW: float = 3.2
## Seconds to pop in and to sail off at the end.
const POP_IN: float = 0.6
const SAIL_OFF: float = 2.5

var _boats: Array[MeshInstance3D] = []
var _pos := PackedVector2Array()
var _dir := PackedVector2Array()
var _want := PackedVector2Array()
var _think := PackedFloat32Array()
var _bob := PackedFloat32Array()
## When they started sailing off (-1 = still cleaning).
var _end_t: float = -1.0


func begin() -> void:
	var n: int = mini(maxi(def.count, 1), COLORS.size())
	var home: Vector2 = ev.boat_xz()
	var a: float = rng.randf() * TAU
	var center: Vector2 = ev.in_sea(home + Vector2(cos(a), sin(a)) * rng.randf_range(def.distance_min, def.distance_max))
	var heading: Vector2 = _best_direction(center, Vector2.ZERO)
	var side := Vector2(-heading.y, heading.x)
	for k: int in n:
		var paint: Color = COLORS[k]
		var mi: MeshInstance3D = ev.prop("FleetBoat%d" % k, func() -> Mesh: return StreamModels.cleanup_boat(paint))
		mi.visible = true
		_boats.append(mi)
		var p: Vector2 = ev.in_sea(center + side * (float(k) - float(n - 1) * 0.5) * def.width)
		_pos.append(p)
		_dir.append(heading)
		_want.append(heading)
		_think.append(rng.randf() * RETHINK)
		_bob.append(rng.randf() * TAU)
		var p3 := Vector3(p.x, ev.sea_y(p.x, p.y), p.y)
		ev.fx.smoke(p3 + Vector3.UP, ToonFx.Smoke.STEAM, 6, 1.0, 0.8, 2.0)
		ev.juice.splash(p3, 1.2)
	AudioBus.play_at(&"boat_horn", Vector3(center.x, 1.0, center.y), 3.0, 2.0)


## Of eight directions, the one with the most trash ahead (preferring to keep
## going along `current`), steering away from your boat and the edge.
func _best_direction(from: Vector2, current: Vector2) -> Vector2:
	var best := Vector2(0.0, -1.0)
	var best_score: float = -INF
	var home: Vector2 = ev.boat_xz()
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector2(cos(a), sin(a))
		var ahead: Vector2 = from + d * LOOK_AHEAD
		var score: float = float(ev.field.count_near(ahead.x, ahead.y, 4.0))
		if ev.in_sea(ahead) != ahead:
			score -= 1000.0
		if ahead.distance_to(home) < KEEP_CLEAR:
			score -= 500.0
		if current.length() > 0.01:
			score += current.dot(d) * 2.0
		score += rng.randf()
		if score > best_score:
			best_score = score
			best = d
	return best


func update(delta: float) -> bool:
	t += delta
	if _end_t < 0.0 and (t >= def.duration or left() <= 0):
		_end_t = t
	var ending: bool = _end_t >= 0.0
	var home: Vector2 = ev.boat_xz()
	var lead := Vector3.ZERO
	for k: int in _boats.size():
		var p: Vector2 = _pos[k]
		_think[k] -= delta
		if _think[k] <= 0.0 and not ending:
			_think[k] = RETHINK
			var ahead: Vector2 = p + _dir[k] * LOOK_AHEAD
			if ev.field.count_near(ahead.x, ahead.y, 4.0) < 6 or ev.in_sea(ahead) != ahead \
					or ahead.distance_to(home) < KEEP_CLEAR:
				_want[k] = _best_direction(p, _dir[k])
		if ending:
			_want[k] = (p - home).normalized() if p.distance_to(home) > 0.1 else _dir[k]
		# Turn toward the wanted heading at TURN radians per second.
		var cur: float = _dir[k].angle()
		var goal: float = _want[k].angle()
		var diff: float = wrapf(goal - cur, -PI, PI)
		cur += clampf(diff, -TURN * delta, TURN * delta)
		_dir[k] = Vector2.from_angle(cur)
		var speed: float = def.speed * clampf(t / POP_IN, 0.0, 1.0) * (1.4 if ending else 1.0)
		p = ev.in_sea(p + _dir[k] * speed * delta)
		_pos[k] = p
		var sea: float = ev.sea_y(p.x, p.y)
		_bob[k] += delta
		var roll := Basis(Vector3.FORWARD, sin(_bob[k] * 1.7) * 0.06) * Basis(Vector3.RIGHT, sin(_bob[k] * 1.3) * 0.04)
		var grow: float = clampf(t / POP_IN, 0.0, 1.0)
		if ending:
			# They shrink away in the last second of sailing off.
			grow = clampf((SAIL_OFF - (t - _end_t)) / 1.0, 0.0, 1.0)
		_boats[k].global_transform = Transform3D(ChatAct.facing(_dir[k], maxf(grow, 0.01)) * roll, Vector3(p.x, sea, p.y))
		if k == 0:
			lead = Vector3(p.x, sea + 6.5, p.y)
		if not ending:
			var bow: Vector2 = p + _dir[k] * BOW
			ev.take_circle(self, bow, def.radius * area_scale(), left(), Vector3(bow.x, sea, bow.y))
	show_tag(lead)
	if ending and t - _end_t >= SAIL_OFF:
		for k: int in _boats.size():
			var p3 := Vector3(_pos[k].x, ev.sea_y(_pos[k].x, _pos[k].y), _pos[k].y)
			ev.fx.smoke(p3 + Vector3.UP, ToonFx.Smoke.STEAM, 5, 1.0, 0.7, 2.0)
		return true
	return false


func _cleanup() -> void:
	for mi: MeshInstance3D in _boats:
		mi.visible = false
