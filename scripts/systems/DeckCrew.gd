class_name DeckCrew
extends Node3D
## Hired workers are independent of the captain's hands, cooldowns and hold.
## They only commit real catches when a swing lands. Nothing carried by the
## animation needs to be saved, recovered or paid again after a boat swap.

const Cast = preload("res://scripts/systems/CrewCast.gd")
const Sailor = preload("res://scripts/entities/CrewSailor.gd")
const RULES: CrewDef = preload("res://data/crew.tres")

enum Phase { LOOK, CAST, PULL }

class Worker:
	var model: Sailor
	var line := Cast.new()
	var phase: Phase = Phase.LOOK
	var timer: float = 0.0
	var rest: float = 0.0
	## A new worker starts at zero when the station changes gear or ships.
	var caught: int = 0
	var started_at: float = 0.0

var _world: World
var _boat: Boat
var _workers: Array[Worker] = []
var _hull: BoatDef
var _ownership: int = -1
var _crew_revision: int = -1
var _next: int = 0
var _no_pending: Array[Vector2i] = []
var pieces_collected: int = 0


func setup(world: World) -> void:
	name = "DeckCrew"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 10 # Pose after the boat moves, like the captain.
	_world = world
	_boat = world.boat_node()
	visible = false
	if GameState.simulation_running():
		refresh()


func count() -> int:
	return _workers.size()


func station_catches(i: int) -> int:
	return _workers[i].caught


func station_seconds(i: int) -> float:
	return GameState.play_time_seconds - _workers[i].started_at


## Called on a change of hull, hires or tools. Speed and reach are read live.
func refresh() -> void:
	var p: Progress = GameState.progress
	var hull: BoatDef = _boat.boat_def
	var want: int = CrewDef.active_count(p, hull)
	while _workers.size() > want:
		var gone: Worker = _workers.pop_back()
		gone.model.hide()
		gone.model.queue_free()
	for i: int in want:
		var gear: ToolDef = CrewDef.equipment(p, i)
		var feet: Vector3 = hull.crew_stations[i]
		var wait: float = float(i) * RULES.stagger
		if i < _workers.size():
			var old: Worker = _workers[i]
			if _hull == hull and old.line.tool.progress == p:
				if old.line.tool.def == gear:
					continue
				# An unfinished cast owns nothing. A landed catch is already
				# paid into the Recycler; switching can't skip its cooldown.
				if old.line.continuing:
					wait = RULES.pull_seconds + old.rest
				else:
					wait = maxf(0.0, old.timer + (old.rest if old.phase == Phase.PULL else 0.0))
			old.model.hide()
			old.model.queue_free()
		var w := Worker.new()
		w.line.tool = CleanupTool.create(gear, p)
		w.timer = wait
		w.started_at = GameState.play_time_seconds
		w.model = Sailor.new()
		w.model.build(i, feet, gear.kind)
		add_child(w.model)
		if i == _workers.size():
			_workers.append(w)
		else:
			_workers[i] = w
	visible = want > 0
	if visible:
		global_transform = _boat.global_transform
		if _hull != hull:
			reset_physics_interpolation()
	_hull = hull
	_ownership = p.owned_tools.size()
	_crew_revision = p.crew_revision
	_next %= maxi(want, 1)


func _physics_process(delta: float) -> void:
	if _boat == null or not GameState.simulation_running():
		visible = false
		return
	var p: Progress = GameState.progress
	if _hull != _boat.boat_def or count() != CrewDef.active_count(p, _hull) \
			or _ownership != p.owned_tools.size() or _crew_revision != p.crew_revision:
		refresh()
	if _workers.is_empty():
		return
	visible = true
	global_transform = _boat.global_transform
	# One grid operation per tick, round robin. A ready worker can wait an
	# extra tick without paying twice or starting a second swing.
	var available: bool = true
	var first: int = _next
	for k: int in count():
		var i: int = (first + k) % count()
		var w: Worker = _workers[i]
		w.timer -= delta
		if available and w.timer <= 0.0 and w.phase != Phase.PULL:
			_work(w)
			available = false
			_next = (i + 1) % count()
		var amount: float = 0.0
		if w.phase == Phase.CAST:
			amount = 1.0 - smoothstep(0.0, RULES.cast_seconds, w.timer)
		elif w.phase == Phase.PULL:
			amount = smoothstep(0.0, RULES.pull_seconds, w.timer)
			if w.timer <= 0.0:
				w.phase = Phase.LOOK
				w.timer += w.rest
		# Don't fill the first-person view with a rain hat at the rail.
		w.model.visible = _world.view == null or not _world.view.is_active() or _world.walker == null \
				or _world.walker.feet_local().distance_to(w.model.position) > RULES.step_aside_distance
		if w.model.visible:
			var target := Vector3.ZERO
			if amount > 0.0:
				var a: Vector2 = w.line.aim
				target = to_local(Vector3(a.x, 0.0, a.y) + WaveMath.displacement(a.x, a.y, WaveMath.sim_time))
			w.model.pose(delta, amount, target)


func _work(w: Worker) -> void:
	var line: Cast = w.line
	line.place(_hull, w.model.position, global_position, _boat.heading)
	var player: PlayerControl = _world.player_control
	var hovered: Vector2i = player.hovered() if player != null else Cast.MISS
	var pending: Array[Vector2i] = player._pending if player != null else _no_pending
	if w.phase == Phase.LOOK:
		if _world.field.remaining == 0:
			line.cursor = 0
			w.timer = RULES.retry_seconds
		elif line.scan(_world.field, false, hovered, pending):
			w.phase = Phase.CAST
			w.timer = RULES.cast_seconds
		else:
			w.timer = RULES.retry_seconds if line.cursor == 0 else 0.0
		return
	# Share the renderer's removal allowance with the big tools. Leave a
	# loaded net out for another tick instead of losing its extra capacity.
	var budget: int = RULES.pieces_per_tick
	if _world.late_game != null:
		budget = mini(budget, _world.late_game.pieces_per_frame - _world.field.pending_removed.size())
	if budget <= 0:
		w.timer = 0.0
		return
	var first: bool = not line.continuing
	var caught: bool = line.scan(_world.field, true, hovered, pending, budget, _world.perks_def)
	if first:
		w.rest = RULES.retry_seconds
	if caught:
		w.rest = maxf(0.0, RULES.cycle(line.tool) - RULES.cast_seconds - RULES.pull_seconds)
	if not line.continuing:
		w.phase = Phase.PULL
		w.timer = RULES.pull_seconds
	if not caught:
		return # A miss, or the end of a large catch already paid in batches.
	var at := Vector3(line.aim.x, 0.0, line.aim.y)
	at += WaveMath.displacement(at.x, at.z, WaveMath.sim_time)
	# Explicit 100% share: BigTools uses base values (not the captain's live
	# combo) and skips counting. Credit our crew's real removals exactly once.
	w.caught += line.types.size()
	pieces_collected += line.types.size()
	GameState.count_collected(line.types.size())
	_world.big_tools.haul(line.types, at, &"crew", 0.0, 1.0)
	if CrewDef.powers_rig(line.tool.def):
		if _world.big_tools.coil != null:
			_world.big_tools.coil.feed(at, line.types.size())
		if player != null:
			player.refund_cutter(line.types.size())
	if first or line.mesh_radius > 0.0:
		_show_catch(w, at)


func _show_catch(w: Worker, at: Vector3) -> void:
	var juice: Juice = _world.juice
	if juice == null:
		return
	var line: Cast = w.line
	juice.splash(at, RULES.splash_strength)
	if line.mesh_radius > 0.0:
		juice.pulse_ring(at, line.mesh_radius)
	elif line.tool.def.kind == &"magnet":
		juice.pulse_ring(at, line.tool.area_radius())
	var shown: int = mini(RULES.shown_pieces, juice.free_flights() - RULES.reserve_flights)
	if not w.model.visible or shown <= 0:
		return
	for i: int in mini(shown, line.types.size()):
		var key: int = line.keys[i]
		var cell: int = _world.field.cell_index_of_key(key)
		var slot: int = key % TrashField.SLOTS
		var ty: int = line.types[i]
		var paint: Vector2 = _world.trash_renderer.slot_paint(cell, slot, ty)
		var size: float = _world.trash_renderer.slot_scale(cell, slot, ty)
		var pos: Vector3 = _world.field.slot_world_position(cell, slot)
		pos += WaveMath.displacement(pos.x, pos.z, WaveMath.sim_time)
		pos.y += _world.field.types[ty].waterline_offset
		juice.launch_suck(ty, paint.x, paint.y, size, pos, w.model.tip_node(), w.model.tip_offset(), RULES.flight_seconds)
