class_name Conveyor
extends Node3D
## The Auto-Deposit Conveyor (Phase 3): a little belt on deck from the trash
## pile to the Recycler. Once you own it you never have to deposit by hand
## again: Belt Speed sets how often it picks up, and Belt Lanes sets how
## many pieces ride together. Each needs a free spot in the hopper.
##
## A child of the boat, ticking at 60 Hz (physics interpolation keeps it on
## the bobbing deck). The slats are one MultiMesh that scrolls along.

const BELT_WIDTH: float = 0.2
const SLATS: int = 9

var pile: HoldPile
var recycler: Recycler
var juice: Juice
var feel: FeelDef

var _timer: float = 0.0
var _scroll: float = 0.0
var _frame: MeshInstance3D
var _slats: MultiMesh
var _start := Vector3.ZERO
var _end := Vector3.ZERO


func setup(hold_pile: HoldPile, the_recycler: Recycler, the_juice: Juice, game_feel: FeelDef,
		boat_def: BoatDef) -> void:
	pile = hold_pile
	recycler = the_recycler
	juice = the_juice
	feel = game_feel
	name = "Conveyor"
	_frame = MeshInstance3D.new()
	_frame.name = "Frame"
	_frame.material_override = ToonMaterials.toon_outlined()
	add_child(_frame)
	_slats = MultiMesh.new()
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = ToolModels.belt_slat(BELT_WIDTH)
	_slats.instance_count = SLATS
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Slats"
	mmi.multimesh = _slats
	mmi.material_override = ToonMaterials.toon_plain()
	add_child(mmi)
	set_boat(boat_def)


## A new boat: the belt moves to its deck.
func set_boat(boat_def: BoatDef) -> void:
	_start = boat_def.conveyor_start
	_end = boat_def.conveyor_end
	# The belt's own frame: origin at the start, pointing at the end.
	transform = Transform3D(LookMath.basis_facing(_end - _start, Vector3.UP), _start)
	_frame.mesh = ToolModels.belt_frame((_end - _start).length(), BELT_WIDTH)
	_place_slats()


func _physics_process(delta: float) -> void:
	if pile == null:
		return
	var speed: float = GameState.progress.stat(Progress.BELT_SPEED, 1.0) if GameState.progress != null else 1.0
	_scroll = fposmod(_scroll + delta * speed * 0.25, 1.0)
	_place_slats()
	if not GameState.simulation_running() or pile.count() == 0:
		_timer = 0.0
		return
	_timer += delta * speed
	if _timer < 1.0:
		return
	var room: int = _hopper_room()
	if room <= 0:
		_timer = 1.0
		return
	_timer -= 1.0
	var batch: int = roundi(GameState.progress.stat(&"belt_batch", 1.0)) if GameState.progress != null else 1
	_send_batch(mini(batch, mini(room, pile.count())))


## Pieces already riding the belt (or dropping from a crane) haven't joined
## the queue yet. Reserve their places too, but not purely decorative flights.
func _hopper_room() -> int:
	var room: int = recycler.capacity() - recycler.queue.size()
	if room <= 0:
		return 0
	for flight: Juice.Flight in juice._flights:
		if flight.active and flight.goal == Juice.Goal.HOPPER:
			room -= 1
			if room == 0:
				break
	return room


## Start side by side, oldest first. Each rider keeps its own combo and
## uses the usual delivery path, even if the animation pool is full.
func _send_batch(count: int) -> void:
	var from: Vector3 = global_position + Vector3.UP * 0.06
	for i: int in count:
		var info: Vector4 = pile.piece_info(0)
		var combo: float = pile.piece_combo(0)
		if not GameState.hold_remove_type(int(info.x)):
			break
		pile.remove_first()
		var lane: float = (float(i) + 0.5) / float(count) - 0.5
		var start: Vector3 = from + global_basis.x * (BELT_WIDTH * lane)
		juice.launch_to_hopper(int(info.x), info.y, info.z, info.w * HoldPile.PILE_SCALE, start, 0.0,
				feel.belt_ride_time, 0.12, combo)


func _place_slats() -> void:
	var span: float = (_end - _start).length()
	for i: int in SLATS:
		var f: float = fposmod(float(i) / float(SLATS) + _scroll, 1.0)
		_slats.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.004, -f * span)))
