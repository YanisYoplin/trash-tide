class_name ChatAct
extends RefCounted
## One chat event playing out in the world (the base of the ten acts in this
## folder). ChatEvents calls setup() and begin() once, then update(delta)
## every frame until it returns true (and no dumped piece is still falling),
## then finish(). Each copy of an act has its own props until it finishes.
##
## Help acts take trash with ChatEvents.take_circle / take_cells (they pay
## chat's share and show flights). Sabotage acts plan() a dump first: the
## never-trapped check runs on a worker thread, then ChatEvents.land() drops
## the planned cells as the act's prop gets there.

var ev: ChatEvents
var e: Dictionary
var def: StreamEventDef
## Lowest free copy of this particular event's props (zero for the first).
var copy_index: int = 0
var kind: StringName
## The (cleaned) viewer name shown on the props.
var who: String = ""
var color := Color.WHITE
## Merged floods and Streamer skills make an event stronger (or weaker).
var power: float = 1.0
## Most pieces this event cleans or dumps.
var quota: int = 1
## Pieces cleaned (help) or landed (sabotage) so far.
var pieces: int = 0
## Help: flights still to show (the rest go to the Recycler unseen).
var flights_left: int = 0
## Sabotage: pieces still in the air (they land after the act is over).
var pending_falls: int = 0
var dump: ChatEvents.Dump
## Seconds since the act began.
var t: float = 0.0
var name_tag: Label3D
var rng: RandomNumberGenerator
var types := PackedInt32Array()
var keys := PackedInt32Array()

var _type_ids := PackedInt32Array()
## Running totals of the types' rarity weights (for trash_type()).
var _type_weights := PackedFloat32Array()
var _away := Vector2.ZERO


func setup(events: ChatEvents, event: Dictionary, d: StreamEventDef) -> void:
	ev = events
	e = event
	def = d
	kind = d.kind
	who = String(e.get("user", ""))
	color = ev.kind_color(kind)
	power = ev.help_power(e) if kind == &"help" else ev.dump_power(e)
	quota = maxi(roundi(float(d.pieces) * power), 1)
	flights_left = ev.def.help_flights
	rng = ev.rng
	for id: StringName in d.trash_ids:
		for k: int in ev.field.types.size():
			if ev.field.types[k].id == id:
				_type_ids.append(k)
	if _type_ids.is_empty():
		for k: int in ev.field.types.size():
			if ev.field.types[k].id != &"golden_duck":
				_type_ids.append(k)
	# Picked by the sea's own mix (TrashType.rarity_weight): mostly bottles,
	# cans and bags, the odd fridge. Dumps look like the rest of the trash and
	# cost the same to draw.
	var total: float = 0.0
	for k: int in _type_ids:
		total += maxf(ev.field.types[k].rarity_weight, 0.0)
		_type_weights.append(total)


## Starts the act (props shown, sounds played).
func begin() -> void:
	pass


## One frame. Returns true when the act is over.
func update(_delta: float) -> bool:
	return true


## Hides the props and frees the name tag.
func finish() -> void:
	ev.untag(name_tag)
	name_tag = null
	_cleanup()


func _cleanup() -> void:
	pass


## Areas grow with the square root of the strength, so twice as strong =
## twice the area.
func area_scale() -> float:
	return sqrt(maxf(power, 0.05))


## A random trash type from this event's list (dumps).
func trash_type() -> int:
	var total: float = _type_weights[_type_weights.size() - 1]
	if total <= 0.0:
		return _type_ids[rng.randi() % _type_ids.size()]
	var r: float = rng.randf() * total
	for k: int in _type_weights.size():
		if r < _type_weights[k]:
			return _type_ids[k]
	return _type_ids[_type_ids.size() - 1]


## Floats the viewer's name over a prop.
func show_tag(at: Vector3) -> void:
	if name_tag == null:
		name_tag = ev.tag(who, color)
	if name_tag != null:
		name_tag.global_position = at


## Pieces still allowed (help: quota left).
func left() -> int:
	return maxi(quota - pieces, 0)


## Sabotage: prepares the never-trapped check. `make` (offset: Vector2) ->
## ChatEvents.Dump builds the dump moved by `offset`; `away` points from your
## boat toward the dump (where it moves if it would trap you).
func plan(make: Callable, away: Vector2) -> void:
	_away = away.normalized() if away.length() > 0.01 else Vector2.RIGHT
	dump = ev.plan_dump(make, _away)


## True once the check is done.
func planned() -> bool:
	return dump != null and ev.dump_ready(dump)


## How far the check moved the dump (zero = where it was planned).
func shift() -> Vector2:
	if dump == null or dump.choice <= 0:
		return Vector2.ZERO
	return _away * ev.def.relocate_step * float(dump.choice)


## A facing basis for a prop heading along `dir` on the water (front = -Z).
static func facing(dir: Vector2, model_scale: float = 1.0) -> Basis:
	var d: Vector2 = dir.normalized() if dir.length() > 0.001 else Vector2(0.0, -1.0)
	return Basis(Vector3.UP, atan2(-d.x, -d.y)).scaled(Vector3.ONE * model_scale)
