class_name ChatEvents
extends Node3D
## Shows chat events in the world (spec sections 13.2 / 13.3). StreamManager
## decides WHEN; this decides HOW. Each event is a ChatAct (scripts/stream/
## acts/) and this node gives them what they share:
##   - spots near your boat (thick trash for help, clean water for dumps)
##   - help: take trash, pay the chat share (BigTools.haul), show flights
##   - sabotage: plan a dump (cells + pieces), check it can't trap you
##     (DumpPlanner on a worker thread), then land it bit by bit, never
##     within StreamDef.safe_radius of your hull
##   - "The sea parts!": after a dump, if you lost too much room anyway (you
##     sailed into it), a wave pushes the trash back from your boat
##   - name tags over the props, the Chat Shield bubble
## Each live act borrows its own set of props, even for simultaneous repeats.

signal finished(e: Dictionary, pieces: int)

const CREATURE_SHADER: Shader = preload("res://shaders/creature.gdshader")
const CREATURE_OUTLINE: Shader = preload("res://shaders/creature_outline.gdshader")
const SHIELD_SHADER: Shader = preload("res://shaders/chat_shield.gdshader")
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
const HUGE_AABB := AABB(Vector3(-5000.0, -200.0, -5000.0), Vector3(10000.0, 600.0, 10000.0))
const TAG_POOL: int = 10
## Spots are kept this far inside the edge of the sea (m).
const EDGE_MARGIN: float = 12.0
## The bubble: seconds to grow in, stay, and fade.
const SHIELD_IN: float = 0.35
const SHIELD_HOLD: float = 1.6
const SHIELD_OUT: float = 0.5

## One planned dump: the cells it lands on, pieces per cell, and when each
## lands (`keys`: a number the act counts up, e.g. metres along its path).
class Dump:
	var cells := PackedInt32Array()
	var adds := PackedInt32Array()
	var keys := PackedFloat32Array()
	var next: int = 0
	## Pieces that couldn't land (too close to you by then, or a full cell).
	var lost: int = 0
	## Open water you could reach before (from the check).
	var before: int = 0
	## 0 = first spot, 1+ = moved away, -1 = trimmed (see DumpPlanner).
	var choice: int = 0
	var ready: bool = false
	var job: DumpPlanner.Job
	var candidates: Array[Dump] = []

	func total() -> int:
		var n: int = 0
		for a: int in adds:
			n += a
		return n

	func done() -> bool:
		return ready and next >= cells.size()

var def: StreamDef
var world: World
var field: TrashField
var boat: Boat
var juice: Juice
var fx: ToonFx
var big_tools: BigTools
var ocean: Ocean
var renderer: TrashRenderer
var rng := RandomNumberGenerator.new()
## Pieces help events may still take this frame / dumps may still land
## (all running acts share these limits instead of multiplying the work).
var take_budget: int = 0
var land_budget: int = 0
## Times "The sea parts!" had to rescue you, and the smallest room you had
## after a dump (Chaos Mode reports these).
var rescues: int = 0
var smallest_room: int = 1 << 30
var checks: int = 0
var check_ms_max: float = 0.0
var trimmed: int = 0
var moved: int = 0

var _acts: Array[ChatAct] = []
var _first_turn: int = 0
var _props: Dictionary[String, Node3D] = {}
## The first instance uses the original prop names. Extra copies share the
## same meshes but not transforms, animation, materials or visibility.
var _prop_suffix: String = ""
var _tags: Array[Label3D] = []
var _tag_free := PackedByteArray()
var _shield: MeshInstance3D
var _shield_mat: ShaderMaterial
var _shield_t: float = -1.0
var _rescue_wait: float = -1.0
var _rescue_floor: int = 0
var _rescue_job: DumpPlanner.Job
var _types := PackedInt32Array()
var _keys := PackedInt32Array()
var _cells := PackedInt32Array()
## Pieces still falling: [seconds left, cell, type, act].
var _falling: Array[Array] = []
## dump_path's "already have this cell" marks (all zero between calls).
var _seen_mark := PackedByteArray()
## How long building the event models took at load (ms, F1).
var prebuild_ms: float = 0.0
## Shapes built at load, by prop name (see _prebuild_props).
var _mesh_cache: Dictionary[String, Mesh] = {}


func setup(stream_def: StreamDef, the_world: World) -> void:
	def = stream_def
	world = the_world
	field = world.field
	boat = world.boat_node()
	juice = world.juice
	fx = world.fx
	big_tools = world.big_tools
	ocean = world.ocean_node()
	renderer = world.trash_renderer
	name = "ChatEvents"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rng.randomize()
	for k: int in TAG_POOL:
		var l := Label3D.new()
		l.name = "NameTag%d" % k
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.font = UiTheme.display_font()
		l.font_size = 40
		l.outline_size = 14
		l.outline_modulate = Color(0.1, 0.06, 0.03)
		l.no_depth_test = true
		l.render_priority = 5
		l.outline_render_priority = 4
		l.visible = false
		l.top_level = true
		add_child(l)
		_tags.append(l)
	_tag_free.resize(TAG_POOL)
	_tag_free.fill(1)
	EventBus.settings_changed.connect(_on_tag_setting)
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = SHIELD_SHADER
	_shield = MeshInstance3D.new()
	_shield.name = "ChatShield"
	_shield.mesh = StreamModels.shield()
	_shield.material_override = _shield_mat
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.top_level = true
	_shield.visible = false
	add_child(_shield)
	_prebuild_props()


## The sea animals' own shape of this kind, or a new one if there's none.
func _animal_shape(kind: StringName, make: Callable) -> Mesh:
	var shared: Mesh = world.wildlife.shared_shape(kind) if world.wildlife != null else null
	return shared if shared != null else make.call()


## Builds every event's 3D shapes now, while the game loads, so the first
## cargo ship or tornado doesn't freeze the game for a moment when it
## appears. Only the shapes: each model joins the world the first time an
## event uses it (prop() / creature_multimesh() find the shape here). Even
## hidden, 20-odd models waiting in the world cost the graphics card about
## 0.25 ms a frame, so they don't wait there.
func _prebuild_props() -> void:
	var t0: int = Time.get_ticks_usec()
	# The gulls and the whale borrow the sea animals' shapes (one copy each).
	_mesh_cache["SeagullSquad"] = _animal_shape(&"gull_flying", CreatureModels.gull_flying)
	_mesh_cache["HungryWhale"] = _animal_shape(&"whale", CreatureModels.whale)
	_mesh_cache["EcoBomb"] = StreamModels.eco_bomb()
	for k: int in ActFleet.COLORS.size():
		_mesh_cache["FleetBoat%d" % k] = StreamModels.cleanup_boat(ActFleet.COLORS[k])
	_mesh_cache["TsunamiWave"] = StreamModels.wave()
	_mesh_cache["Seaplane"] = StreamModels.seaplane()
	_mesh_cache["SeaplaneProp"] = StreamModels.propeller()
	_mesh_cache["SeaplaneBanner"] = StreamModels.banner()
	_mesh_cache["GarbageTruck"] = StreamModels.garbage_truck()
	# Every meteor shares one rock.
	var rock: ArrayMesh = StreamModels.meteor()
	var meteors: StreamEventDef = def.event_for(&"sabotage", 3)
	for k: int in maxi(meteors.count if meteors else 1, 1):
		_mesh_cache["Meteor%d" % k] = rock
	_mesh_cache["CargoShip"] = StreamModels.cargo_ship()
	for k: int in ActCargo.DROPS.size():
		_mesh_cache["CargoBox%d" % k] = StreamModels.container(k * 2 + 1)
	_mesh_cache["Trashnado"] = StreamModels.tornado()
	_mesh_cache["TrashnadoDebris"] = StreamModels.tornado_debris()
	_mesh_cache["FollowBalloon"] = StreamModels.star_balloon()
	_mesh_cache["LikeBalloon"] = StreamModels.heart_balloon()
	prebuild_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func can_run(e: Dictionary) -> bool:
	var d: StreamEventDef = def.event_for(StringName(String(e.get("kind", "help"))), int(e.get("tier", 1)))
	return d != null and running() < def.max_running and boat != null and field != null


## A shorter act can finish before an older copy. Reuse its slot without
## borrowing a prop from a sibling that's still animating (even if hidden).
func _free_copy(id: StringName) -> int:
	var used: int = 0
	for other: ChatAct in _acts:
		if other.def.id == id:
			used |= 1 << other.copy_index
	var index: int = 0
	while (used & (1 << index)) != 0:
		index += 1
	return index


## Starts an event (StreamManager checked can_run).
func run(e: Dictionary) -> void:
	var d: StreamEventDef = e["def"]
	var act: ChatAct = _make_act(d.id)
	if act == null:
		return
	act.setup(self, e, d)
	act.copy_index = _free_copy(d.id)
	_acts.append(act)
	# Every act borrows all its props synchronously in begin().
	_prop_suffix = "_%d" % act.copy_index if act.copy_index > 0 else ""
	act.begin()
	_prop_suffix = ""
	# Main Character (Streamer keystone): every chat cleanup also spins up a
	# whirlpool round your boat.
	if d.kind == &"help" and GameState.progress != null and GameState.progress.perk(&"perk_main_character") \
			and not big_tools.is_busy(&"whirlpool"):
		big_tools.fire(&"whirlpool", boat.global_position, def.main_character_radius, def.main_character_pieces)


## How many events are running (the F2 panel). Follows and likes don't take a
## place from an event somebody paid for.
func running() -> int:
	var n: int = 0
	for act: ChatAct in _acts:
		if not act.e.has("social"):
			n += 1
	return n


## Is a follower's (or the likes') balloon in the air right now?
func social_running(what: StringName) -> bool:
	for act: ChatAct in _acts:
		if act.e.get("social", &"") == what:
			return true
	return false


## Where the newest event is happening (its name tag), or your boat.
func focus() -> Vector3:
	for k: int in range(_acts.size() - 1, -1, -1):
		var tag_label: Label3D = _acts[k].name_tag
		# Even hidden labels are updated so the event camera can follow them.
		if tag_label != null:
			return tag_label.global_position
	return boat.global_position


## Fills `into` with the names floating over the running events, for
## ViewerNames. Followers' and likes' balloons are left out: they come often,
## and their alert cards already say who it was. Empty in the quiet text modes.
func name_tags(into: Array[Label3D]) -> void:
	into.clear()
	for act: ChatAct in _acts:
		if act.name_tag != null and act.name_tag.visible and not act.e.has("social"):
			into.append(act.name_tag)


## The bubble deflects part of a load. The viewer's act still plays in full.
func deflect() -> void:
	_shield_t = 0.0
	_shield.visible = true
	AudioBus.play(&"shield_block")
	# The viewer's card already shows the exact reduction.
	if juice.wants_flavor():
		juice.flavor_popup("SHIELD!  -%d%% load" % roundi((1.0 - def.shield_share) * 100.0),
				boat.global_position + Vector3.UP * 4.0, def.help_color, true)
	fx.flash(boat.global_position + Vector3.UP * 2.0, 2.0, Color(0.6, 1.0, 1.0))


func _make_act(id: StringName) -> ChatAct:
	match id:
		&"seagull_squad":
			return ActSeagulls.new()
		&"cleanup_bomb":
			return ActCleanupBomb.new()
		&"hungry_whale":
			return ActWhale.new()
		&"cleanup_fleet":
			return ActFleet.new()
		&"tsunami_of_clean":
			return ActTsunami.new()
		&"litterbug":
			return ActLitterbug.new()
		&"garbage_truck":
			return ActTruck.new()
		&"meteor_shower":
			return ActMeteors.new()
		&"cargo_spill":
			return ActCargo.new()
		&"trashnado":
			return ActTrashnado.new()
		&"new_follower", &"stream_likes":
			return ActBalloon.new()
	return null


func _process(delta: float) -> void:
	take_budget = world.late_game.pieces_per_frame
	land_budget = def.dump_per_frame
	_update_falling(delta)
	# Rotate first use of the shared frame budgets. A giant wave shouldn't
	# take every turn while a second viewer's whale swims through trash.
	var k: int = _first_turn if _first_turn < _acts.size() else 0
	_first_turn = k + 1
	for _turn: int in _acts.size():
		if k >= _acts.size():
			k = 0
		var act: ChatAct = _acts[k]
		if act.update(delta) and act.pending_falls == 0:
			act.finish()
			_acts.remove_at(k)
			if act.dump != null:
				# Nearby finishes share the earliest check and strongest safety floor.
				if _rescue_wait < 0.0:
					_rescue_wait = def.rescue_check_seconds
				_rescue_floor = maxi(_rescue_floor, mini(def.min_escape_area, act.dump.before))
			finished.emit(act.e, act.pieces)
		else:
			k += 1
	_update_shield(delta)
	_update_rescue(delta)


# =============================================================================
# Where things happen
# =============================================================================

func boat_xz() -> Vector2:
	return Vector2(boat.global_position.x, boat.global_position.z)


## The way the bow points, on the water.
func boat_forward() -> Vector2:
	return Vector2(-sin(boat.heading), -cos(boat.heading))


func sea_y(x: float, z: float) -> float:
	return WaveMath.height_at(x, z, WaveMath.shader_time)


func hull_segment() -> Vector4:
	return HullShape.hull_segment(boat.boat_def, boat.global_position, boat.heading)


## How close (m from the hull's middle line) dumped trash may land.
func keep_out() -> float:
	return def.safe_radius + boat.boat_def.waterline_half_width


## Keeps a point inside the sea, EDGE_MARGIN from its edge.
func in_sea(p: Vector2) -> Vector2:
	var lo: Vector2 = field.origin + Vector2.ONE * EDGE_MARGIN
	var hi: Vector2 = field.origin + Vector2.ONE * (float(field.size) * field.cell_size - EDGE_MARGIN)
	return p.clamp(lo, hi)


## A spot `dmin`..`dmax` m from your boat: with the most trash nearby
## (`want_trash`, for help), or the least (for dumps: they show best on clean
## water). Tries a handful of directions.
func pick_spot(dmin: float, dmax: float, want_trash: bool, tries: int = 12) -> Vector2:
	var best := Vector2.ZERO
	var best_score: float = -INF
	var home: Vector2 = boat_xz()
	for k: int in tries:
		var a: float = rng.randf() * TAU
		var p: Vector2 = in_sea(home + Vector2(cos(a), sin(a)) * rng.randf_range(dmin, dmax))
		var n: float = float(field.count_near(p.x, p.y, 6.0))
		var score: float = n if want_trash else -n
		score += rng.randf() * 3.0
		if score > best_score:
			best_score = score
			best = p
	return best


## The chat's help strength (merged floods, Hype Boost skills).
func help_power(e: Dictionary) -> float:
	return float(e.get("strength", 1.0)) * _stat(&"chat_help_mult", 1.0)


## The chat's sabotage strength (merged floods; Thick Skin makes it weaker).
func dump_power(e: Dictionary) -> float:
	return float(e.get("strength", 1.0)) * _stat(&"sabotage_mult", 1.0)


func _stat(id: StringName, fallback: float) -> float:
	return GameState.progress.stat(id, fallback) if GameState.progress != null else fallback


# =============================================================================
# Help: take, pay, show
# =============================================================================

## Takes up to `limit` pieces within `radius` of `center`, nearest first,
## pays the chat share and shows a few flying to the Recycler. Returns how many.
func take_circle(act: ChatAct, center: Vector2, radius: float, limit: int, from: Vector3 = Vector3.INF) -> int:
	var want: int = mini(limit, take_budget)
	if want <= 0:
		return 0
	_types.clear()
	_keys.clear()
	field.cells_in_circle(center, radius, _cells)
	var got: int = 0
	for i: int in _cells:
		if got >= want:
			break
		got += field.take_from_cell(i, center, radius, want - got, _types, _keys)
	if got > 0:
		take_budget -= got
		pay(act, _types, _keys, Vector3(center.x, 0.0, center.y) if from == Vector3.INF else from)
	return got


## Empties whole cells in order (the act sorted them by `at`, e.g. metres
## along a sweep) up to the one whose `at` is past `upto`, as many as the
## frame (and the act's quota) allows. Returns the index to carry on from.
func take_cells(act: ChatAct, cells: PackedInt32Array, at: PackedFloat32Array, upto: float, from_index: int) -> int:
	_types.clear()
	_keys.clear()
	var k: int = from_index
	while k < cells.size() and at[k] <= upto and take_budget > 0 and act.left() > _types.size():
		var want: int = mini(take_budget, act.left() - _types.size())
		var got: int = field.take_from_cell(cells[k], Vector2.ZERO, INF, want, _types, _keys)
		take_budget -= got
		if field.count[cells[k]] == 0 or got < want:
			k += 1
	if not _types.is_empty():
		var i0: int = floori(float(_keys[0]) / float(TrashField.SLOTS))
		var c: Vector2 = field.cell_center(field.cell_of_index(i0))
		pay(act, _types, _keys, Vector3(c.x, 0.0, c.y))
	return k


## Pays chat's share for pieces just taken and shows some flying home.
func pay(act: ChatAct, types: PackedInt32Array, keys: PackedInt32Array, from: Vector3) -> void:
	var share: float = def.help_payout * _stat(&"chat_coin_mult", 1.0)
	big_tools.haul(types, from, &"chat", 0.0, share)
	act.pieces += types.size()
	var shown: int = mini(act.flights_left, mini(types.size(), juice.free_flights() - 10))
	for k: int in maxi(shown, 0):
		big_tools.show_flight(keys[k], types[k], rng.randf() * 0.3, rng.randf_range(0.8, 1.3),
				rng.randf_range(2.5, 6.0))
	act.flights_left -= maxi(shown, 0)


# =============================================================================
# Sabotage: plan, check, land
# =============================================================================

## Prepares the "can't trap you" check on a dump. `make` (offset: Vector2) ->
## Dump builds the dump moved by `offset` m; it is tried where it is, then
## moved `away` (a direction) by StreamDef.relocate_step each try.
func plan_dump(make: Callable, away: Vector2) -> Dump:
	var first: Dump = make.call(Vector2.ZERO)
	# The backup spots are the same dump slid further away (cheap: no need
	# to work out every cell again).
	for k: int in def.relocate_tries:
		first.candidates.append(_shifted(first, away * def.relocate_step * float(k + 1)))
	return first


## Only the safety decisions take turns, not the animations. Two harmless
## half-rings could otherwise combine to trap the boat. Check each new plan
## against the actual field plus all earlier trash that's still on its way.
func _start_check(d: Dump) -> void:
	for act: ChatAct in _acts:
		if act.dump == d:
			break
		if act.dump != null and not act.dump.ready:
			return
	var job: DumpPlanner.Job = _boat_check()
	job.counts = field.count.duplicate()
	for act: ChatAct in _acts:
		var other: Dump = act.dump
		if other != null and other.ready:
			DumpPlanner.reserve(job.counts, other.cells, other.adds, other.next)
	for fall: Array in _falling:
		var cell: int = int(fall[1])
		job.counts[cell] = mini(job.counts[cell] + 1, TrashField.SLOTS)
	job.plans_cells.append(d.cells)
	job.plans_adds.append(d.adds)
	for c: Dump in d.candidates:
		job.plans_cells.append(c.cells)
		job.plans_adds.append(c.adds)
	d.job = job
	job.start()


## `src` slid `offset` metres (whole cells): cells off the map or too close
## to your hull drop out, and each keeps its landing key.
func _shifted(src: Dump, offset: Vector2) -> Dump:
	var d := Dump.new()
	var dx: int = roundi(offset.x / field.cell_size)
	var dz: int = roundi(offset.y / field.cell_size)
	var hull: Vector4 = hull_segment()
	var keep: float = keep_out()
	var n_side: int = field.size
	for k: int in src.cells.size():
		var i: int = src.cells[k]
		var x: int = i % n_side + dx
		@warning_ignore("integer_division")
		var z: int = i / n_side + dz
		if x < 0 or z < 0 or x >= n_side or z >= n_side:
			continue
		var j: int = z * n_side + x
		if HullShape.distance_to_segment(field.cell_center(Vector2i(x, z)), hull) < keep:
			continue
		var n: int = mini(src.adds[k], TrashField.SLOTS - field.count[j])
		if n <= 0:
			continue
		d.cells.append(j)
		d.adds.append(n)
		d.keys.append(src.keys[k])
	return d


## True once the check is done (the dump then holds the chosen cells).
func dump_ready(d: Dump) -> bool:
	if d.ready:
		return true
	if d.job == null:
		_start_check(d)
		return false
	if not d.job.done():
		return false
	var r: DumpPlanner.Result = d.job.result
	d.job = null
	checks += 1
	check_ms_max = maxf(check_ms_max, r.ms)
	d.before = r.before
	d.choice = r.choice
	if r.choice > 0:
		var c: Dump = d.candidates[r.choice - 1]
		d.cells = c.cells
		d.adds = c.adds
		d.keys = c.keys
		moved += 1
	elif r.choice < 0:
		# Trimmed: keep the cells the check kept, with their landing keys.
		var key_of: Dictionary[int, float] = {}
		for k: int in d.cells.size():
			key_of[d.cells[k]] = d.keys[k]
		d.cells = r.cells
		d.adds = r.adds
		d.keys = PackedFloat32Array()
		for i: int in d.cells:
			d.keys.append(key_of.get(i, 0.0))
		trimmed += 1
	d.candidates.clear()
	d.ready = true
	return true


## The cells of a filled circle: thick in the middle, thinner at the edge,
## `pieces` in all. Never near your hull. All land at `key`.
func dump_disc(center: Vector2, radius: float, pieces: int, per_cell: int, key: float, into: Dump = null) -> Dump:
	var d: Dump = into if into != null else Dump.new()
	var lo: Vector2i = field.world_to_cell(center.x - radius, center.y - radius)
	var hi: Vector2i = field.world_to_cell(center.x + radius, center.y + radius)
	var hull: Vector4 = hull_segment()
	var keep: float = keep_out()
	var order := PackedInt64Array()
	for z: int in range(maxi(lo.y, 0), mini(hi.y, field.size - 1) + 1):
		for x: int in range(maxi(lo.x, 0), mini(hi.x, field.size - 1) + 1):
			var cc: Vector2 = field.cell_center(Vector2i(x, z))
			var dist: float = cc.distance_to(center)
			if dist > radius or HullShape.distance_to_segment(cc, hull) < keep:
				continue
			order.append((int(dist * 1024.0) << 32) | (z * field.size + x))
	order.sort()
	var left: int = pieces
	for key64: int in order:
		if left <= 0:
			break
		var i: int = key64 & TrashField.MASK32
		var dist: float = float(key64 >> 32) / 1024.0
		var want: int = maxi(roundi(float(per_cell) * lerpf(1.2, 0.5, dist / maxf(radius, 0.01)) + rng.randf_range(-1.0, 1.0)), 1)
		var room: int = TrashField.SLOTS - field.count[i]
		var n: int = mini(mini(want, room), left)
		if n <= 0:
			continue
		d.cells.append(i)
		d.adds.append(n)
		d.keys.append(key)
		left -= n
	return d


## The cells along a path (points on the water) up to `half_width` m from it:
## `pieces` spread along it; each lands at its distance along the path (m).
func dump_path(points: PackedVector2Array, half_width: float, pieces: int, per_cell: int) -> Dump:
	var d := Dump.new()
	var hull: Vector4 = hull_segment()
	var keep: float = keep_out()
	var hw2: float = half_width * half_width
	var n_side: int = field.size
	var cs: float = field.cell_size
	var ox: float = field.origin.x + cs * 0.5
	var oz: float = field.origin.y + cs * 0.5
	if _seen_mark.size() != n_side * n_side:
		_seen_mark.resize(n_side * n_side)
	var touched := PackedInt32Array()
	# (distance along the path in 1/64 m << 32) | cell, sorted = landing order.
	var order := PackedInt64Array()
	var along: float = 0.0
	for s: int in points.size() - 1:
		var a: Vector2 = points[s]
		var ab: Vector2 = points[s + 1] - a
		var seg_len: float = ab.length()
		var len2: float = maxf(ab.length_squared(), 0.000001)
		var lo: Vector2i = field.world_to_cell(minf(a.x, a.x + ab.x) - half_width, minf(a.y, a.y + ab.y) - half_width)
		var hi: Vector2i = field.world_to_cell(maxf(a.x, a.x + ab.x) + half_width, maxf(a.y, a.y + ab.y) + half_width)
		for z: int in range(maxi(lo.y, 0), mini(hi.y, n_side - 1) + 1):
			var cz: float = oz + float(z) * cs
			for x: int in range(maxi(lo.x, 0), mini(hi.x, n_side - 1) + 1):
				var i: int = z * n_side + x
				if _seen_mark[i] == 1:
					continue
				var cc := Vector2(ox + float(x) * cs, cz)
				var t: float = clampf((cc - a).dot(ab) / len2, 0.0, 1.0)
				if cc.distance_squared_to(a + ab * t) > hw2 or HullShape.distance_to_segment(cc, hull) < keep:
					continue
				_seen_mark[i] = 1
				touched.append(i)
				order.append((int((along + seg_len * t) * 64.0) << 32) | i)
		along += seg_len
	for i: int in touched:
		_seen_mark[i] = 0
	if order.is_empty():
		return d
	order.sort()
	var each: float = float(pieces) / float(order.size())
	var left: int = pieces
	for key64: int in order:
		if left <= 0:
			break
		var i: int = key64 & TrashField.MASK32
		var want: int = clampi(roundi(each + rng.randf_range(-0.6, 0.6) * maxf(each, 1.0)), 0, per_cell * 2)
		var n: int = mini(mini(want, TrashField.SLOTS - field.count[i]), left)
		if n <= 0:
			continue
		d.cells.append(i)
		d.adds.append(n)
		d.keys.append(float(key64 >> 32) / 64.0)
		left -= n
	return d


## Lands every planned cell whose key is <= `upto` (as many as the frame
## allows). `seen` pieces visibly fall from `from` first (they join the sea
## when they land). Returns how many pieces landed or are falling.
func land(act: ChatAct, d: Dump, upto: float, from: Vector3, seen: int) -> int:
	if not d.ready:
		return 0
	var hull: Vector4 = hull_segment()
	var keep: float = keep_out()
	var count: int = 0
	while d.next < d.cells.size() and d.keys[d.next] <= upto and land_budget > 0:
		var i: int = d.cells[d.next]
		var n: int = mini(d.adds[d.next], land_budget)
		if n < d.adds[d.next]:
			d.adds[d.next] -= n # Finish this cell on the next turn.
		else:
			d.next += 1
		land_budget -= n
		var cc: Vector2 = field.cell_center(field.cell_of_index(i))
		if HullShape.distance_to_segment(cc, hull) < keep:
			d.lost += n
			continue
		for k: int in n:
			var ty: int = act.trash_type()
			if seen > 0 and juice.free_flights() > 12:
				seen -= 1
				var dur: float = rng.randf_range(0.7, 1.2)
				var paint: float = float(renderer.paint_index(ty, rng.randf()))
				var to := Vector3(cc.x + rng.randf_range(-0.4, 0.4), sea_y(cc.x, cc.y), cc.y + rng.randf_range(-0.4, 0.4))
				var t: TrashType = field.types[ty]
				juice.launch_fall(ty, paint, rng.randf(), lerpf(t.scale_range.x, t.scale_range.y, 0.6),
						from + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)), to, 0.0, dur,
						rng.randf_range(0.5, 2.5))
				_falling.append([dur, i, ty, act])
				act.pending_falls += 1
			elif field.add_piece(i, ty) >= 0:
				act.pieces += 1
			else:
				d.lost += 1
			count += 1
	return count


func _update_falling(delta: float) -> void:
	var k: int = 0
	while k < _falling.size():
		var f: Array = _falling[k]
		f[0] = float(f[0]) - delta
		if float(f[0]) > 0.0:
			k += 1
			continue
		var act: ChatAct = f[3]
		act.pending_falls -= 1
		var i: int = int(f[1])
		var cc: Vector2 = field.cell_center(field.cell_of_index(i))
		if HullShape.distance_to_segment(cc, hull_segment()) >= keep_out() and field.add_piece(i, int(f[2])) >= 0:
			act.pieces += 1
		_falling.remove_at(k)


# =============================================================================
# "The sea parts!" (a safety net after every dump)
# =============================================================================

func _update_rescue(delta: float) -> void:
	if _rescue_job != null:
		if not _rescue_job.done():
			return
		var room: int = _rescue_job.result.before
		_rescue_job = null
		checks += 1
		smallest_room = mini(smallest_room, room)
		if room < _rescue_floor:
			_part_the_sea()
		if _rescue_wait < 0.0:
			_rescue_floor = 0
		return
	if _rescue_wait < 0.0:
		return
	_rescue_wait -= delta
	if _rescue_wait > 0.0:
		return
	_rescue_wait = -1.0
	_rescue_job = _boat_check()
	_rescue_job.counts = field.count.duplicate()
	_rescue_job.start()


func _boat_check() -> DumpPlanner.Job:
	var job := DumpPlanner.Job.new()
	job.size = field.size
	var bc: Vector2i = field.world_to_cell(boat.global_position.x, boat.global_position.z)
	job.start_cell = field.index_of(bc.clamp(Vector2i.ZERO, Vector2i(field.size - 1, field.size - 1)))
	job.pass_limit = maxi(field.navigable_threshold, boat.boat_def.plough_max_cell)
	job.cap = def.min_escape_area
	return job


func _exit_tree() -> void:
	if _rescue_job != null:
		_rescue_job.join()
	for act: ChatAct in _acts:
		if act.dump != null and act.dump.job != null:
			act.dump.job.join()


## Pushes the trash out of a circle round your boat big enough to move in
## (moved, not cleaned: the % doesn't change).
func _part_the_sea() -> void:
	rescues += 1
	var c: Vector2 = boat_xz()
	var r: float = sqrt(float(def.min_escape_area) / PI) + 1.5
	var point := Vector4(c.x, c.y, c.x, c.y)
	var lo: Vector2i = field.world_to_cell(c.x - r, c.y - r)
	var hi: Vector2i = field.world_to_cell(c.x + r, c.y + r)
	for z: int in range(maxi(lo.y, 0), mini(hi.y, field.size - 1) + 1):
		for x: int in range(maxi(lo.x, 0), mini(hi.x, field.size - 1) + 1):
			var cell := Vector2i(x, z)
			var i: int = field.index_of(cell)
			if field.count[i] == 0:
				continue
			var off: Vector2 = field.cell_center(cell) - c
			if off.length() > r:
				continue
			var side: Vector2 = off.normalized() if off.length() > 0.01 else Vector2.RIGHT
			field.shove_cell(i, side, point, r + 0.6, ceili(r) + 14)
	var at := Vector3(c.x, 0.0, c.y)
	juice.pulse_ring(at, r, true)
	ocean.add_ripple(at, 2.5)
	AudioBus.play(&"sea_parts")
	juice.popup("THE SEA PARTS!", at + Vector3.UP * 5.0, def.help_color, true, true)


# =============================================================================
# Name tags, creatures, the shield
# =============================================================================

func _on_tag_setting(_section: StringName, key: StringName) -> void:
	if key == &"popups":
		for k: int in TAG_POOL:
			_tags[k].visible = _tag_free[k] == 0 and Settings.popups == Settings.Popups.ALL


## A floating name over a prop (`color` = help or sabotage). Free it with untag().
func tag(text: String, color: Color) -> Label3D:
	for k: int in TAG_POOL:
		if _tag_free[k] == 1:
			_tag_free[k] = 0
			var l: Label3D = _tags[k]
			l.text = text
			l.modulate = color.lightened(0.35)
			# Cards and results already credit the viewer in quiet modes.
			l.visible = Settings.popups == Settings.Popups.ALL
			l.layers = ViewerNames.SEEN
			return l
	return null


func untag(l: Label3D) -> void:
	if l == null:
		return
	var k: int = _tags.find(l)
	if k >= 0:
		_tag_free[k] = 1
		l.visible = false


## Help or sabotage colour (the colorblind palette swaps them).
func kind_color(kind: StringName) -> Color:
	if Settings.colorblind_palette:
		return def.help_color_colorblind if kind == &"help" else def.sabotage_color_colorblind
	return def.help_color if kind == &"help" else def.sabotage_color


## A MultiMesh of animals using the wildlife shader (the gulls, the whale),
## built once (`make` () -> ArrayMesh) and reused.
func creature_multimesh(node_name: String, make: Callable, count: int, params: Dictionary) -> MultiMeshInstance3D:
	var key_name: String = node_name + _prop_suffix
	if _props.has(key_name):
		return _props[key_name] as MultiMeshInstance3D
	var mesh: Mesh = _mesh_cache[node_name] if _mesh_cache.has(node_name) else make.call()
	var outline := ShaderMaterial.new()
	outline.shader = CREATURE_OUTLINE
	var mat := ShaderMaterial.new()
	mat.shader = CREATURE_SHADER
	mat.next_pass = outline
	for key: StringName in params:
		mat.set_shader_parameter(key, params[key])
		outline.set_shader_parameter(key, params[key])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for k: int in count:
		mm.set_instance_transform(k, HIDDEN)
	mm.custom_aabb = HUGE_AABB
	var mmi := MultiMeshInstance3D.new()
	mmi.name = key_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.top_level = true
	mmi.visible = false
	add_child(mmi)
	_props[key_name] = mmi
	return mmi


## A toon-shaded prop, built once by `make` (() -> Mesh) and reused by every
## later event of the same kind. Hidden until the act shows it.
func prop(node_name: String, make: Callable, material: Material = null) -> MeshInstance3D:
	var key_name: String = node_name + _prop_suffix
	if _props.has(key_name):
		return _props[key_name] as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = key_name
	mi.mesh = _mesh_cache[node_name] if _mesh_cache.has(node_name) else make.call()
	mi.material_override = material if material != null else ToonMaterials.toon_outlined()
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	_props[key_name] = mi
	return mi


func _update_shield(delta: float) -> void:
	if _shield_t < 0.0:
		return
	_shield_t += delta
	var r: float = boat.boat_def.waterline_half_length + 2.5
	_shield.global_transform = Transform3D(Basis.from_scale(Vector3(r, r * 0.7, r)), boat.global_position)
	var pop: float = 0.0
	if _shield_t < SHIELD_IN:
		pop = _shield_t / SHIELD_IN
	elif _shield_t < SHIELD_IN + SHIELD_HOLD:
		pop = 1.0
	else:
		pop = 1.0 + (_shield_t - SHIELD_IN - SHIELD_HOLD) / SHIELD_OUT
	_shield_mat.set_shader_parameter(&"pop", pop)
	_shield_mat.set_shader_parameter(&"flash", maxf(1.0 - _shield_t * 2.5, 0.0))
	if pop >= 2.0:
		_shield_t = -1.0
		_shield.visible = false
