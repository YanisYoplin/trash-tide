class_name SweeperBooms
extends Node3D
## The Sweeper Booms (Phase 5, spec section 7, tool 7): two long chains of
## orange floats spread in a V ahead of the bow (an Eco Clipper or bigger has
## the mounts). Sail through the trash and they funnel everything in front of
## you up into the Recycler: mowing the lawn, but the lawn is the sea.
##
## While the boat moves (or you hold the throttle against a trash wall), the
## booms take up to LateGameDef.boom_rate pieces a second from the V in front
## of the bow, nearest the bow first. They check about 10 times a second (not
## every frame) to keep it cheap. The floats ride every wave: one MultiMesh,
## its transforms set each frame from the shared wave math.

## How often the booms take pieces (per second).
const SWEEPS_PER_SECOND: float = 10.0

var late: LateGameDef
var field: TrashField
var boat: Boat
var big_tools: BigTools
var juice: Juice
var ocean: Ocean

var _tool: CleanupTool
var _extra_reach: float = 0.0
var _floats: MultiMeshInstance3D
var _tips: Array[MeshInstance3D] = []
var _timer: float = 0.0
var _allowance: float = 0.0
var _flight_allowance: float = 0.0
var _types := PackedInt32Array()
var _keys := PackedInt32Array()
var _cells := PackedInt32Array()
## Where each float of one arm sits this frame (reused, no allocations).
var _float_pos := PackedVector3Array()
const Evolution = preload("res://scripts/systems/GearEvolution.gd")
const Pull = preload("res://scripts/systems/GearPull.gd")
var _evolved: bool = false
var _jet_wait: float = 0.0
var _jet := Evolution.new()
var _rng := RandomNumberGenerator.new()


func setup(late_def: LateGameDef, trash_field: TrashField, the_boat: Boat, tools: BigTools,
		the_juice: Juice, the_ocean: Ocean) -> void:
	late = late_def
	field = trash_field
	boat = the_boat
	big_tools = tools
	juice = the_juice
	ocean = the_ocean
	name = "SweeperBooms"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = LateGameModels.boom_float()
	mm.instance_count = late.boom_floats * 2
	mm.custom_aabb = AABB(Vector3(-1e5, -10.0, -1e5), Vector3(2e5, 20.0, 2e5))
	_floats = MultiMeshInstance3D.new()
	_floats.name = "Floats"
	_floats.multimesh = mm
	_floats.material_override = ToonMaterials.toon_outlined()
	_floats.top_level = true
	add_child(_floats)
	var tip_mesh: ArrayMesh = LateGameModels.boom_tip()
	for i: int in 2:
		var tip := MeshInstance3D.new()
		tip.name = "Tip%d" % i
		tip.mesh = tip_mesh
		tip.material_override = ToonMaterials.toon_outlined()
		tip.top_level = true
		add_child(tip)
		_tips.append(tip)
	refresh()


## Shows the booms if you own them and your boat has the mounts.
func refresh() -> void:
	var p: Progress = GameState.progress
	var def: ToolDef = p.tool_of_kind(&"booms") if p != null else null
	_tool = CleanupTool.create(def, p) if def != null else null
	_extra_reach = p.stat(&"boom_reach", 0.0) if _tool != null else 0.0
	visible = _tool != null and boat.boat_def.has_boom_mounts
	_evolved = Evolution.active(Evolution.BOOMS, p)
	if boat.autopilot != null:
		# How far in front of the boat the working tips reach, including the mount.
		var reach: float = arm_length() * cos(deg_to_rad(late.boom_angle_deg)) - boat.boat_def.boom_mount.z
		boat.autopilot.sweep_reach = reach if visible else 0.0


## The rig adds metres straight ahead, after all size upgrades. The angled
## floats need a little more chain to reach that line. This same length sets
## the visible tips, Trash Seeker's lookahead and the real catch.
func arm_length() -> float:
	if _tool == null:
		return 0.0
	return _tool.reach() * _tool.size_multiplier() + _extra_reach / cos(deg_to_rad(late.boom_angle_deg))


## True while the booms are out.
func is_working() -> bool:
	return visible and _tool != null


func _process(delta: float) -> void:
	if not is_working():
		return
	var xf: Transform3D = boat.get_global_transform_interpolated()
	# The chains float on the sea. Rolling the deck shouldn't shorten one arm.
	xf.basis = Basis(Vector3.UP, LookMath.heading_of(xf.basis))
	_place_floats(xf)
	_sweep(delta, xf)
	if _evolved:
		_twin_jets(delta)


## Each float sits on the line from the mount, angled out ahead of the bow,
## lifted by the wave under it and tipped along the arm to match its
## neighbours (one wave sample per float keeps this cheap).
func _place_floats(xf: Transform3D) -> void:
	var d: BoatDef = boat.boat_def
	var n: int = late.boom_floats
	var length: float = arm_length()
	var ang: float = deg_to_rad(late.boom_angle_deg)
	var mm: MultiMesh = _floats.multimesh
	var t: float = WaveMath.shader_time
	for side: int in 2:
		var s: float = -1.0 if side == 0 else 1.0
		var mount: Vector3 = xf * Vector3(d.boom_mount.x * s, 0.0, d.boom_mount.z)
		var dir_local := Vector3(sin(ang) * s, 0.0, -cos(ang))
		var dir: Vector3 = xf.basis * dir_local
		var spacing: float = length / float(n)
		if _float_pos.size() != n:
			_float_pos.resize(n)
		for k: int in n:
			var p: Vector3 = mount + dir * (spacing * (float(k) + 0.5))
			var wd: Vector3 = WaveMath.displacement(p.x, p.z, t) * late.boom_wave_follow
			_float_pos[k] = Vector3(p.x + wd.x, wd.y, p.z + wd.z)
		var stretch: float = spacing / LateGameModels.FLOAT_LENGTH
		for k: int in n:
			# Lie along the line from the float before to the float after: the
			# chain bends over each wave.
			var ahead: Vector3 = _float_pos[mini(k + 1, n - 1)] - _float_pos[maxi(k - 1, 0)]
			var x_axis: Vector3 = ahead.normalized() if ahead.length_squared() > 1e-6 else dir
			var z_axis: Vector3 = x_axis.cross(Vector3.UP).normalized()
			var up: Vector3 = z_axis.cross(x_axis)
			mm.set_instance_transform(side * n + k, Transform3D(Basis(x_axis * stretch, up, z_axis), _float_pos[k]))
		var tip: Vector3 = mount + dir * length
		var td: Vector3 = WaveMath.displacement(tip.x, tip.z, t)
		_tips[side].global_transform = Transform3D(Basis(Vector3.UP, boat.heading),
				Vector3(tip.x + td.x, td.y, tip.z + td.z))


func _sweeping(speed: float, pushing: float) -> bool:
	return speed >= late.boom_min_speed or pushing > 0.1


## Two small foam jets reach the fringes the ordinary V misses. Steering
## lets you skim one side of a patch even with an empty channel ahead.
func _twin_jets(delta: float) -> void:
	if not _sweeping(boat.velocity.length(), absf(boat.throttle)):
		return
	_jet_wait -= delta
	if _jet_wait > 0.0:
		return
	_jet_wait = Evolution.DEF.jet_seconds
	for tip: MeshInstance3D in _tips:
		var at: Vector3 = tip.global_position
		var radius: float = Evolution.DEF.jet_radius
		if _jet.scoop(field, Vector2(at.x, at.z), radius, Evolution.DEF.jet_limit) == 0:
			continue
		big_tools.haul(_jet.types, at, &"booms", late.boom_combo_weight)
		juice.pulse_ring(at, radius, true)
		juice.splash(at)
		AudioBus.play_at(&"splash_small", at)
		Pull.show_pickup(juice, _jet, tip, Evolution.DEF.jet_flights, Evolution.DEF.jet_pull_seconds)


## Collect from the V a few times a second. Keep the catch separate from
## the payout and effects so the sailing tests can use the real gear.
func _collect(delta: float, xf: Transform3D) -> bool:
	var speed: float = boat.velocity.length()
	var moving: float = clampf(speed / maxf(boat.boat_def.max_speed * 0.5, 0.1), 0.0, 1.0)
	var pushing: float = absf(boat.throttle)
	# Stored allowance must not start a sweep when the captain buys reach
	# at a standstill. Pushing against a bank still counts as sailing.
	if not _sweeping(speed, pushing):
		return false
	var work: float = maxf(moving, pushing * 0.8)
	_allowance = minf(_allowance + late.boom_rate * _tool.size_multiplier() * work * delta, late.boom_rate)
	_flight_allowance = minf(_flight_allowance + late.boom_flights_per_second * work * delta, 4.0)
	_timer -= delta
	if _timer > 0.0 or _allowance < 1.0:
		return false
	_timer = 1.0 / SWEEPS_PER_SECOND
	var d: BoatDef = boat.boat_def
	var length: float = arm_length()
	var ang: float = deg_to_rad(late.boom_angle_deg)
	var back: float = d.boom_mount.x / maxf(tan(ang), 0.05)
	var apex3: Vector3 = xf * Vector3(0.0, 0.0, d.boom_mount.z + back)
	var fwd3: Vector3 = -xf.basis.z
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	var apex := Vector2(apex3.x, apex3.z)
	var reach: float = length * cos(ang) + back
	# The ordinary cone has a rounded front. With the rig, search all the
	# way to both tips, then stop at the straight line between them. Simply
	# increasing the radius would miss the corners or scoop beyond the floats.
	var radius: float = reach / cos(ang) if _extra_reach > 0.0 else reach
	field.cells_in_cone(apex, fwd, radius, ang, _cells)
	_types.clear()
	_keys.clear()
	var want: int = int(_allowance)
	for i: int in _cells:
		if _types.size() >= want:
			break
		if _extra_reach > 0.0 and (field.cell_center(field.cell_of_index(i)) - apex).dot(fwd) > reach:
			continue
		field.take_from_cell(i, apex, INF, want - _types.size(), _types, _keys)
	_allowance -= float(_types.size())
	return not _types.is_empty()


func _sweep(delta: float, xf: Transform3D) -> void:
	if not _collect(delta, xf):
		return
	var bow: Vector3 = xf * Vector3(0.0, 0.0, -boat.boat_def.hull_half_length)
	big_tools.haul(_types, bow, &"booms", late.boom_combo_weight)
	# A few of them hop up out of the bow wave into the hopper, for the show.
	var shows: int = mini(int(_flight_allowance), _types.size())
	for k: int in shows:
		var pick: int = _rng.randi_range(0, _types.size() - 1)
		big_tools.show_flight(_keys[pick], _types[pick], 0.04 * float(k), 0.55, 1.4)
	_flight_allowance -= float(shows)
	if _rng.randf() < 0.5:
		ocean.add_ripple(bow, 0.7)
