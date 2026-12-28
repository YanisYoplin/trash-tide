class_name CleanerDrones
extends Node3D
## The Cleaner Drones (Phase 5, spec section 7, tool 6): little flying
## helpers that clean all by themselves once you own them (a Cleanup Barge or
## bigger has the landing pads).
##
## Each drone loops: take off from its pad -> fly to the thickest trash within
## reach of the boat -> dip down and scoop a net bag full -> fly back over the
## Recycler -> drop the bag in (BigTools.haul pays for it) -> off again. When
## there's nothing in reach it lands and rests a moment before looking again.
## How many fly comes from the Drone Swarm upgrades (stat drone_count), how
## fast from Drone Tuning (drone_speed). The numbers live in LateGameDef.
##
## A drone is just a few MeshInstances moved every frame (16 at most), not a
## physics body.

enum State { PARKED, CLIMB, OUT, DIP, BACK, DROP, HOME }

## One drone.
class Drone:
	var root: Node3D
	var rotors: Array[Node3D] = []
	var bag: MeshInstance3D
	var state: int = State.PARKED
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	## Last position of the moving pad or hopper during this leg of the trip.
	var deck_goal := Vector3.INF
	var yaw: float = 0.0
	var timer: float = 0.0
	## Where it's going to scoop (world X/Z), or INF.
	var spot := Vector2.INF
	var pad: int = 0
	## What's in its bag (trash types) and a few slot keys for the show.
	var load_types := PackedInt32Array()
	var load_keys := PackedInt32Array()
	var spin: float = 0.0
	var bob_phase: float = 0.0
	## Seconds it waits on its pad before looking for trash again.
	var rest: float = 0.0
	# A single beam catch per trip, with a limited number of tries.
	var scans: int = 0
	var next_scan: float = 0.0
	var beam: MeshInstance3D
	var beam_hit := Vector3.ZERO
	var beam_left: float = 0.0

var late: LateGameDef
var field: TrashField
var boat: Boat
var recycler: Recycler
var big_tools: BigTools
var juice: Juice
var ocean: Ocean
var renderer: TrashRenderer

var _drones: Array[Drone] = []
var _tool: CleanupTool
var _rng := RandomNumberGenerator.new()
var _body_mesh: ArrayMesh
var _rotor_mesh: ArrayMesh
var _bag_mesh: ArrayMesh
var _mat: ShaderMaterial
var _cells := PackedInt32Array()
var _launch_gap: float = 0.0
## Spots other drones are heading for near the chunk being searched.
var _near_spots := PackedVector2Array()
const Evolution = preload("res://scripts/systems/GearEvolution.gd")
const Pull = preload("res://scripts/systems/GearPull.gd")
var _evolved: bool = false
var _pickup := Evolution.new()
var _beam_mesh: CylinderMesh


func setup(late_def: LateGameDef, trash_field: TrashField, the_boat: Boat, the_recycler: Recycler,
		tools: BigTools, the_juice: Juice, the_ocean: Ocean, trash_renderer: TrashRenderer) -> void:
	late = late_def
	field = trash_field
	boat = the_boat
	recycler = the_recycler
	big_tools = tools
	juice = the_juice
	ocean = the_ocean
	renderer = trash_renderer
	name = "CleanerDrones"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	_body_mesh = LateGameModels.drone_body()
	_rotor_mesh = LateGameModels.drone_rotor()
	_bag_mesh = LateGameModels.drone_bag()
	_mat = ToonMaterials.toon_outlined()
	refresh()


## Matches the number of drones to what you own (call after buying things
## or changing boats). New drones start parked on their pads.
func refresh() -> void:
	var p: Progress = GameState.progress
	var def: ToolDef = p.tool_of_kind(&"drones") if p != null else null
	_evolved = Evolution.active(Evolution.DRONES, p)
	if _evolved and _beam_mesh == null:
		_build_beam()
	var want: int = 0
	if def != null:
		_tool = CleanupTool.create(def, p)
		want = clampi(int(round(p.stat(Progress.DRONE_COUNT, float(late.drone_count)))), 0, late.max_drones)
	while _drones.size() > want:
		var gone: Drone = _drones.pop_back()
		gone.root.queue_free()
	while _drones.size() < want:
		_drones.append(_make_drone(_drones.size()))
	for i: int in _drones.size():
		var d: Drone = _drones[i]
		d.pad = i
		if _evolved and d.beam == null:
			d.beam = MeshInstance3D.new()
			d.beam.mesh = _beam_mesh
			d.beam.top_level = true
			d.beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			d.beam.visible = false
			d.root.add_child(d.beam)
		if d.state == State.PARKED:
			d.pos = _pad_world(i)
	visible = not _drones.is_empty()


## How many drones are out working (the HUD and tests ask).
func count() -> int:
	return _drones.size()


func busy_count() -> int:
	var n: int = 0
	for d: Drone in _drones:
		if d.state != State.PARKED:
			n += 1
	return n


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	if _drones.is_empty() or _tool == null:
		return
	# Dispatch speeds up only the waits. Count them in ordinary pad seconds
	# so a purchase also shortens a wait that's already under way.
	var dispatch: float = GameState.progress.stat(&"drone_dispatch", 1.0)
	var dispatch_delta: float = delta / dispatch if dispatch > 0.0 else delta
	_launch_gap = maxf(_launch_gap - dispatch_delta, 0.0)
	# Faster rotors should help even on short flights between nearby clumps.
	var tuning: float = GameState.progress.stat(Progress.DRONE_SPEED, 1.0)
	var speed: float = late.drone_speed * tuning
	var acceleration: float = late.drone_acceleration * tuning
	var hop: Vector3 = recycler.hopper_world_position()
	for i: int in _drones.size():
		var d: Drone = _drones[i]
		# Busy drones relaunch straight from the hopper, never visiting a pad.
		d.timer += dispatch_delta if d.state == State.PARKED or d.state == State.DROP else delta
		match d.state:
			State.PARKED:
				d.pos = _pad_world(i)
				d.vel = Vector3.ZERO
				# A drone that found nothing rests a moment before looking again;
				# otherwise every free drone takes off, a short stagger apart.
				if d.timer >= d.rest and _launch_gap <= 0.0:
					d.spot = _find_spot(i)
					d.timer = 0.0
					if d.spot != Vector2.INF:
						_launch_gap = late.drone_launch_gap
						d.rest = 0.0
						_go(d, State.CLIMB)
					else:
						d.rest = late.drone_rest_seconds
			State.CLIMB:
				var up: Vector3 = _pad_world(i) + Vector3.UP * late.drone_cruise_height
				if _fly(d, up, speed * 0.6, acceleration, delta):
					_go(d, State.OUT)
			State.OUT:
				if not _spot_has_trash(d.spot):
					d.spot = _find_spot(i)
					if d.spot == Vector2.INF:
						_go(d, State.HOME)
						continue
				var above := Vector3(d.spot.x, late.drone_cruise_height, d.spot.y)
				if _fly(d, above, speed, acceleration, delta):
					_go(d, State.DIP)
			State.DIP:
				var u: float = d.timer / maxf(late.drone_dip_seconds, 0.05)
				var water: float = WaveMath.height_at(d.spot.x, d.spot.y, WaveMath.shader_time)
				# Down and back up in one swoop; it scoops at the bottom.
				var dip: float = sin(clampf(u, 0.0, 1.0) * PI)
				var y: float = lerpf(late.drone_cruise_height, water + late.drone_dip_height, dip)
				d.vel = Vector3.ZERO
				d.pos = Vector3(d.spot.x, y, d.spot.y)
				if u >= 0.5 and d.load_types.is_empty():
					_scoop(d, Vector3(d.spot.x, water, d.spot.y))
				if u >= 1.0:
					_go(d, State.BACK if not d.load_types.is_empty() else State.OUT)
					if d.load_types.is_empty():
						d.spot = _find_spot(i)
						if d.spot == Vector2.INF:
							_go(d, State.HOME)
			State.BACK:
				if _fly(d, hop + Vector3.UP * 1.1, speed, acceleration, delta):
					_go(d, State.DROP)
					_drop(d)
			State.DROP:
				d.pos = hop + Vector3.UP * 1.1
				if d.timer >= late.drone_drop_seconds:
					d.spot = _find_spot(i)
					_go(d, State.OUT if d.spot != Vector2.INF else State.HOME)
			State.HOME:
				if _fly(d, _pad_world(i), speed * 0.6, acceleration, delta):
					_go(d, State.PARKED)
		_place(d, delta)
		if _evolved:
			_update_beam(d, delta)


func _go(d: Drone, next: int) -> void:
	if next == State.CLIMB:
		AudioBus.play_at(&"drone_launch", d.pos)
	elif next == State.BACK:
		# The bag is full. Don't reserve a second bag's worth of trash there
		# while this drone is flying home.
		d.spot = Vector2.INF
		d.scans = Evolution.DEF.scan_attempts if _evolved else 0
		d.next_scan = Evolution.DEF.scan_interval
	d.state = next
	d.timer = 0.0
	d.deck_goal = Vector3.INF


## The pads and hopper move as the boat sails, turns and bobs. Match their
## motion first, then slow down *relative to the deck*. Otherwise a drone
## can spend the whole trip hovering just behind its moving destination.
func _fly(d: Drone, goal: Vector3, speed: float, acceleration: float, delta: float) -> bool:
	if d.state != State.OUT:
		if d.deck_goal != Vector3.INF:
			# A boat upgrade can move the hopper a long way in one frame.
			d.pos += (goal - d.deck_goal).limit_length((boat.velocity.length() + speed) * delta)
		d.deck_goal = goal
	var to: Vector3 = goal - d.pos
	var dist: float = to.length()
	if dist < 0.2:
		d.pos = goal
		return true
	var want: Vector3 = to / dist * minf(speed, dist * 3.0)
	d.vel = d.vel.move_toward(want, acceleration * delta)
	var step: Vector3 = d.vel * delta
	if step.length() >= dist:
		d.pos = goal
		return true
	d.pos += step
	return false


## Scoops a bag full at the bottom of the dip.
func _scoop(d: Drone, where: Vector3) -> void:
	var limit: int = _tool.max_pieces()
	var r: float = _tool.area_radius()
	field.cells_in_circle(d.spot, r, _cells)
	for i: int in _cells:
		if d.load_types.size() >= limit:
			break
		field.take_from_cell(i, d.spot, r, limit - d.load_types.size(), d.load_types, d.load_keys)
	if d.load_types.is_empty():
		return
	juice.splash(where, 0.8)
	ocean.add_ripple(where)
	d.bag.visible = true
	d.bag.scale = Vector3.ONE * clampf(0.55 + float(d.load_types.size()) / float(maxi(limit, 1)) * 0.6, 0.55, 1.15)


## Tractor Beams: each drone gets one extra scoop on the way home, without
## stopping. Keep it in the same bag so a save mid-flight also keeps it.
func _update_beam(d: Drone, delta: float) -> void:
	if d.beam_left > 0.0:
		d.beam_left = maxf(d.beam_left - delta, 0.0)
		d.beam.visible = d.beam_left > 0.0
	if d.state == State.BACK and d.scans > 0 and d.timer >= d.next_scan:
		d.next_scan = d.timer + Evolution.DEF.scan_interval
		d.scans -= 1
		var at := Vector2(d.pos.x, d.pos.z)
		if _pickup.scoop(field, at, Evolution.DEF.beam_radius, Evolution.DEF.beam_limit) > 0:
			d.load_types.append_array(_pickup.types)
			d.load_keys.append_array(_pickup.keys)
			d.scans = 0
			var key: int = _pickup.keys[0]
			d.beam_hit = field.slot_world_position(field.cell_index_of_key(key), key % TrashField.SLOTS)
			d.beam_hit += WaveMath.displacement(d.beam_hit.x, d.beam_hit.z, WaveMath.shader_time)
			d.beam_left = Evolution.DEF.beam_seconds
			d.beam.visible = true
			Pull.show_pickup(juice, _pickup, d.bag, Evolution.DEF.beam_flights, d.beam_left)
			ocean.add_ripple(d.beam_hit)
			AudioBus.play_at(&"plip", d.beam_hit, 0.0, AudioBus.def.drone_pop_db)
	if d.beam_left > 0.0:
		var span: Vector3 = d.bag.global_position - d.beam_hit
		var width: float = Evolution.DEF.beam_width * d.beam_left / Evolution.DEF.beam_seconds
		var axis := Basis(Quaternion(Vector3.UP, span.normalized()))
		d.beam.global_transform = Transform3D(Basis(axis.x * width, span, axis.z * width), d.beam_hit + span * 0.5)


## One shared, open cone, refitted between the water and each moving bag.
func _build_beam() -> void:
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.5
	_beam_mesh.bottom_radius = 1.5
	_beam_mesh.height = 1.0
	_beam_mesh.radial_segments = 8
	_beam_mesh.rings = 1
	_beam_mesh.cap_top = false
	_beam_mesh.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/laser_beam.gdshader")
	mat.set_shader_parameter(&"rim_color", Evolution.DEF.beam_color)
	mat.set_shader_parameter(&"edge_color", Evolution.DEF.beam_color)
	mat.set_shader_parameter(&"ring_speed", -3.0)
	mat.set_shader_parameter(&"rings", 5.0)
	_beam_mesh.material = mat


## Drops the bag into the Recycler: it pays for the lot, a few pieces fly in.
func _drop(d: Drone) -> void:
	if d.load_types.is_empty():
		return
	big_tools.haul(d.load_types, d.pos, &"drones", late.drone_combo_weight)
	AudioBus.play_at(&"drone_drop", d.pos)
	var shows: int = mini(3, d.load_keys.size())
	for k: int in shows:
		var key: int = d.load_keys[k]
		var ty: int = d.load_types[k]
		@warning_ignore("integer_division")
		var cell: int = key / TrashField.SLOTS
		var paint: Vector2 = renderer.slot_paint(cell, key % TrashField.SLOTS, ty)
		var s: float = renderer.slot_scale(cell, key % TrashField.SLOTS, ty)
		juice.launch_show(ty, paint.x, paint.y, s, d.pos + Vector3.DOWN * 0.3, 0.06 * float(k), 0.35, 0.15)
	d.load_types.clear()
	d.load_keys.clear()
	d.bag.visible = false
	recycler.nudge()


## Puts the drone on screen: bobbing, leaning into its flight, rotors a blur.
func _place(d: Drone, delta: float) -> void:
	d.bob_phase = fposmod(d.bob_phase + delta * 2.3, TAU)
	var flying: bool = d.state != State.PARKED
	d.spin = fposmod(d.spin + delta * (38.0 if flying else 0.0), TAU)
	var flat := Vector2(d.vel.x, d.vel.z)
	if flat.length_squared() > 0.04:
		d.yaw = lerp_angle(d.yaw, atan2(-flat.x, -flat.y), minf(delta * 6.0, 1.0))
	var facing := Basis(Vector3.UP, d.yaw)
	# Lean into the direction it flies (cartoon helicopter tilt).
	var local_vel: Vector3 = facing.inverse() * d.vel
	var lean := Basis(Vector3.RIGHT, clampf(local_vel.z * 0.06, -0.45, 0.45)) \
			* Basis(Vector3.BACK, clampf(local_vel.x * 0.06, -0.45, 0.45))
	var bob: float = sin(d.bob_phase) * 0.05 if flying else 0.0
	d.root.global_transform = Transform3D(facing * lean, d.pos + Vector3.UP * bob)
	for r: Node3D in d.rotors:
		r.basis = Basis(Vector3.UP, d.spin)


# =============================================================================
# Finding trash
# =============================================================================

## How far from the boat the drones fly for trash (m): the tool's reach,
## plus half the hull, times the Drone Range upgrade.
func range_m() -> float:
	if _tool == null:
		return 0.0
	return (_tool.reach() + boat.boat_def.hull_half_length) * GameState.progress.stat(Progress.DRONE_RANGE, 1.0)


## Where drone `me` should scoop next: close to the boat, thick, and not
## already covered by another drone. Vector2.INF = nothing within range.
##
## It looks in two steps, so it is cheap AND never misses trash that is
## really there (the old way tried random spots and could miss it):
##   1. every 16 m chunk of sea inside the range that still has trash gets a
##      score: more trash and closer to the boat = better; trash other drones
##      are already flying to doesn't count twice;
##   2. inside the best chunk, the best single 1 m spot wins the same way.
func _find_spot(me: int) -> Vector2:
	if _tool == null:
		return Vector2.INF
	var center := Vector2(boat.global_position.x, boat.global_position.z)
	var reach: float = range_m()
	var bag: int = maxi(_tool.max_pieces(), 1)
	var cps: int = field.chunks_per_side
	var cz: float = float(field.chunk_size)
	var lo: Vector2i = field.world_to_cell(center.x - reach, center.y - reach)
	var hi: Vector2i = field.world_to_cell(center.x + reach, center.y + reach)
	var c0 := Vector2i(clampi(floori(float(lo.x) / cz), 0, cps - 1), clampi(floori(float(lo.y) / cz), 0, cps - 1))
	var c1 := Vector2i(clampi(floori(float(hi.x) / cz), 0, cps - 1), clampi(floori(float(hi.y) / cz), 0, cps - 1))
	var half := Vector2.ONE * field.cell_size * 0.5
	var best_chunk: int = -1
	var best_score: float = 0.0
	for z: int in range(c0.y, c1.y + 1):
		for x: int in range(c0.x, c1.x + 1):
			var chunk: int = z * cps + x
			var n: int = field.chunk_counts[chunk]
			if n == 0:
				continue
			var cells: Rect2i = field.chunk_rect(chunk)
			var a: Vector2 = field.cell_center(cells.position) - half
			var b: Vector2 = field.cell_center(cells.end - Vector2i.ONE) + half
			var dist: float = center.clamp(a, b).distance_to(center)
			if dist > reach:
				continue
			var free: int = n - _claims_in(a, b, me) * bag
			if free <= 0:
				continue
			# Capped, so a small clump next door beats a huge one far away.
			var score: float = float(mini(free, bag * 4)) / (1.0 + dist * late.drone_distance_cost)
			if score > best_score:
				best_score = score
				best_chunk = chunk
	if best_chunk < 0:
		return Vector2.INF
	# Step 2: the best spot inside that chunk. First list the few drones
	# heading somewhere near it, so each spot only checks those.
	var rect: Rect2i = field.chunk_rect(best_chunk)
	var pad := Vector2.ONE * late.drone_spacing
	var box := Rect2(field.cell_center(rect.position) - half - pad,
			Vector2(rect.size) * field.cell_size + pad * 2.0)
	_near_spots.clear()
	for i: int in _drones.size():
		var o: Drone = _drones[i]
		if i != me and o.spot != Vector2.INF and o.state != State.PARKED and box.has_point(o.spot):
			_near_spots.append(o.spot)
	var best := Vector2.INF
	best_score = 0.0
	for z: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var n: int = field.count[z * field.size + x]
			if n == 0:
				continue
			var p: Vector2 = field.cell_center(Vector2i(x, z))
			var dist: float = p.distance_to(center)
			if dist > reach:
				continue
			var claims: int = 0
			for s: Vector2 in _near_spots:
				if s.distance_to(p) < late.drone_spacing:
					claims += 1
			# A spot someone is already scooping only gets another drone if
			# there's more there than their bags hold.
			if claims > 0 and _pieces_near(Vector2i(x, z)) <= claims * bag:
				continue
			var score: float = float(n) / (1.0 + dist * late.drone_distance_cost) / float(1 + claims)
			if score > best_score:
				best_score = score
				best = p
	return best


## How many other flying drones are heading inside the box a..b.
func _claims_in(a: Vector2, b: Vector2, me: int) -> int:
	var n: int = 0
	for i: int in _drones.size():
		var o: Drone = _drones[i]
		if i != me and o.spot != Vector2.INF and o.state != State.PARKED \
				and o.spot.x >= a.x and o.spot.x <= b.x and o.spot.y >= a.y and o.spot.y <= b.y:
			n += 1
	return n


func _pieces_near(cell: Vector2i) -> int:
	var n: int = 0
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var c := Vector2i(cell.x + dx, cell.y + dz)
			if field.in_bounds(c):
				n += field.count[field.index_of(c)]
	return n


func _spot_has_trash(spot: Vector2) -> bool:
	if spot == Vector2.INF:
		return false
	var cell: Vector2i = field.world_to_cell(spot.x, spot.y)
	return field.in_bounds(cell) and _pieces_near(cell) > 0


# =============================================================================
# Pads and building
# =============================================================================

## Where drone `i` sits when parked (on the boat, riding its bob).
func _pad_world(i: int) -> Vector3:
	var pads: PackedVector3Array = boat.boat_def.drone_pads
	var local: Vector3
	if pads.is_empty():
		local = boat.boat_def.recycler_mount + Vector3(0.0, 1.0 + 0.4 * float(i), 0.0)
	else:
		@warning_ignore("integer_division")
		var stack: int = i / pads.size() # more drones than pads: they perch on top of each other
		local = pads[i % pads.size()] + Vector3(0.0, 0.18 + 0.45 * float(stack), 0.0)
	return boat.get_global_transform_interpolated() * local


func _make_drone(i: int) -> Drone:
	var d := Drone.new()
	d.root = Node3D.new()
	d.root.name = "Drone%d" % i
	d.root.top_level = true
	d.root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(d.root)
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh
	body.material_override = _mat
	d.root.add_child(body)
	for spot: Vector3 in LateGameModels.ROTOR_SPOTS:
		var r := MeshInstance3D.new()
		r.mesh = _rotor_mesh
		r.material_override = _mat
		r.position = spot + Vector3(0.0, 0.03, 0.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.root.add_child(r)
		d.rotors.append(r)
	d.bag = MeshInstance3D.new()
	d.bag.mesh = _bag_mesh
	d.bag.material_override = _mat
	d.bag.position = LateGameModels.BAG_HANG
	d.bag.visible = false
	d.root.add_child(d.bag)
	d.pos = _pad_world(i)
	d.bob_phase = float(i) * 1.7
	d.timer = float(i) * 0.3
	d.yaw = boat.heading
	return d
