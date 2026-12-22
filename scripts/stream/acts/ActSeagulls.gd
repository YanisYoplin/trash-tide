class_name ActSeagulls
extends ChatAct
## Seagull Squad (help, tier 1): a flock swoops in from the horizon. Each gull
## dives on a bit of trash near your boat, plucks a few pieces (they fly to
## the Recycler) and climbs again for the next, until the time is up; then
## they all flap off.

enum Gull { IN, DIVE, UP, OUT, GONE }

const GULL_PARAMS: Dictionary = {
	&"swim_amp": 0.0, &"flap_zone": Vector2(0.06, 0.5), &"flap_amp": 0.9, &"flap_freq": 9.0,
}
## Metres from a target that count as "there".
const ARRIVE: float = 1.2
## How far away they come from and leave to (m).
const HORIZON: float = 80.0
## Height of the hunting circuit, as a share of StreamEventDef.height.
const CRUISE_SHARE: float = 0.45
## How far a gull's grab reaches (m).
const BEAK_RADIUS: float = 1.4

var _mm: MultiMeshInstance3D
var _pos := PackedVector3Array()
var _goal := PackedVector3Array()
var _state := PackedInt32Array()
var _dir := PackedVector3Array()
var _spots := PackedVector2Array()
var _next_spot: int = 0
var _home := Vector3.ZERO
var _cells := PackedInt32Array()
var _call_wait: float = 0.0


func begin() -> void:
	var n: int = maxi(def.count, 1)
	_mm = ev.creature_multimesh("SeagullSquad", CreatureModels.gull_flying, n, GULL_PARAMS)
	_mm.visible = true
	# Targets: cells with trash near the boat, nearest first, spread out a bit.
	var c: Vector2 = ev.boat_xz()
	ev.field.cells_in_circle(c, def.radius * area_scale(), _cells)
	var stride: int = maxi(floori(float(_cells.size()) / float(n * 6)), 1)
	# Simultaneous flocks start at different points in the hunting circuit.
	for k: int in range(0, _cells.size(), stride):
		var index: int = (k + copy_index * n * stride) % _cells.size()
		_spots.append(ev.field.cell_center(ev.field.cell_of_index(_cells[index])))
	var a: float = rng.randf() * TAU
	var from: Vector2 = c + Vector2(cos(a), sin(a)) * HORIZON
	_home = Vector3(from.x, def.height, from.y)
	_pos.resize(n)
	_goal.resize(n)
	_state.resize(n)
	_dir.resize(n)
	for k: int in n:
		_pos[k] = _home + Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-12.0, 12.0))
		_state[k] = Gull.IN
		_goal[k] = _next_goal()
		_mm.multimesh.set_instance_custom_data(k, Color(float(k) * 1.37, 0.0, 1.0, 0.0))
	AudioBus.play_at(&"gull", Vector3(c.x, 4.0, c.y), 0.0, 3.0)


## Above the next trash spot (or a lap round the boat if there is none left).
func _next_goal() -> Vector3:
	var cruise: float = def.height * CRUISE_SHARE
	if _next_spot < _spots.size():
		var s: Vector2 = _spots[_next_spot]
		_next_spot += 1
		return Vector3(s.x, cruise, s.y)
	var c: Vector2 = ev.boat_xz()
	var a: float = rng.randf() * TAU
	return Vector3(c.x + cos(a) * 14.0, cruise, c.y + sin(a) * 14.0)


func update(delta: float) -> bool:
	t += delta
	var leaving: bool = t >= def.duration or left() <= 0
	var alive: int = 0
	var middle := Vector3.ZERO
	var mm: MultiMesh = _mm.multimesh
	for k: int in _pos.size():
		var st: int = _state[k]
		if st == Gull.GONE:
			continue
		alive += 1
		var speed: float = def.speed * (1.6 if st == Gull.DIVE else 1.0)
		var to: Vector3 = _goal[k] - _pos[k]
		var dist: float = to.length()
		var step: float = minf(speed * delta, dist)
		if dist > 0.001:
			var want: Vector3 = to / dist
			_dir[k] = _dir[k].lerp(want, minf(delta * 5.0, 1.0)) if _dir[k].length() > 0.01 else want
			_pos[k] += want * step
		middle += _pos[k]
		if dist <= ARRIVE:
			match st:
				Gull.IN:
					var s := Vector2(_goal[k].x, _goal[k].z)
					_goal[k] = Vector3(s.x, ev.sea_y(s.x, s.y) + 0.3, s.y)
					_state[k] = Gull.DIVE
				Gull.DIVE:
					var s := Vector2(_pos[k].x, _pos[k].z)
					ev.take_circle(self, s, BEAK_RADIUS, mini(def.per_cell, left()), _pos[k])
					ev.juice.splash(_pos[k], 0.5)
					_goal[k] = _pos[k] + Vector3(rng.randf_range(-6.0, 6.0), def.height * CRUISE_SHARE, rng.randf_range(-6.0, 6.0))
					_state[k] = Gull.UP
				Gull.UP:
					if leaving:
						_goal[k] = _home + Vector3(rng.randf_range(-15.0, 15.0), 0.0, rng.randf_range(-15.0, 15.0))
						_state[k] = Gull.OUT
					else:
						_goal[k] = _next_goal()
						_state[k] = Gull.IN
				Gull.OUT:
					_state[k] = Gull.GONE
					mm.set_instance_transform(k, ChatEvents.HIDDEN)
					continue
		elif leaving and st == Gull.IN:
			_goal[k] = _home
			_state[k] = Gull.OUT
		var flat := Vector2(_dir[k].x, _dir[k].z)
		var b: Basis = ChatAct.facing(flat, def.model_scale)
		# Dive nose-down, climb nose-up.
		b = b * Basis(Vector3.RIGHT, clampf(_dir[k].y, -0.9, 0.9) * 0.8)
		mm.set_instance_transform(k, Transform3D(b, _pos[k]))
		var diving: bool = _state[k] == Gull.DIVE
		mm.set_instance_custom_data(k, Color(float(k) * 1.37, 0.0, 0.25 if diving else 1.0, 0.7 if diving else 0.0))
	if alive > 0:
		show_tag(middle / float(alive) + Vector3.UP * 3.0)
	_call_wait -= delta
	if _call_wait <= 0.0 and alive > 0:
		_call_wait = rng.randf_range(0.8, 1.8)
		AudioBus.play_at(&"gull", middle / float(alive), rng.randf_range(-2.0, 3.0))
	return alive == 0


func _cleanup() -> void:
	_mm.visible = false
	for k: int in _mm.multimesh.instance_count:
		_mm.multimesh.set_instance_transform(k, ChatEvents.HIDDEN)
