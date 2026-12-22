class_name ActCargo
extends ChatAct
## Cargo Ship Spill (sabotage, tier 4): a huge container ship steams past,
## blasting its horn. Containers topple off its deck and burst, and it leaves
## a long, wide slick of junk in its wake.

## Metres the ship sails before and after the spill.
const LEAD_IN: float = 55.0
const LEAD_OUT: float = 50.0
## The slick pours out this far behind the ship's middle (m).
const POUR_BACK: float = 14.0
## Where along the spill (share of its length) containers fall off.
const DROPS: Array[float] = [0.15, 0.45, 0.75]
## Seconds a container takes to fall and to sink.
const DROP_FALL: float = 0.9
const DROP_SINK: float = 2.0
## Pieces seen pouring off the deck.
const SHOWN: int = 90

var _ship: MeshInstance3D
var _boxes: Array[MeshInstance3D] = []
var _box_t := PackedFloat32Array()
var _box_at := PackedVector3Array()
var _start := Vector2.ZERO
var _dir := Vector2(1.0, 0.0)
var _out := Vector2(0.0, 1.0)
var _length: float = 0.0
var _shifted: bool = false
var _horns: int = 0
var _shown: int = 0
var _wake: float = 0.0


func begin() -> void:
	_ship = ev.prop("CargoShip", StreamModels.cargo_ship)
	for k: int in DROPS.size():
		var idx: int = k
		_boxes.append(ev.prop("CargoBox%d" % k, func() -> Mesh: return StreamModels.container(idx * 2 + 1)))
		_box_t.append(-1.0)
		_box_at.append(Vector3.ZERO)
	var home: Vector2 = ev.boat_xz()
	var a: float = rng.randf() * TAU
	_out = Vector2(cos(a), sin(a))
	var mid: Vector2 = ev.in_sea(home + _out * rng.randf_range(def.distance_min, def.distance_max))
	_dir = Vector2(-_out.y, _out.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	_length = def.length
	_start = mid - _dir * _length * 0.5
	var s0: Vector2 = _start
	var s1: Vector2 = mid + _dir * _length * 0.5
	var half: float = def.width * 0.5 * area_scale()
	var amount: int = quota
	var per: int = def.per_cell
	var make := func(offset: Vector2) -> ChatEvents.Dump: return ev.dump_path(PackedVector2Array([s0 + offset, s1 + offset]), half, amount, per)
	plan(make, mid - home)
	_ship.visible = true
	_place(-LEAD_IN)


func _place(along: float) -> Vector2:
	var p: Vector2 = _start + _dir * along
	var sea: float = ev.sea_y(p.x, p.y)
	var b: Basis = ChatAct.facing(_dir, def.model_scale) * Basis(Vector3.FORWARD, sin(t * 0.5) * 0.02) \
			* Basis(Vector3.RIGHT, sin(t * 0.37) * 0.01)
	_ship.global_transform = Transform3D(b, Vector3(p.x, sea - 0.2, p.y))
	show_tag(Vector3(p.x, sea + 16.0 * def.model_scale, p.y))
	return p


func update(delta: float) -> bool:
	t += delta
	var ready: bool = planned()
	if ready and not _shifted:
		_shifted = true
		_start += shift()
	var along: float = t * def.speed - LEAD_IN
	var p: Vector2 = _place(along)
	# Horn blasts: on the way in and halfway along.
	if _horns == 0 and along > -LEAD_IN * 0.6 or _horns == 1 and along > _length * 0.5:
		_horns += 1
		AudioBus.play_at(&"cargo_horn", Vector3(p.x, 10.0, p.y), 0.0, 4.0)
	_update_boxes(along, delta)
	_wake -= delta
	if _wake <= 0.0:
		_wake = 0.12
		var bow: Vector2 = p + _dir * 22.0 * def.model_scale
		ev.fx.puff(Vector3(bow.x, 0.5, bow.y), Vector3(_out.x, 0.8, _out.y) * 2.0, ToonFx.Smoke.STEAM, 1.2, 0.8)
	if ready:
		var pour: Vector2 = p - _dir * POUR_BACK
		var show: int = maxi(SHOWN - _shown, 0)
		var before: int = pending_falls
		ev.land(self, dump, along - POUR_BACK, Vector3(pour.x, 5.0, pour.y), mini(show, 4))
		_shown += pending_falls - before
	return ready and along >= _length + LEAD_OUT and dump.done() and _boxes_done()


func _update_boxes(along: float, delta: float) -> void:
	for k: int in _boxes.size():
		var when: float = DROPS[k] * _length
		if _box_t[k] < 0.0:
			if along >= when and along < when + 30.0:
				_box_t[k] = 0.0
				var side: Vector2 = _start + _dir * when + _out * (5.0 * def.model_scale) * (1.0 if k % 2 == 0 else -1.0)
				_box_at[k] = Vector3(side.x, 8.0, side.y)
				_boxes[k].visible = true
			continue
		if _box_t[k] > DROP_FALL + DROP_SINK:
			continue
		_box_t[k] += delta
		var bt: float = _box_t[k]
		var at: Vector3 = _box_at[k]
		var sea: float = ev.sea_y(at.x, at.z)
		var y: float = lerpf(at.y, sea, clampf(bt / DROP_FALL, 0.0, 1.0) ** 2)
		if bt > DROP_FALL:
			y = sea - (bt - DROP_FALL) * 1.6
		var b := ChatAct.facing(_dir) * Basis(Vector3.FORWARD, minf(bt / DROP_FALL, 1.0) * 1.2)
		_boxes[k].global_transform = Transform3D(b, Vector3(at.x, y, at.z))
		if bt >= DROP_FALL and bt - delta < DROP_FALL:
			var hit := Vector3(at.x, sea, at.z)
			ev.juice.splash(hit, 2.5)
			ev.fx.boom(hit + Vector3.UP, 0.8, ToonFx.Smoke.DUST, false)
			AudioBus.play_at(&"clunk", hit, -5.0, 3.0)
		if bt > DROP_FALL + DROP_SINK:
			_boxes[k].visible = false


func _boxes_done() -> bool:
	for k: int in _boxes.size():
		if _box_t[k] >= 0.0 and _box_t[k] <= DROP_FALL + DROP_SINK:
			return false
	return true


func _cleanup() -> void:
	_ship.visible = false
	for mi: MeshInstance3D in _boxes:
		mi.visible = false
