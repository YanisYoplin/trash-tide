class_name Wildlife
extends Node3D
## Life comes back to the sea you clean (spec sections 12 and 14.5).
##
## Each % milestone unlocks a reward (GameState.milestones): fish schools,
## seagulls (they land on your boat!), sea turtles, leaping dolphins, orcas,
## a breaching humpback, glowing waves and a rainbow. Animals only ever swim
## in clean water: they look ahead, turn away from trash, and dive away
## (to pop up somewhere cleaner) when they're boxed in.
##
## Every species is ONE MultiMesh (one draw call + its outline); tails and
## wings move in the creature shader. The CPU only moves each animal's
## center, so the whole zoo costs a fraction of a millisecond.

const ZERO_XFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
const HUGE_AABB := AABB(Vector3(-1e5, -200.0, -1e5), Vector3(2e5, 400.0, 2e5))
const CREATURE_SHADER: Shader = preload("res://shaders/creature.gdshader")
const CREATURE_OUTLINE: Shader = preload("res://shaders/creature_outline.gdshader")
## The sizes CreatureModels builds the meshes at (m).
const FISH_MODEL_LENGTH: float = 0.34
const TURTLE_MODEL_LENGTH: float = 0.85
## Fish schools come in a few colors (multiplied into the model's colors).
const SCHOOL_TINTS: Array[Color] = [Color("ff9a3d"), Color("ffe04a"), Color("ff7a8c"), Color("7df0e0")]
## How much of a fish shows above the water (m): enough to read as a fish.
const FISH_RIDE: float = 0.025
const TURTLE_RIDE: float = -0.01
## Directions a blocked animal tries, in order (radians off its heading).
const TURN_TRIES: Array[float] = [0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]
const FISH_HOP_SECONDS: float = 0.75
const FISH_HOP_HEIGHT: float = 0.45
const DOLPHIN_DEPTH: float = 0.42
const ORCA_DEPTH: float = 1.7
const ORCA_RISE_SECONDS: float = 2.4
const GULL_LAND_SECONDS: float = 2.4
const GULL_TAKEOFF_SECONDS: float = 1.8
enum Gull { OFF, CIRCLE, LANDING, PERCHED, TAKEOFF }

## One wandering group (a fish school, a turtle, a dolphin or orca pod).
class Swimmer:
	var on: bool = false
	var shown: bool = false
	var pos := Vector2.ZERO
	var dir: float = 0.0
	var wait: float = 0.0
	var seed_value: float = 0.0
	var timer: float = 0.0

var def: WildlifeDef
var field: TrashField
var boat: Boat
var juice: Juice
var camera_rig: CameraRig
var view: FirstPersonCamera

var _rng := RandomNumberGenerator.new()
## The quality preset's wildlife amount (Potato 0.25 ... Ultra 1).
var _amount: float = 1.0
var _t: float = 0.0
var _boat_xz := Vector2.ZERO
var _unlock_check: float = 0.0
## Rewards shown early by the cheat panel.
var _previews: Dictionary[StringName, bool] = {}
var _has_fish: bool = false
var _has_gulls: bool = false
var _has_turtles: bool = false
var _has_dolphins: bool = false
var _has_orcas: bool = false
var _has_whale: bool = false
var _has_glow: bool = false
var _has_rainbow: bool = false

# Fish: schools of swimmers, each fish trailing its spot in the formation.
var _fish: MultiMeshInstance3D
var _schools: Array[Swimmer] = []
var _fish_pos := PackedVector2Array()
var _fish_head := PackedFloat32Array()
var _fish_off := PackedVector2Array()
var _fish_hop := PackedFloat32Array()
# Seagulls: circle overhead, sometimes land on the boat.
var _gulls_flying: MultiMeshInstance3D
var _gulls_sitting: MultiMeshInstance3D
var _gull_state := PackedInt32Array()
var _gull_angle := PackedFloat32Array()
var _gull_time := PackedFloat32Array()
var _gull_from := PackedVector3Array()
var _gull_pos := PackedVector3Array()
var _gull_perch := PackedInt32Array()
var _perches := PackedVector3Array()
# Sea turtles.
var _turtle_mm: MultiMeshInstance3D
var _turtles: Array[Swimmer] = []
# Dolphins: one pod.
var _dolphin_mm: MultiMeshInstance3D
var _pod := Swimmer.new()
var _dol_pos := PackedVector2Array()
var _dol_leap := PackedFloat32Array()
var _dol_next := PackedFloat32Array()
# Orcas: one pod.
var _orca_mm: MultiMeshInstance3D
var _orca_pod := Swimmer.new()
var _orca_pos := PackedVector2Array()
var _orca_rise := PackedFloat32Array()
var _orca_next := PackedFloat32Array()
# The humpback: one big breach every so often.
var _whale_mm: MultiMeshInstance3D
var _whale_u: float = -1.0
var _whale_wait: float = 20.0
var _whale_at := Vector2.ZERO
var _whale_dir: float = 0.0
var _whale_splashes: int = 0
# Glowing waves and the rainbow (shader globals).
var _glow: float = 0.0
var _rainbow: float = 0.0

## The 100% win dance (WinDance): seconds since it began, or -1.
var _dance_t: float = -1.0
var _pose := WinDance.Pose.new()
## Each splashing dancer's height last frame (to splash as it crosses the surface).
var _dance_prev := PackedFloat32Array()

## The win dance is over (the camera can go back to first person).
signal dance_finished


func setup(wildlife_def: WildlifeDef, trash_field: TrashField, the_boat: Boat, the_juice: Juice,
		rig: CameraRig, first_person: FirstPersonCamera, amount: float = 1.0) -> void:
	def = wildlife_def if wildlife_def != null else WildlifeDef.new()
	_amount = clampf(amount, 0.0, 1.0)
	field = trash_field
	boat = the_boat
	juice = the_juice
	camera_rig = rig
	view = first_person
	_rng.seed = 7151
	_build_fish()
	_build_gulls()
	_build_turtles()
	_build_dolphins()
	_build_orcas()
	_build_whale()
	_on_boat_changed(boat.boat_def)
	EventBus.boat_changed.connect(_on_boat_changed)
	RenderingServer.global_shader_parameter_set(&"biolum", 0.0)
	RenderingServer.global_shader_parameter_set(&"rainbow", 0.0)


## Is this reward out there right now? (&"fish", &"gulls", ...)
func has(reward: StringName) -> bool:
	match reward:
		&"fish":
			return _has_fish
		&"gulls":
			return _has_gulls
		&"turtles":
			return _has_turtles
		&"dolphins":
			return _has_dolphins
		&"orcas":
			return _has_orcas
		&"whale":
			return _has_whale
		&"glow":
			return _has_glow
		&"rainbow":
			return _has_rainbow
	return false


## Shows a reward before you've earned it (the cheat panel, screenshots).
func preview(reward: StringName) -> void:
	if reward != &"":
		_previews[reward] = true
	_refresh_unlocks()


## Where an animal is right now (Vector3.INF = none out there). Screenshots use it.
func where_is(reward: StringName) -> Vector3:
	var p := Vector2.INF
	match reward:
		&"fish":
			for s: Swimmer in _schools:
				if s.on:
					p = s.pos
		&"gulls":
			for i: int in _gull_state.size():
				if _gull_state[i] == Gull.PERCHED or (_gull_state[i] == Gull.CIRCLE and p == Vector2.INF):
					return _gull_pos[i]
		&"turtles":
			for s: Swimmer in _turtles:
				if s.on:
					p = s.pos
		&"dolphins":
			p = _pod.pos if _pod.on else p
		&"orcas":
			p = _orca_pod.pos if _orca_pod.on else p
		&"whale":
			p = _whale_at if _whale_u >= 0.0 else p
	if p == Vector2.INF:
		return Vector3.INF
	return Vector3(p.x, WaveMath.height_at(p.x, p.y, WaveMath.shader_time), p.y)


## Starts a whale breach right away, if there's room (the cheat panel, screenshots).
func breach_now() -> bool:
	return _start_breach()


## A milestone just unlocked `reward`: show it off right away, close by and
## in front of the camera, instead of waiting for animals to wander in.
func welcome(reward: StringName) -> void:
	_refresh_unlocks()
	match reward:
		&"fish":
			for s: Swimmer in _schools:
				_spawn_in_view(s, 5.0, 10.0, 1.6)
		&"turtles":
			for s: Swimmer in _turtles:
				_spawn_in_view(s, 5.0, 11.0, 1.3)
		&"dolphins":
			if _spawn_in_view(_pod, 10.0, 16.0, 3.0):
				for k: int in _dol_next.size():
					_dol_next[k] = 0.2 + 0.35 * float(k)
		&"orcas":
			if _spawn_in_view(_orca_pod, 14.0, 22.0, 3.5):
				for k: int in _orca_next.size():
					_orca_next[k] = 0.4 + 1.2 * float(k)
		&"whale":
			_whale_wait = 1.2


## Puts a swimmer in clean water in front of the camera, swimming across
## the view. False if there's no clean spot there.
func _spawn_in_view(s: Swimmer, near: float, far: float, clear: float) -> bool:
	var look: float = _camera_angle()
	for _i: int in 12:
		var a: float = look + _rng.randf_range(-0.5, 0.5)
		var p: Vector2 = _boat_xz + Vector2(cos(a), sin(a)) * _rng.randf_range(near, far)
		if _clean_area(p, clear):
			s.on = true
			s.shown = false
			s.pos = p
			s.dir = look + (PI * 0.5 if _rng.randf() < 0.5 else -PI * 0.5)
			return true
	s.wait = 0.0
	return false


## How many of an animal to show on this quality preset (at least one).
func _count(n: int) -> int:
	return maxi(int(round(float(n) * _amount)), 1)


func _process(delta: float) -> void:
	if def == null:
		return
	_t += delta
	var bt: Transform3D = boat.get_global_transform_interpolated()
	_boat_xz = Vector2(bt.origin.x, bt.origin.z)
	if _dance_t >= 0.0:
		_update_dance(delta, bt)
		_update_glow(delta)
		return
	_unlock_check -= delta
	if _unlock_check <= 0.0:
		_unlock_check = 0.5
		_refresh_unlocks()
	if _has_fish:
		_update_fish(delta)
	if _has_gulls:
		_update_gulls(delta, bt)
	if _has_turtles:
		_update_turtles(delta)
	if _has_dolphins:
		_update_dolphins(delta)
	if _has_orcas:
		_update_orcas(delta)
	if _has_whale:
		_update_whale(delta)
	_update_glow(delta)


func _refresh_unlocks() -> void:
	var m: Milestones = GameState.milestones
	if m == null:
		return
	_has_fish = m.has_reward(&"fish") or _previews.has(&"fish")
	_has_gulls = m.has_reward(&"gulls") or _previews.has(&"gulls")
	_has_turtles = m.has_reward(&"turtles") or _previews.has(&"turtles")
	_has_dolphins = m.has_reward(&"dolphins") or _previews.has(&"dolphins")
	_has_orcas = m.has_reward(&"orcas") or _previews.has(&"orcas")
	_has_whale = m.has_reward(&"whale") or _previews.has(&"whale")
	_has_glow = m.has_reward(&"glow") or _previews.has(&"glow")
	_has_rainbow = m.has_reward(&"rainbow") or _previews.has(&"rainbow")
	_fish.visible = _has_fish
	_gulls_flying.visible = _has_gulls
	_gulls_sitting.visible = _has_gulls
	_turtle_mm.visible = _has_turtles
	_dolphin_mm.visible = _has_dolphins
	_orca_mm.visible = _has_orcas
	_whale_mm.visible = _has_whale and _whale_u >= 0.0


# =============================================================================
# Clean water
# =============================================================================

## True when no trash floats at p (world X/Z).
func _clean_at(p: Vector2) -> bool:
	var c: Vector2i = field.world_to_cell(p.x, p.y)
	return field.in_bounds(c) and field.pieces_at(c) == 0


## True when the water is clean in a circle of radius r around p (sampled).
func _clean_area(p: Vector2, r: float) -> bool:
	if not _clean_at(p):
		return false
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		if not _clean_at(p + Vector2(cos(a), sin(a)) * r):
			return false
	for i: int in 4:
		var a: float = TAU * (float(i) + 0.5) / 4.0
		if not _clean_at(p + Vector2(cos(a), sin(a)) * r * 0.5):
			return false
	return true


## A clean spot near the boat (mostly in front of the camera, so you see
## them), or Vector2.INF when there's none.
func _find_spot(clear: float, near: float, far: float) -> Vector2:
	var look: float = _camera_angle()
	for _i: int in 10:
		var a: float = look + _rng.randf_range(-1.3, 1.3) if _rng.randf() < 0.75 else _rng.randf() * TAU
		var p: Vector2 = _boat_xz + Vector2(cos(a), sin(a)) * _rng.randf_range(near, far)
		if _clean_area(p, clear):
			return p
	return Vector2.INF


## Which way (angle on the X/Z plane) the camera looks.
func _camera_angle() -> float:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return _rng.randf() * TAU
	var f: Vector3 = -cam.global_transform.basis.z
	return atan2(f.z, f.x)


## Moves a swimmer through clean water. Returns true while it's out there.
func _wander(s: Swimmer, speed: float, look: float, clear: float, delta: float) -> bool:
	if not s.on:
		s.wait -= delta
		if s.wait > 0.0:
			return false
		s.wait = def.respawn_seconds
		var p: Vector2 = _find_spot(clear, def.spawn_min_distance, def.spawn_max_distance)
		if not p.is_finite():
			return false
		s.on = true
		s.pos = p
		s.dir = _rng.randf() * TAU
		return true
	if s.pos.distance_to(_boat_xz) > def.despawn_distance:
		s.on = false
		return false
	s.dir += sin(_t * 0.37 + s.seed_value * 7.0) * 0.45 * delta
	if not _clean_area(s.pos + Vector2(cos(s.dir), sin(s.dir)) * look, clear * 0.6):
		var turned: bool = false
		for k: float in TURN_TRIES:
			var d2: float = s.dir + k
			if _clean_area(s.pos + Vector2(cos(d2), sin(d2)) * look, clear * 0.6):
				s.dir = lerp_angle(s.dir, d2, minf(delta * 4.0, 1.0))
				turned = true
				break
		if not turned:
			s.on = false # boxed in: it dives, and pops up somewhere cleaner
			return false
	s.pos += Vector2(cos(s.dir), sin(s.dir)) * speed * delta
	return true


static func _yaw_for(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)


func _sea(p: Vector2) -> float:
	return WaveMath.height_at(p.x, p.y, WaveMath.shader_time)


# =============================================================================
# Fish schools (1%)
# =============================================================================

func _update_fish(delta: float) -> void:
	var mm: MultiMesh = _fish.multimesh
	var n: int = maxi(def.fish_per_school, 1)
	var size: float = def.fish_length / FISH_MODEL_LENGTH
	for si: int in _schools.size():
		var s: Swimmer = _schools[si]
		var was_on: bool = s.on
		var on: bool = _wander(s, def.fish_speed, 2.5, 1.6, delta)
		if not on:
			if s.shown:
				s.shown = false
				for j: int in n:
					mm.set_instance_transform(si * n + j, ZERO_XFORM)
			continue
		if not was_on or not s.shown:
			s.shown = true
			for j: int in n:
				_fish_pos[si * n + j] = s.pos + _fish_off[si * n + j].rotated(s.dir)
		s.timer -= delta
		if s.timer <= 0.0:
			s.timer = _rng.randf_range(def.fish_hop_every.x, def.fish_hop_every.y)
			var k0: int = si * n + _rng.randi_range(0, n - 1)
			if _fish_hop[k0] < 0.0:
				_fish_hop[k0] = 0.0
				_splash2(_fish_pos[k0], 0.25)
		for j: int in n:
			var k: int = si * n + j
			var wob := Vector2(sin(_t * 1.3 + float(k)), cos(_t * 1.1 + float(k) * 1.7)) * 0.16
			var target: Vector2 = s.pos + _fish_off[k].rotated(s.dir) + wob
			var cur: Vector2 = _fish_pos[k]
			var step: Vector2 = (target - cur) * minf(delta * 2.5, 1.0)
			cur += step
			_fish_pos[k] = cur
			if step.length_squared() > 1e-6:
				_fish_head[k] = lerp_angle(_fish_head[k], _yaw_for(step), minf(delta * 6.0, 1.0))
			var y: float = _sea(cur) + FISH_RIDE
			var pitch: float = 0.0
			if _fish_hop[k] >= 0.0:
				var u: float = _fish_hop[k] + delta / FISH_HOP_SECONDS
				if u >= 1.0:
					_fish_hop[k] = -1.0
					_splash2(cur, 0.22)
				else:
					_fish_hop[k] = u
					y += sin(PI * u) * FISH_HOP_HEIGHT
					pitch = cos(PI * u) * 1.0
			var b := Basis(Vector3.UP, _fish_head[k]) * Basis(Vector3.RIGHT, pitch)
			mm.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * size), Vector3(cur.x, y, cur.y)))


func _splash2(p: Vector2, strength: float) -> void:
	if juice != null:
		juice.splash(Vector3(p.x, _sea(p), p.y), strength)


func _build_fish() -> void:
	var schools: int = _count(def.fish_schools)
	var n: int = maxi(def.fish_per_school, 1)
	var total: int = schools * n
	_fish = _multimesh("Fish", CreatureModels.fish(), total, {
		&"swim_zone": Vector2(-0.02, 0.24), &"swim_amp": 0.05, &"swim_freq": 13.0, &"swim_wave": 9.0,
		&"flap_amp": 0.0,
	}, true)
	_fish_pos.resize(total)
	_fish_head.resize(total)
	_fish_off.resize(total)
	_fish_hop.resize(total)
	_fish_hop.fill(-1.0)
	for si: int in schools:
		var s := Swimmer.new()
		s.seed_value = _rng.randf()
		s.wait = _rng.randf_range(0.0, 2.0)
		_schools.append(s)
		for j: int in n:
			var k: int = si * n + j
			# A loose oval: longer along the swimming direction.
			var a: float = _rng.randf() * TAU
			var r: float = sqrt(_rng.randf()) * def.school_spread
			_fish_off[k] = Vector2(cos(a) * r, sin(a) * r * 0.55)
			_fish.multimesh.set_instance_custom_data(k, Color(_rng.randf() * TAU, 1.0, 0.0, 0.0))
			_fish.multimesh.set_instance_color(k, SCHOOL_TINTS[si % SCHOOL_TINTS.size()])


# =============================================================================
# Seagulls (5%)
# =============================================================================

func _on_boat_changed(d: BoatDef) -> void:
	_perches = BoatModels.perches(d.model_builder)
	# Gulls sitting on the old boat take off.
	for g: int in _gull_state.size():
		if _gull_state[g] == Gull.PERCHED or _gull_state[g] == Gull.LANDING:
			_gull_state[g] = Gull.CIRCLE


func _update_gulls(delta: float, bt: Transform3D) -> void:
	var fly: MultiMesh = _gulls_flying.multimesh
	var sit: MultiMesh = _gulls_sitting.multimesh
	var center := Vector3(bt.origin.x, 0.0, bt.origin.z)
	for g: int in _gull_state.size():
		var phase: float = float(g) * 1.9
		var radius: float = def.gull_circle * (0.75 + 0.12 * float(g % 3))
		var height: float = def.gull_height * (0.85 + 0.1 * float(g % 4))
		var state: int = _gull_state[g]
		if state == Gull.OFF:
			_gull_state[g] = Gull.CIRCLE
			_gull_angle[g] = _rng.randf() * TAU
			state = Gull.CIRCLE
		var pos: Vector3
		var fwd: Vector3
		var flap: float = 0.0
		var roll: float = 0.0
		match state:
			Gull.CIRCLE:
				_gull_angle[g] += def.gull_speed / radius * delta
				var a: float = _gull_angle[g]
				pos = center + Vector3(cos(a) * radius, height + sin(_t * 0.7 + phase) * 0.8, sin(a) * radius)
				fwd = Vector3(-sin(a), 0.0, cos(a))
				roll = 0.35
				# Glide, with a burst of flapping now and then.
				flap = 0.15 if sin(_t * 0.6 + phase) < 0.55 else 1.0
				if not _perches.is_empty() and _rng.randf() < def.gull_land_chance * delta:
					var p: int = _free_perch()
					if p >= 0:
						_gull_state[g] = Gull.LANDING
						_gull_perch[g] = p
						_gull_time[g] = 0.0
						_gull_from[g] = pos
			Gull.LANDING, Gull.TAKEOFF:
				var landing: bool = state == Gull.LANDING
				var dur: float = GULL_LAND_SECONDS if landing else GULL_TAKEOFF_SECONDS
				_gull_time[g] += delta
				var u: float = clampf(_gull_time[g] / dur, 0.0, 1.0)
				var perch: Vector3 = bt * _perches[_gull_perch[g]]
				var circle_pt: Vector3 = center + Vector3(cos(_gull_angle[g]) * radius, height, sin(_gull_angle[g]) * radius)
				var a0: Vector3 = _gull_from[g] if landing else perch
				var a1: Vector3 = perch if landing else circle_pt
				var e: float = u * u * (3.0 - 2.0 * u)
				var mid: Vector3 = (a0 + a1) * 0.5 + Vector3.UP * 2.0
				pos = a0.lerp(mid, e).lerp(mid.lerp(a1, e), e)
				fwd = (a1 - a0) * Vector3(1.0, 0.0, 1.0)
				flap = 1.0
				if u >= 1.0:
					if landing:
						_gull_state[g] = Gull.PERCHED
						_gull_time[g] = _rng.randf_range(def.gull_perch_seconds.x, def.gull_perch_seconds.y)
					else:
						_gull_state[g] = Gull.CIRCLE
			Gull.PERCHED:
				_gull_time[g] -= delta
				pos = bt * _perches[_gull_perch[g]]
				fwd = -bt.basis.z.rotated(Vector3.UP, sin(_t * 0.5 + phase) * 0.6)
				if _gull_time[g] <= 0.0:
					_gull_state[g] = Gull.TAKEOFF
					_gull_time[g] = 0.0
					_gull_angle[g] = atan2(pos.z - center.z, pos.x - center.x)
		_gull_pos[g] = pos
		fwd.y = 0.0
		if fwd.length_squared() < 1e-6:
			fwd = Vector3.FORWARD
		var yaw: float = _yaw_for(Vector2(fwd.x, fwd.z))
		if _gull_state[g] == Gull.PERCHED:
			fly.set_instance_transform(g, ZERO_XFORM)
			sit.set_instance_transform(g, Transform3D(Basis(Vector3.UP, yaw), pos))
		else:
			sit.set_instance_transform(g, ZERO_XFORM)
			fly.set_instance_transform(g, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll), pos))
			fly.set_instance_custom_data(g, Color(phase, 0.0, flap, 0.12))


func _free_perch() -> int:
	var start: int = _rng.randi_range(0, _perches.size() - 1)
	for i: int in _perches.size():
		var p: int = (start + i) % _perches.size()
		var taken: bool = false
		for g: int in _gull_state.size():
			if (_gull_state[g] == Gull.PERCHED or _gull_state[g] == Gull.LANDING) and _gull_perch[g] == p:
				taken = true
				break
		if not taken:
			return p
	return -1


func _build_gulls() -> void:
	var n: int = _count(def.gulls)
	_gulls_flying = _multimesh("GullsFlying", CreatureModels.gull_flying(), n, {
		&"swim_amp": 0.0, &"flap_zone": Vector2(0.06, 0.5), &"flap_amp": 0.9, &"flap_freq": 9.0,
	}, false)
	_gulls_sitting = _multimesh("GullsSitting", CreatureModels.gull_perched(), n, {
		&"swim_amp": 0.0, &"flap_amp": 0.0,
	}, false)
	_gulls_sitting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_gull_state.resize(n)
	_gull_angle.resize(n)
	_gull_time.resize(n)
	_gull_from.resize(n)
	_gull_pos.resize(n)
	_gull_perch.resize(n)


# =============================================================================
# Sea turtles (10%)
# =============================================================================

func _update_turtles(delta: float) -> void:
	var mm: MultiMesh = _turtle_mm.multimesh
	var size: float = def.turtle_length / TURTLE_MODEL_LENGTH
	for i: int in _turtles.size():
		var s: Swimmer = _turtles[i]
		if not _wander(s, def.turtle_speed, 1.6, 1.3, delta):
			if s.shown:
				s.shown = false
				mm.set_instance_transform(i, ZERO_XFORM)
			continue
		s.shown = true
		var y: float = _sea(s.pos) + TURTLE_RIDE + sin(_t * 1.1 + s.seed_value * 9.0) * 0.02
		var b := Basis(Vector3.UP, _yaw_for(Vector2(cos(s.dir), sin(s.dir))))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * size), Vector3(s.pos.x, y, s.pos.y)))


func _build_turtles() -> void:
	var n: int = _count(def.turtles)
	_turtle_mm = _multimesh("Turtles", CreatureModels.turtle(), n, {
		&"swim_zone": Vector2(0.3, 0.5), &"swim_amp": 0.03, &"swim_freq": 3.0, &"swim_wave": 2.0,
		&"flap_zone": Vector2(0.22, 0.6), &"flap_amp": 0.55, &"flap_freq": 2.6,
	}, true)
	for i: int in n:
		var s := Swimmer.new()
		s.seed_value = _rng.randf()
		s.wait = _rng.randf_range(0.0, 3.0)
		_turtles.append(s)
		_turtle_mm.multimesh.set_instance_custom_data(i, Color(_rng.randf() * TAU, 1.0, 1.0, 0.0))


# =============================================================================
# Dolphins (25%): a pod that leaps as it goes
# =============================================================================

func _update_dolphins(delta: float) -> void:
	var mm: MultiMesh = _dolphin_mm.multimesh
	var n: int = _dol_pos.size()
	var was_on: bool = _pod.on
	if not _wander(_pod, def.dolphin_speed, 6.0, 3.0, delta):
		if _pod.shown:
			_pod.shown = false
			for k: int in n:
				mm.set_instance_transform(k, ZERO_XFORM)
		return
	var fwd := Vector2(cos(_pod.dir), sin(_pod.dir))
	for k: int in n:
		# A loose V: side by side, the outer ones a little behind.
		var lateral: float = (float(k) - float(n - 1) * 0.5) * 1.7
		var back: float = absf(float(k) - float(n - 1) * 0.5) * 1.3
		var target: Vector2 = _pod.pos + Vector2(-fwd.y, fwd.x) * lateral - fwd * back
		if not was_on or not _pod.shown:
			_dol_pos[k] = target
		_dol_pos[k] += (target - _dol_pos[k]) * minf(delta * 3.0, 1.0)
		var p: Vector2 = _dol_pos[k]
		var y: float = _sea(p) - DOLPHIN_DEPTH
		var pitch: float = 0.0
		if _dol_leap[k] < 0.0:
			_dol_next[k] -= delta
			if _dol_next[k] <= 0.0:
				_dol_leap[k] = 0.0
		else:
			var u0: float = _dol_leap[k]
			var u: float = u0 + delta / def.dolphin_leap_seconds
			var h: float = def.dolphin_leap_height + DOLPHIN_DEPTH
			if u0 < 0.12 and u >= 0.12:
				_splash2(p, 0.8)
			if u0 < 0.88 and u >= 0.88:
				_splash2(p + fwd * 0.8, 1.0)
			if u >= 1.0:
				_dol_leap[k] = -1.0
				_dol_next[k] = _rng.randf_range(def.dolphin_leap_every.x, def.dolphin_leap_every.y)
			else:
				_dol_leap[k] = u
				y += sin(PI * u) * h
				pitch = atan2(PI * cos(PI * u) * h, def.dolphin_speed * def.dolphin_leap_seconds)
		var b := Basis(Vector3.UP, _yaw_for(fwd)) * Basis(Vector3.RIGHT, pitch)
		mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, y, p.y)))
	_pod.shown = true


func _build_dolphins() -> void:
	var n: int = _count(def.dolphins)
	_dolphin_mm = _multimesh("Dolphins", CreatureModels.dolphin(), n, {
		&"swim_zone": Vector2(0.1, 1.4), &"swim_amp": 0.14, &"swim_freq": 7.0, &"swim_wave": 1.2,
		&"swim_vertical": 1.0, &"flap_amp": 0.0,
	}, false)
	_dol_pos.resize(n)
	_dol_leap.resize(n)
	_dol_leap.fill(-1.0)
	_dol_next.resize(n)
	for k: int in n:
		_dol_next[k] = _rng.randf_range(0.3, def.dolphin_leap_every.y)
		_dolphin_mm.multimesh.set_instance_custom_data(k, Color(_rng.randf() * TAU, 1.0, 0.0, 0.0))
	_pod.seed_value = 0.37
	_pod.wait = 1.0


# =============================================================================
# Orcas (50%): a pod that rolls up for air with a spout
# =============================================================================

func _update_orcas(delta: float) -> void:
	var mm: MultiMesh = _orca_mm.multimesh
	var n: int = _orca_pos.size()
	var was_on: bool = _orca_pod.on
	if not _wander(_orca_pod, def.orca_speed, 7.0, 3.5, delta):
		if _orca_pod.shown:
			_orca_pod.shown = false
			for k: int in n:
				mm.set_instance_transform(k, ZERO_XFORM)
		return
	var fwd := Vector2(cos(_orca_pod.dir), sin(_orca_pod.dir))
	for k: int in n:
		var side: float = (float(k) - float(n - 1) * 0.5) * 3.2
		var target: Vector2 = _orca_pod.pos + Vector2(-fwd.y, fwd.x) * side - fwd * float(k % 2) * 2.5
		if not was_on or not _orca_pod.shown:
			_orca_pos[k] = target
		_orca_pos[k] += (target - _orca_pos[k]) * minf(delta * 2.0, 1.0)
		var p: Vector2 = _orca_pos[k]
		var y: float = _sea(p) - ORCA_DEPTH - 1.0
		var pitch: float = 0.0
		if _orca_rise[k] < 0.0:
			_orca_next[k] -= delta
			if _orca_next[k] <= 0.0:
				_orca_rise[k] = 0.0
		else:
			var u0: float = _orca_rise[k]
			var u: float = u0 + delta / ORCA_RISE_SECONDS
			if u0 < 0.3 and u >= 0.3:
				# Coming up for air: a spout of spray.
				_splash2(p + fwd * 1.6, 0.7)
			if u >= 1.0:
				_orca_rise[k] = -1.0
				_orca_next[k] = _rng.randf_range(def.orca_surface_every.x, def.orca_surface_every.y)
			else:
				_orca_rise[k] = u
				y = _sea(p) - ORCA_DEPTH + sin(PI * u) * (ORCA_DEPTH + 0.15)
				pitch = cos(PI * u) * 0.2
		var b := Basis(Vector3.UP, _yaw_for(fwd)) * Basis(Vector3.RIGHT, pitch)
		mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, y, p.y)))
	_orca_pod.shown = true


func _build_orcas() -> void:
	var n: int = _count(def.orcas)
	_orca_mm = _multimesh("Orcas", CreatureModels.orca(), n, {
		&"swim_zone": Vector2(0.5, 3.4), &"swim_amp": 0.22, &"swim_freq": 3.5, &"swim_wave": 0.5,
		&"swim_vertical": 1.0, &"flap_amp": 0.0,
	}, false)
	_orca_pos.resize(n)
	_orca_rise.resize(n)
	_orca_rise.fill(-1.0)
	_orca_next.resize(n)
	for k: int in n:
		_orca_next[k] = _rng.randf_range(0.5, def.orca_surface_every.x)
		_orca_mm.multimesh.set_instance_custom_data(k, Color(_rng.randf() * TAU, 1.0, 0.0, 0.0))
	_orca_pod.seed_value = 0.71
	_orca_pod.wait = 2.0


# =============================================================================
# The humpback (75%): a rare, huge breach
# =============================================================================

func _update_whale(delta: float) -> void:
	if _whale_u < 0.0:
		_whale_wait -= delta
		if _whale_wait <= 0.0:
			_whale_wait = 5.0 # no room? try again soon
			if _start_breach():
				_whale_wait = _rng.randf_range(def.whale_breach_every.x, def.whale_breach_every.y)
		return
	var u0: float = _whale_u
	var u: float = u0 + delta / maxf(def.whale_breach_seconds, 0.5)
	var fwd := Vector2(cos(_whale_dir), sin(_whale_dir))
	# Rise nose-first, twist onto its side at the top, crash down, sink away.
	var y: float
	var pitch: float
	var roll: float
	var along: float
	if u < 0.35:
		var e: float = 1.0 - pow(1.0 - u / 0.35, 2.0)
		y = lerpf(-10.0, 4.2, e)
		pitch = lerpf(1.45, 1.0, e)
		roll = 0.0
		along = lerpf(-2.0, 1.5, e)
	elif u < 0.62:
		var e: float = (u - 0.35) / 0.27
		y = lerpf(4.2, 0.2, e * e)
		pitch = lerpf(1.0, 0.15, e)
		roll = lerpf(0.0, 1.75, e)
		along = lerpf(1.5, 4.0, e)
	else:
		var e: float = (u - 0.62) / 0.38
		y = lerpf(0.2, -10.0, e)
		pitch = lerpf(0.15, -0.35, e)
		roll = 1.75
		along = lerpf(4.0, 6.0, e)
	var p: Vector2 = _whale_at + fwd * along
	if _whale_splashes == 0 and u >= 0.08:
		_whale_splashes = 1
		_splash2(p + fwd * 2.0, 3.0)
	if _whale_splashes == 1 and u >= 0.6:
		_whale_splashes = 2
		_splash2(p, 7.0)
		_splash2(p + fwd * 3.5, 4.0)
		_splash2(p - fwd * 3.0, 4.0)
		if juice != null:
			juice.pulse_ring(Vector3(p.x, _sea(p), p.y), 9.0, true)
		var dist: float = p.distance_to(_boat_xz)
		var shake: float = clampf(1.0 - dist / 70.0, 0.0, 1.0)
		if camera_rig != null:
			camera_rig.shake(shake * 0.8)
		if view != null:
			view.kick(shake * 2.0)
	if u >= 1.0:
		_whale_u = -1.0
		_whale_mm.visible = false
		return
	_whale_u = u
	var b := Basis(Vector3.UP, _yaw_for(fwd)) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, roll)
	_whale_mm.multimesh.set_instance_transform(0, Transform3D(b, Vector3(p.x, _sea(p) + y, p.y)))


func _start_breach() -> bool:
	if _whale_u >= 0.0:
		return false
	var spot: Vector2 = _find_spot(def.whale_clear_radius, def.whale_distance.x, def.whale_distance.y)
	if not spot.is_finite():
		return false
	_whale_at = spot
	# Sideways to the camera: the best view of the twist.
	_whale_dir = _camera_angle() + (PI * 0.5 if _rng.randf() < 0.5 else -PI * 0.5)
	_whale_u = 0.0
	_whale_splashes = 0
	_whale_mm.visible = true
	return true


## The flying-gull and whale shapes, so chat events can borrow them instead
## of building copies (null if this sea has none).
func shared_shape(kind: StringName) -> Mesh:
	var mmi: MultiMeshInstance3D = null
	if kind == &"gull_flying":
		mmi = _gulls_flying
	elif kind == &"whale":
		mmi = _whale_mm
	if mmi == null or mmi.multimesh == null:
		return null
	return mmi.multimesh.mesh


func _build_whale() -> void:
	_whale_mm = _multimesh("Humpback", CreatureModels.whale(), 1, {
		&"swim_zone": Vector2(2.0, 7.0), &"swim_amp": 0.45, &"swim_freq": 2.0, &"swim_wave": 0.25,
		&"swim_vertical": 1.0, &"flap_zone": Vector2(1.3, 4.3), &"flap_amp": 0.22, &"flap_freq": 1.6,
	}, false)
	_whale_mm.multimesh.set_instance_custom_data(0, Color(0.0, 1.0, 1.0, 0.0))
	_whale_mm.visible = false
	_whale_wait = _rng.randf_range(8.0, 16.0)


# =============================================================================
# The win dance (100%): everyone dances round the boat (see WinDance)
# =============================================================================

## Starts the win dance: every animal comes and dances in rings round the
## boat on one beat. It ends by itself (dance_finished).
func start_dance() -> void:
	_dance_t = 0.0
	for mmi: MultiMeshInstance3D in [_fish, _turtle_mm, _dolphin_mm, _orca_mm, _whale_mm, _gulls_flying]:
		mmi.visible = true
		# Everyone in step: the same tail-swish and wing-beat phase.
		var mm: MultiMesh = mmi.multimesh
		if mmi != _gulls_flying:
			for k: int in mm.instance_count:
				var c: Color = mm.get_instance_custom_data(k)
				mm.set_instance_custom_data(k, Color(0.0, c.g, c.b, c.a))
	_gulls_sitting.visible = false
	var splashers: int = _fish.multimesh.instance_count + _turtle_mm.multimesh.instance_count \
			+ _dolphin_mm.multimesh.instance_count + _orca_mm.multimesh.instance_count + 1
	_dance_prev.resize(splashers)
	_dance_prev.fill(-99.0)


func is_dancing() -> bool:
	return _dance_t >= 0.0


## Which beat of the dance it is (negative in the lead-in; -INF = no dance).
func dance_beat() -> float:
	return WinDance.beat_at(_dance_t, def) if _dance_t >= 0.0 else -INF


## How long the whole dance takes, lead-in included (s).
func dance_seconds() -> float:
	return def.dance_lead_in + WinDance.length_seconds(def)


## Ends the dance early (dev tools); it also ends by itself.
func stop_dance() -> void:
	if _dance_t >= 0.0:
		_end_dance()


func _update_dance(delta: float, bt: Transform3D) -> void:
	_dance_t += delta
	var b: float = WinDance.beat_at(_dance_t, def)
	if b >= WinDance.FINALE_END:
		_end_dance()
		return
	# The rings follow the boat around (level, turned with it).
	var heading: float = LookMath.heading_of(bt.basis)
	var flat := Transform3D(Basis(Vector3.UP, heading), Vector3(bt.origin.x, 0.0, bt.origin.z))
	var bd: BoatDef = boat.boat_def
	var hull := Vector2(bd.hull_half_width, bd.hull_half_length)
	var slot: int = 0
	slot = _dance_group(_fish.multimesh, WinDance.Kind.FISH, def.fish_length / FISH_MODEL_LENGTH, FISH_RIDE, 0.25, 8,
			b, hull, flat, heading, slot)
	slot = _dance_group(_turtle_mm.multimesh, WinDance.Kind.TURTLE, def.turtle_length / TURTLE_MODEL_LENGTH,
			TURTLE_RIDE, 0.45, 1, b, hull, flat, heading, slot)
	slot = _dance_group(_dolphin_mm.multimesh, WinDance.Kind.DOLPHIN, 1.0, 0.0, 0.9, 1, b, hull, flat, heading, slot)
	slot = _dance_group(_orca_mm.multimesh, WinDance.Kind.ORCA, 1.0, 0.0, 1.5, 1, b, hull, flat, heading, slot)
	_dance_group(_whale_mm.multimesh, WinDance.Kind.WHALE, 1.0, 0.0, 6.0, 1, b, hull, flat, heading, slot)
	# Gulls circle overhead, wings beating together.
	var fly: MultiMesh = _gulls_flying.multimesh
	var sit: MultiMesh = _gulls_sitting.multimesh
	var gulls: int = fly.instance_count
	for g: int in gulls:
		WinDance.pose_into(_pose, WinDance.Kind.GULL, g, gulls, b, hull, def)
		var p: Vector3 = flat * Vector3(_pose.pos.x, 0.0, _pose.pos.z)
		sit.set_instance_transform(g, ZERO_XFORM)
		var gb := Basis(Vector3.UP, heading + _pose.yaw) * Basis(Vector3.BACK, _pose.roll)
		fly.set_instance_transform(g, Transform3D(gb, Vector3(p.x, _pose.pos.y, p.z)))
		fly.set_instance_custom_data(g, Color(0.0, 0.0, 1.0, 0.12))
	# The camera (behind the boat) slowly circles the party.
	if camera_rig != null and camera_rig.is_active():
		var u: float = clampf(_dance_t / dance_seconds(), 0.0, 1.0)
		var yaw: float = deg_to_rad(def.dance_camera_start) + def.dance_camera_turns * TAU * u
		# It starts high, to see the rings, and sinks toward the water so the
		# sky (and the fireworks) fill the second half.
		var low: float = smoothstep(def.dance_camera_sink_from, def.dance_camera_sink_from + 0.25, u)
		camera_rig.show_orbit(yaw, lerpf(def.dance_camera_pitch, def.dance_camera_pitch_end, low), (hull.y + def.dance_orca_gap) * def.dance_camera_distance)


## Places every animal in one MultiMesh where the dance puts it. Every
## `splash_every`-th one splashes as it crosses the surface (so the fish
## don't drown the screen in foam). Returns the next splash slot.
func _dance_group(mm: MultiMesh, kind: WinDance.Kind, size: float, ride: float, splash: float, splash_every: int,
		b: float, hull: Vector2, flat: Transform3D, heading: float, slot: int) -> int:
	var n: int = mm.instance_count
	for k: int in n:
		WinDance.pose_into(_pose, kind, k, n, b, hull, def)
		var p: Vector3 = flat * Vector3(_pose.pos.x, 0.0, _pose.pos.z)
		var sea: float = _sea(Vector2(p.x, p.z))
		if _pose.shown:
			var turn := Basis(Vector3.UP, heading + _pose.yaw) * Basis(Vector3.RIGHT, _pose.pitch) \
					* Basis(Vector3.FORWARD, _pose.roll)
			mm.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * size), Vector3(p.x, sea + ride + _pose.pos.y, p.z)))
		else:
			mm.set_instance_transform(k, ZERO_XFORM)
		if k % splash_every != 0:
			continue
		var prev: float = _dance_prev[slot + k]
		var now: float = _pose.pos.y
		_dance_prev[slot + k] = now
		if prev > -90.0 and _pose.shown and (prev < 0.0) != (now < 0.0):
			_dance_splash(Vector3(p.x, sea, p.z), splash)
	return slot + n


func _dance_splash(at: Vector3, strength: float) -> void:
	if juice == null:
		return
	juice.splash(at, strength)
	if strength >= 4.0:
		# The humpback: a ring of foam and a thump you feel.
		juice.pulse_ring(at, 9.0, true)
		if camera_rig != null and camera_rig.is_active():
			camera_rig.shake(0.5)
		elif view != null:
			view.kick(1.2)


func _end_dance() -> void:
	_dance_t = -1.0
	# Everyone dives away; normal life picks up again bit by bit.
	for mmi: MultiMeshInstance3D in [_fish, _turtle_mm, _dolphin_mm, _orca_mm, _whale_mm, _gulls_flying, _gulls_sitting]:
		var mm: MultiMesh = mmi.multimesh
		for k: int in mm.instance_count:
			mm.set_instance_transform(k, ZERO_XFORM)
			if mmi != _gulls_flying and mmi != _gulls_sitting and mmi != _whale_mm:
				var c: Color = mm.get_instance_custom_data(k)
				mm.set_instance_custom_data(k, Color(_rng.randf() * TAU, c.g, c.b, c.a))
	var everyone: Array[Swimmer] = []
	everyone.append_array(_schools)
	everyone.append_array(_turtles)
	everyone.append(_pod)
	everyone.append(_orca_pod)
	for s: Swimmer in everyone:
		s.on = false
		s.shown = false
		s.wait = _rng.randf_range(1.0, 4.0)
	_gull_state.fill(Gull.OFF)
	_fish_hop.fill(-1.0)
	_dol_leap.fill(-1.0)
	_orca_rise.fill(-1.0)
	_whale_u = -1.0
	_whale_wait = _rng.randf_range(def.whale_breach_every.x, def.whale_breach_every.y)
	_refresh_unlocks()
	if camera_rig != null:
		camera_rig.end_show()
	dance_finished.emit()


# =============================================================================
# Glowing waves (90%) and the rainbow (99%)
# =============================================================================

func _update_glow(delta: float) -> void:
	var rate: float = delta / maxf(def.fade_in_seconds, 0.01)
	var glow_goal: float = def.glow_strength if _has_glow else 0.0
	var rainbow_goal: float = def.rainbow_strength if _has_rainbow else 0.0
	if _glow != glow_goal:
		_glow = move_toward(_glow, glow_goal, rate)
		RenderingServer.global_shader_parameter_set(&"biolum", _glow)
	if _rainbow != rainbow_goal:
		_rainbow = move_toward(_rainbow, rainbow_goal, rate)
		RenderingServer.global_shader_parameter_set(&"rainbow", _rainbow)


# =============================================================================
# Building
# =============================================================================

## One MultiMesh of `count` animals using the creature shader with `params`
## (the outline pass gets the same numbers so it moves with the body).
func _multimesh(node_name: String, mesh: ArrayMesh, count: int, params: Dictionary,
		tinted: bool) -> MultiMeshInstance3D:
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
	mm.use_colors = tinted
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for k: int in count:
		mm.set_instance_transform(k, ZERO_XFORM)
		if tinted:
			mm.set_instance_color(k, Color.WHITE)
	mm.custom_aabb = HUGE_AABB
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.visible = false
	add_child(mmi)
	return mmi
