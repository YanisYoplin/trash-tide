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
	_launch_gap = maxf(_launch_gap - delta, 0.0)
	var speed: float = late.drone_speed * GameState.progress.stat(Progress.DRONE_SPEED, 1.0)
	# They have to catch up with a fast boat on the way home.
	var catch_up: float = boat.velocity.length()
	var hop: Vector3 = recycler.hopper_world_position()
	for i: int in _drones.size():
		var d: Drone = _drones[i]
		d.timer += delta
		match d.state:
			State.PARKED:
				d.pos = _pad_world(i)
				d.vel = Vector3.ZERO
				if d.timer >= late.drone_rest_seconds and _launch_gap <= 0.0:
					d.spot = _find_spot(i)
					d.timer = 0.0
					if d.spot != Vector2.INF:
						_launch_gap = late.drone_launch_gap
						_go(d, State.CLIMB)
			State.CLIMB:
				var up: Vector3 = _pad_world(i) + Vector3.UP * late.drone_cruise_height
				if _fly(d, up, speed * 0.6 + catch_up, delta):
					_go(d, State.OUT)
			State.OUT:
				if not _spot_has_trash(d.spot):
					d.spot = _find_spot(i)
					if d.spot == Vector2.INF:
						_go(d, State.HOME)
						continue
				var above := Vector3(d.spot.x, late.drone_cruise_height, d.spot.y)
				if _fly(d, above, speed, delta):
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
				if _fly(d, hop + Vector3.UP * 1.1, speed + catch_up, delta):
					_go(d, State.DROP)
					_drop(d)
			State.DROP:
				d.pos = hop + Vector3.UP * 1.1
				if d.timer >= late.drone_drop_seconds:
					d.spot = _find_spot(i)
					_go(d, State.OUT if d.spot != Vector2.INF else State.HOME)
			State.HOME:
				if _fly(d, _pad_world(i), speed * 0.6 + catch_up, delta):
					_go(d, State.PARKED)
		_place(d, delta)


func _go(d: Drone, next: int) -> void:
	d.state = next
	d.timer = 0.0


## Flies toward `goal`, slowing down to arrive. True once it's there.
func _fly(d: Drone, goal: Vector3, speed: float, delta: float) -> bool:
	var to: Vector3 = goal - d.pos
	var dist: float = to.length()
	if dist < 0.2:
		d.pos = goal
		return true
	var want: Vector3 = to / dist * minf(speed, dist * 3.0)
	d.vel = d.vel.move_toward(want, late.drone_acceleration * delta)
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


## Drops the bag into the Recycler: it pays for the lot, a few pieces fly in.
func _drop(d: Drone) -> void:
	if d.load_types.is_empty():
		return
	big_tools.haul(d.load_types, d.pos, &"drones", late.drone_combo_weight)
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

## The thickest trash within reach of the boat that no other drone is going
## for. Vector2.INF = nothing worth the trip.
func _find_spot(me: int) -> Vector2:
	var center := Vector2(boat.global_position.x, boat.global_position.z)
	var reach: float = _tool.reach() + boat.boat_def.hull_half_length
	var best := Vector2.INF
	var best_score: float = 0.0
	for k: int in late.drone_search_spots:
		var ang: float = _rng.randf() * TAU
		var dist: float = sqrt(_rng.randf()) * reach
		var spot: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		var cell: Vector2i = field.world_to_cell(spot.x, spot.y)
		if not field.in_bounds(cell):
			continue
		var n: int = _pieces_near(cell)
		if n == 0 or _claimed(spot, me):
			continue
		var score: float = float(n) / (1.0 + dist * 0.03)
		if score > best_score:
			best_score = score
			best = field.cell_center(cell)
	return best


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


func _claimed(spot: Vector2, me: int) -> bool:
	for i: int in _drones.size():
		if i != me and _drones[i].spot != Vector2.INF and _drones[i].state != State.PARKED \
				and _drones[i].spot.distance_to(spot) < late.drone_spacing:
			return true
	return false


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
