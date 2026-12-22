class_name DepthCharges
extends Node3D
## The Depth Charge Racks (Phase 5.5, a user-approved addition): automatic
## launchers on both rails of a Trawler or bigger. Every few seconds each side
## (port and starboard) looks out over its own side of the sea, finds the
## thickest trash in range and lobs a barrel at it. The barrel splashes in,
## sinks, then BOOM: a white geyser, a foam shockwave, the camera shakes and
## the game freezes for a split second, and the trash in the blast arcs into
## the Recycler. No hotbar slot: like the drones and booms it just works.
##
## Upgrades: Blast Radius (bigger booms, more pieces), Reload Speed (shorter
## wait) and Extra Racks (more barrels per volley, up to the boat's mounts).
## All numbers live in LateGameDef ("Depth Charge Racks").
##
## Everything is pooled: barrels, geysers and clears are made once and reused.

## Most barrels in the air or sinking at once (2 sides x 4 racks, twice over).
const MAX_SHOTS: int = 16
## Most geysers standing at once.
const MAX_GEYSERS: int = 8

enum Shot { FREE, FLYING, SINKING }

var late: LateGameDef
var field: TrashField
var boat: Boat
var big_tools: BigTools
var juice: Juice
var ocean: Ocean
var fx: SailingFx

## Booms so far (the F1 overlay, the tests and the captures read it).
var booms: int = 0
## Pieces blasted so far.
var blasted: int = 0

var _tool: CleanupTool
var _racks: Array[MeshInstance3D] = []
var _rack_kick := PackedFloat32Array()
var _barrels: Array[MeshInstance3D] = []
var _state := PackedInt32Array()
var _t := PackedFloat32Array()
var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _spin := PackedVector3Array()
var _geysers: Array[MeshInstance3D] = []
var _geyser_t := PackedFloat32Array()
var _geyser_size := PackedFloat32Array()
var _jobs: Array[ClearJob] = []
var _job_flights := PackedInt32Array()
# One secondary vortex at a time, separate from the player's Whirlpool
# Generator: it can't steal a hotbar use or move the player's vortex.
const Evolution = preload("res://scripts/systems/GearEvolution.gd")
var _evolved: bool = false
var _eye: MeshInstance3D
var _foam: ShaderMaterial
var _undertow: ClearJob
var _age: float = 0.0
var _flights_left: int = 0
## Seconds until each side (0 = starboard, 1 = port) may fire again.
var _reload := PackedFloat32Array([0.0, 0.0])
var _hitstop_wait: float = 0.0
var _bubble_wait: float = 0.0
var _chosen := PackedVector2Array()
var _types := PackedInt32Array()
var _keys := PackedInt32Array()
var _rng := RandomNumberGenerator.new()


func setup(late_def: LateGameDef, trash_field: TrashField, the_boat: Boat, tools: BigTools,
		the_juice: Juice, the_ocean: Ocean, sailing_fx: SailingFx) -> void:
	late = late_def
	field = trash_field
	boat = the_boat
	big_tools = tools
	juice = the_juice
	ocean = the_ocean
	fx = sailing_fx
	name = "DepthCharges"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	var barrel_mesh: ArrayMesh = LateGameModels.depth_charge()
	for i: int in MAX_SHOTS:
		var b := MeshInstance3D.new()
		b.name = "Barrel%d" % i
		b.mesh = barrel_mesh
		b.material_override = ToonMaterials.toon_outlined()
		b.top_level = true
		b.visible = false
		add_child(b)
		_barrels.append(b)
	_state.resize(MAX_SHOTS)
	_state.fill(Shot.FREE)
	_t.resize(MAX_SHOTS)
	_from.resize(MAX_SHOTS)
	_to.resize(MAX_SHOTS)
	_spin.resize(MAX_SHOTS)
	var geyser_mesh: ArrayMesh = LateGameModels.geyser()
	for i: int in MAX_GEYSERS:
		var g := MeshInstance3D.new()
		g.name = "Geyser%d" % i
		g.mesh = geyser_mesh
		g.material_override = ToonMaterials.toon_outlined()
		g.top_level = true
		g.visible = false
		add_child(g)
		_geysers.append(g)
	_geyser_t.resize(MAX_GEYSERS)
	_geyser_t.fill(-1.0)
	_geyser_size.resize(MAX_GEYSERS)
	refresh()


## Shows the racks if you own them and your boat has the mounts. Called when
## you buy something or change boats.
func refresh() -> void:
	var p: Progress = GameState.progress
	var def: ToolDef = p.tool_of_kind(&"charges") if p != null else null
	_tool = CleanupTool.create(def, p) if def != null else null
	_evolved = Evolution.active(Evolution.CHARGES, p)
	if _evolved and _eye == null:
		_build_undertow()
	_build_racks()
	if _reload[1] <= 0.0:
		# The two sides take turns: port fires half a reload after starboard.
		_reload[1] = reload_seconds() * 0.5


## True while the racks are on deck and loaded.
func is_working() -> bool:
	return _tool != null and not boat.boat_def.charge_mounts.is_empty()


## Seconds between volleys on one side (Reload Speed shortens it).
func reload_seconds() -> float:
	var mult: float = GameState.progress.stat(Progress.CHARGE_RELOAD, 1.0) if GameState.progress != null else 1.0
	return late.charge_reload * maxf(mult, 0.05)


## Barrels per side per volley: one, plus Extra Racks, up to the mounts there are.
func barrels_per_side() -> int:
	var extra: int = int(GameState.progress.stat(Progress.CHARGE_RACKS, 0.0)) if GameState.progress != null else 0
	return clampi(1 + extra, 1, maxi(boat.boat_def.charge_mounts.size(), 1))


## How big one blast is (m) and how much it can take (Blast Radius grows both).
func blast_radius() -> float:
	return _tool.area_radius() if _tool != null else 0.0


func blast_pieces() -> int:
	return _tool.max_pieces() if _tool != null else 0


func _process(delta: float) -> void:
	_update_shots(delta)
	_update_geysers(delta)
	var spare: int = _update_jobs()
	if _undertow != null:
		_update_undertow(delta, spare)
	_update_racks(delta)
	_hitstop_wait = maxf(_hitstop_wait - delta, 0.0)
	if not is_working():
		return
	for side: int in 2:
		_reload[side] -= delta
		if _reload[side] > 0.0:
			continue
		_reload[side] = reload_seconds() if _fire_side(side) else late.charge_retry_seconds


# =============================================================================
# Aiming and firing
# =============================================================================

## One volley from one side. False if there was nothing worth blowing up.
func _fire_side(side: int) -> bool:
	var s: float = 1.0 if side == 0 else -1.0
	_chosen.clear()
	var mounts: PackedVector3Array = boat.boat_def.charge_mounts
	var fired: int = 0
	for k: int in barrels_per_side():
		var target: Vector3 = _find_target(s)
		if target == Vector3.INF:
			break
		var m: Vector3 = mounts[k % mounts.size()]
		var rack: int = side * mounts.size() + (k % mounts.size())
		var from: Vector3 = boat.global_transform * Vector3(m.x * s, m.y + 0.45, m.z)
		if not _launch(from, target, float(k) * 0.12):
			break
		_chosen.append(Vector2(target.x, target.z))
		if rack < _rack_kick.size():
			_rack_kick[rack] = 1.0
		fired += 1
	return fired > 0


## The spot on this side (s = +1 starboard, -1 port) with the most trash in
## blast range, from a fan of spots out to the tool's reach. INF = none good.
func _find_target(s: float) -> Vector3:
	var radius: float = blast_radius()
	var near: float = boat.boat_def.waterline_half_width + late.charge_range_min + radius * 0.5
	var far: float = maxf(_tool.reach(), near + 1.0)
	var p: Vector2 = find_target(field, late, Vector2(boat.global_position.x, boat.global_position.z),
			boat.heading, s, near, far, radius, _chosen)
	return Vector3.INF if p == Vector2.INF else Vector3(p.x, 0.0, p.y)


## The aiming rule (ChargeAim; kept here too because the tests call it).
static func find_target(trash: TrashField, late_def: LateGameDef, here: Vector2, heading: float, s: float,
		near: float, far: float, radius: float, chosen: PackedVector2Array) -> Vector2:
	return ChargeAim.find_target(trash, late_def, here, heading, s, near, far, radius, chosen)


## Throws a barrel from `from` to `to` (after `delay` s). False if all are busy.
func _launch(from: Vector3, to: Vector3, delay: float) -> bool:
	for i: int in MAX_SHOTS:
		if _state[i] != Shot.FREE:
			continue
		_state[i] = Shot.FLYING
		_t[i] = -delay
		_from[i] = from
		_to[i] = to
		_spin[i] = Vector3(_rng.randf_range(-1.0, 1.0), 0.3, _rng.randf_range(-1.0, 1.0)).normalized()
		_barrels[i].global_position = from
		_barrels[i].visible = delay <= 0.0
		if delay <= 0.0:
			AudioBus.play_at(&"charge_launch", from)
		return true
	return false


# =============================================================================
# Barrels in the air, sinking, and going off
# =============================================================================

func _update_shots(delta: float) -> void:
	_bubble_wait -= delta
	var bubble: bool = _bubble_wait <= 0.0
	if bubble:
		_bubble_wait = 0.2
	for i: int in MAX_SHOTS:
		if _state[i] == Shot.FREE:
			continue
		_t[i] += delta
		var b: MeshInstance3D = _barrels[i]
		if _t[i] < 0.0:
			continue
		if not b.visible:
			AudioBus.play_at(&"charge_launch", _from[i]) # a staggered barrel leaves the rack
		b.visible = true
		if _state[i] == Shot.FLYING:
			var u: float = minf(_t[i] / maxf(late.charge_flight_seconds, 0.05), 1.0)
			var a: Vector3 = _from[i]
			var z: Vector3 = _to[i]
			z.y = WaveMath.height_at(z.x, z.z, WaveMath.shader_time)
			var arc: float = a.distance_to(z) * late.charge_arc_share + late.charge_arc_min
			var p: Vector3 = a.lerp(z, u) + Vector3.UP * (arc * 4.0 * u * (1.0 - u))
			b.global_transform = Transform3D(Basis(_spin[i], u * TAU * 1.5).scaled(Vector3.ONE * late.charge_barrel_scale), p)
			if u >= 1.0:
				_state[i] = Shot.SINKING
				_t[i] = 0.0
				_to[i] = z
				juice.splash(z, 0.9)
				AudioBus.play_at(&"charge_plop", z)
				ocean.add_ripple(z, 0.8)
		else:
			var u: float = minf(_t[i] / maxf(late.charge_sink_seconds, 0.05), 1.0)
			var wobble := Vector3(sin(_t[i] * 17.0), 0.0, cos(_t[i] * 13.0)) * 0.05
			b.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.3 + u * 0.8).scaled(Vector3.ONE * late.charge_barrel_scale),
					_to[i] + Vector3.DOWN * (late.charge_sink_depth * u * u) + wobble)
			if bubble:
				ocean.add_ripple(_to[i], 0.35)
			if u >= 1.0:
				_state[i] = Shot.FREE
				b.visible = false
				_boom(_to[i])


## BOOM. The water heaves, a geyser shoots up, and the trash in the blast is
## taken (a few pieces at a time) and arcs into the Recycler.
func _boom(at: Vector3) -> void:
	var radius: float = blast_radius()
	booms += 1
	var job := ClearJob.new(field, Vector2(at.x, at.z), radius, blast_pieces(), &"charges")
	_jobs.append(job)
	_job_flights.append(late.charge_flights)
	# The first barrel in a volley plants the eye. The other barrels still
	# get their full blasts and cannot stack more than one spiral.
	if _evolved and _undertow == null:
		_undertow = ClearJob.new(field, job.center, radius + Evolution.DEF.vortex_margin,
				Evolution.DEF.vortex_limit, &"charges")
		_age = -Evolution.DEF.vortex_delay
		_flights_left = Evolution.DEF.vortex_flights
		_eye.global_position = at
		_eye.scale = Vector3(_undertow.radius, 1.0, _undertow.radius)
	_geyser(at, radius)
	juice.splash(at, late.charge_splash)
	AudioBus.play_at(&"charge_boom", at)
	juice.pulse_ring(at, radius * 1.6, true)
	# Toon spray blast: a flash, puffs of white water, wind streaks (the camera shake is below).
	if juice.fx != null:
		juice.fx.boom(at + Vector3.UP * 0.3, radius * late.charge_fx_scale, ToonFx.Smoke.STEAM, false)
	ocean.add_ripple(at, late.charge_ripple)
	if fx != null:
		fx.push_ring(at, 0.35)
	# Closer booms shake harder.
	var cam: Camera3D = get_viewport().get_camera_3d()
	var dist: float = cam.global_position.distance_to(at) if cam != null else 20.0
	big_tools.shake(late.charge_shake * clampf(12.0 / maxf(dist, 1.0), 0.3, 1.0))
	if _hitstop_wait <= 0.0:
		_hitstop_wait = late.charge_hitstop_gap
		juice.hitstop(late.charge_hitstop, late.charge_hitstop_scale)
	juice.flavor_popup("BOOM!", at + Vector3.UP * 2.6, Color("ffd23f"), false)


func _geyser(at: Vector3, radius: float) -> void:
	for i: int in MAX_GEYSERS:
		if _geyser_t[i] >= 0.0:
			continue
		_geyser_t[i] = 0.0
		_geyser_size[i] = radius
		_geysers[i].global_position = at
		_geysers[i].scale = Vector3(radius * 0.5, 0.01, radius * 0.5)
		_geysers[i].visible = true
		return


## Up fast, a moment at the top, then it slumps back and spreads (toon water
## never fades: it shrinks away).
func _update_geysers(delta: float) -> void:
	var life: float = maxf(late.charge_geyser_seconds, 0.1)
	for i: int in MAX_GEYSERS:
		if _geyser_t[i] < 0.0:
			continue
		_geyser_t[i] += delta
		var u: float = _geyser_t[i] / life
		if u >= 1.0:
			_geyser_t[i] = -1.0
			_geysers[i].visible = false
			continue
		var rise: float = 1.0 - pow(1.0 - minf(u / 0.18, 1.0), 3.0)
		# The column collapses back into the sea: down fast, a little wider.
		var fall: float = smoothstep(0.4, 0.85, u)
		var h: float = late.charge_geyser_height * rise * (1.0 - fall) + 0.01
		var w: float = _geyser_size[i] * (0.5 + 0.25 * rise + 0.2 * fall) * (1.0 - smoothstep(0.85, 1.0, u))
		_geysers[i].scale = Vector3(maxf(w, 0.01), h, maxf(w, 0.01))


## The blasts empty out a few pieces a frame, paid as one big haul each.
func _update_jobs() -> int:
	var budget: int = late.charge_pieces_per_frame
	var k: int = 0
	while k < _jobs.size():
		var job: ClearJob = _jobs[k]
		_types.clear()
		_keys.clear()
		var n: int = job.step(field, budget, _types, _keys) if budget > 0 else 0
		budget -= n
		if n > 0:
			blasted += n
			var where := Vector3(job.center.x, 0.0, job.center.y)
			big_tools.haul(_types, where, &"charges", late.charge_combo_weight)
			var shows: int = mini(mini(_job_flights[k], n), juice.free_flights() - 8)
			for s: int in shows:
				var pick: int = _rng.randi_range(0, n - 1)
				big_tools.show_flight(_keys[pick], _types[pick], 0.03 * float(s),
						1.0 + _rng.randf() * 0.5, 3.5 + _rng.randf() * 2.5)
			_job_flights[k] -= maxi(shows, 0)
		if job.is_done():
			_jobs.remove_at(k)
			_job_flights.remove_at(k)
		else:
			k += 1
	return budget


func _build_undertow() -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * 2.0
	disc.subdivide_width = 24
	disc.subdivide_depth = 24
	_foam = ShaderMaterial.new()
	_foam.shader = preload("res://shaders/whirlpool.gdshader")
	_eye = MeshInstance3D.new()
	_eye.mesh = disc
	_eye.material_override = _foam
	_eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye.visible = false
	add_child(_eye)


## Spend only the frame budget left after every normal blast. The spiral
## eats outward through the leftovers, then shrinks into a foam ring.
func _update_undertow(delta: float, spare: int) -> void:
	_age += delta
	if _age < 0.0:
		return
	var at: Vector3 = _eye.global_position
	if not _eye.visible:
		_eye.visible = true
		AudioBus.play_at(&"perk_whoosh", at)
	var u: float = minf(_age / Evolution.DEF.vortex_seconds, 1.0)
	# The foam shader is fully open from age 0.16 until 0.82.
	_undertow.reach_share = smoothstep(0.16, 0.82, u)
	if spare > 0 and not _undertow.is_done():
		_types.clear()
		_keys.clear()
		var budget: int = mini(Evolution.DEF.vortex_per_frame, spare)
		var n: int = _undertow.step(field, budget, _types, _keys)
		if n > 0:
			blasted += n
			big_tools.haul(_types, at, &"charges", late.charge_combo_weight)
			if _flights_left > 0 and juice.free_flights() > Evolution.DEF.reserve_flights:
				big_tools.show_flight(_keys[0], _types[0], 0.0, late.charge_geyser_seconds,
						late.charge_geyser_height, late.vortex_spin_turns)
				_flights_left -= 1
	_foam.set_shader_parameter(&"spin", _age * Evolution.DEF.vortex_turns_per_second)
	_foam.set_shader_parameter(&"age", u if _undertow.is_done() else minf(u, 0.82))
	if u >= 1.0 and _undertow.is_done():
		juice.pulse_ring(at, _undertow.radius, true)
		_eye.visible = false
		_undertow = null


# =============================================================================
# The racks on deck
# =============================================================================

## One rack per mount on each rail (port ones are mirrored).
func _build_racks() -> void:
	for r: MeshInstance3D in _racks:
		r.queue_free()
	_racks.clear()
	if not is_working():
		_rack_kick.resize(0)
		return
	var mesh: ArrayMesh = LateGameModels.charge_rack()
	var mounts: PackedVector3Array = boat.boat_def.charge_mounts
	for side: int in 2:
		var s: float = 1.0 if side == 0 else -1.0
		for m: Vector3 in mounts:
			var r := MeshInstance3D.new()
			r.name = "Rack"
			r.mesh = mesh
			r.material_override = ToonMaterials.toon_outlined()
			boat.add_child(r)
			r.position = Vector3(m.x * s, m.y, m.z)
			# The model faces starboard; port racks are turned round to face out.
			r.rotation.y = 0.0 if side == 0 else PI
			_racks.append(r)
	_rack_kick.resize(_racks.size())
	_rack_kick.fill(0.0)


## A rack that just fired kicks down and springs back.
func _update_racks(delta: float) -> void:
	for i: int in _racks.size():
		if _rack_kick[i] <= 0.0:
			continue
		_rack_kick[i] = maxf(_rack_kick[i] - delta * 4.0, 0.0)
		var k: float = sin(_rack_kick[i] * PI) * _rack_kick[i]
		_racks[i].scale = Vector3(1.0 + k * 0.15, 1.0 - k * 0.25, 1.0 + k * 0.15)
