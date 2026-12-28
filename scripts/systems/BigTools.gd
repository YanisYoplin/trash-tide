class_name BigTools
extends Node3D
## The late-game power tools (Phase 5, spec section 7):
##   Whirlpool Generator  blow the seashell horn: a giant whirlpool opens where
##                        you aim, drags the trash round and round and swallows
##                        it from the middle out; a waterspout of pieces flies
##                        into the Recycler.
##   Channel Cutter       aim a pair of channel markers, then send a foaming
##                        wave through them to open a sailing lane.
##   Orbital Laser        press FIRE: a target ring locks on, a beam slams down
##                        from space, the trash floats up glowing and is gone
##                        (vaporized straight into the Recycler's account).
## Also the one door every big haul goes through (haul()): the Cleaner Drones
## and the Sweeper Booms use it too. A haul is counted, paid by the Recycler
## in lumps, announced with EventBus.bulk_collected, and only a few pieces
## actually fly (for the show).
##
## Clearing thousands of pieces in one frame would stutter, so every big
## clear is a ClearJob or CutterSweep worked off at most LateGameDef.pieces_per_frame
## pieces per frame (well under the renderer's mass-rebuild threshold).

const WHIRLPOOL_SHADER: Shader = preload("res://shaders/whirlpool.gdshader")
const BEAM_SHADER: Shader = preload("res://shaders/laser_beam.gdshader")
const CUTTER_SHADER: Shader = preload("res://shaders/channel_cutter.gdshader")
const StormCoil = preload("res://scripts/systems/StormCoil.gd")
var coil: StormCoil

const CutterSweep = preload("res://scripts/systems/CutterSweep.gd")
## The whirlpool art: arms, colors (a bigger, wilder cousin of Maelstrom Hands').
const WHIRL_ARMS: float = 6.0
const WHIRL_TURNS_PER_SECOND: float = 0.9
## The laser's target ring (m above the water) and how much bigger it starts.
const RETICLE_LIFT: float = 0.12
const RETICLE_START: float = 2.6
## Smoke puffs after a laser hit (drawn by the toon effects kit, juice.fx).
const PUFFS: int = 12
const PUFF_LIFE: float = 1.6

var late: LateGameDef
var field: TrashField
var renderer: TrashRenderer
var recycler: Recycler
var juice: Juice
var ocean: Ocean
var view: FirstPersonCamera
var camera_rig: CameraRig

var _rng := RandomNumberGenerator.new()
# Scratch arrays, reused every frame (no allocations while playing).
var _types := PackedInt32Array()
var _keys := PackedInt32Array()

# --- The whirlpool ---
var _whirl_job: ClearJob
var _whirl_t: float = -1.0
var _whirl_mesh: MeshInstance3D
var _whirl_mat: ShaderMaterial
var _whirl_flights_left: int = 0
var _whirl_flight_timer: float = 0.0

# --- The laser ---
const LaserEcho = preload("res://scripts/systems/LaserEcho.gd")
var _laser_echo: LaserEcho
var _echo_share: float = 0.0
var _laser_job: ClearJob
var _laser_t: float = -1.0
var _laser_hit: bool = false
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _reticle: MeshInstance3D

# The same strip previews a shot and carries its wave when fired.
var _cutter := CutterSweep.new()
var _cutting: bool = false
var _cut_weight: float
var _lane: MeshInstance3D
var _lane_mat: ShaderMaterial


func setup(late_def: LateGameDef, trash_field: TrashField, trash_renderer: TrashRenderer,
		the_recycler: Recycler, the_juice: Juice, the_ocean: Ocean,
		first_person: FirstPersonCamera, rig: CameraRig) -> void:
	late = late_def if late_def != null else LateGameDef.new()
	field = trash_field
	renderer = trash_renderer
	recycler = the_recycler
	juice = the_juice
	ocean = the_ocean
	view = first_person
	camera_rig = rig
	name = "BigTools"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	_build()
	coil = StormCoil.new()
	add_child(coil)
	coil.setup(self)
	RenderingServer.global_shader_parameter_set(&"vortex", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"laser_burn", Vector4.ZERO)


# =============================================================================
# Hauls (every big tool)
# =============================================================================

## Pays for pieces a big tool just took: `types` = their trash types, `from` =
## about where (for effects), `combo_weight` = how much each piece feeds the
## combo. The Recycler crunches them at its speed and pays in lumps.
## Returns the combo multiplier they were taken at.
## `pay_share` >= 0 (chat help events, Phase 8): pays that share of the value,
## without your combo, and the pieces don't count as ones you collected.
func haul(types: PackedInt32Array, from: Vector3, source: StringName, combo_weight: float,
		pay_share: float = -1.0) -> float:
	var n: int = types.size()
	if n == 0:
		return 1.0
	var chat: bool = pay_share >= 0.0
	var combo: float = pay_share if chat else (GameState.combo.add(combo_weight * float(n)) 
			if combo_weight > 0.0 else GameState.combo.multiplier())
	if combo_weight > 0.0 and not chat:
		EventBus.combo_changed.emit(combo)
	var value: float = 0.0
	for ty: int in types:
		var t: TrashType = field.types[ty]
		value += t.value
		if t.is_jackpot:
			EventBus.jackpot_found.emit(ty, from)
	# Help and crew shares aren't combo multipliers, even if a streak is live.
	var payout: float = value * combo
	recycler.accept_bulk(n, payout, 0.0 if chat else payout - value)
	if not chat:
		GameState.count_collected(n)
		# DeckCrew handles its hose and magnet separately, because every
		# station reports as "crew". Never charge from lightning or gifts.
		if coil != null and source in [&"vacuum", &"magnet", &"cutter", &"whirlpool", &"laser"]:
			coil.feed(from, n)
	EventBus.bulk_collected.emit(from, n, source)
	return combo


## A piece of a haul flies into the hopper for the show. `key` = its slot key
## (cell x 32 + slot) from TrashField.take_from_cell.
func show_flight(key: int, type_index: int, delay: float, duration: float, arc: float,
		swirl: float = 0.0) -> void:
	@warning_ignore("integer_division")
	var i: int = key / TrashField.SLOTS
	var slot: int = key % TrashField.SLOTS
	var paint: Vector2 = renderer.slot_paint(i, slot, type_index)
	var piece_scale: float = renderer.slot_scale(i, slot, type_index)
	var rest: Vector2 = field.slot_position(i, slot)
	var d: Vector3 = WaveMath.displacement(rest.x, rest.y, WaveMath.shader_time)
	var from := Vector3(rest.x + d.x, d.y + field.types[type_index].waterline_offset, rest.y + d.z)
	juice.launch_show(type_index, paint.x, paint.y, piece_scale, from, delay, duration, arc, swirl)


# =============================================================================
# Firing
# =============================================================================

## True while that big tool is still busy with its last use.
func is_busy(kind: StringName) -> bool:
	match kind:
		&"whirlpool":
			return _whirl_t >= 0.0
		&"laser":
			return _laser_t >= 0.0
		&"cutter":
			return _cutting
	return false


func cutter_has_target(from: Vector2, to: Vector2, radius: float) -> bool:
	return _cutter.has_target(field, from, to, radius)


## A shot in progress owns the strip, even when the player turns or swaps tools.
func preview_cutter(on: bool, from: Vector2, to: Vector2, radius: float) -> void:
	if _cutting:
		return
	_lane.visible = on
	if on:
		_place_lane(from, to, radius)


func _place_lane(from: Vector2, to: Vector2, radius: float) -> void:
	var mid: Vector2 = (from + to) * 0.5
	var delta_xz: Vector2 = to - from
	var facing := Vector3(delta_xz.x, 0.0, delta_xz.y)
	var size := Vector3(radius * 2.0, 1.0, delta_xz.length())
	_lane.global_transform = Transform3D(Basis.looking_at(facing).scaled_local(size), Vector3(mid.x, 0.0, mid.y))


## A lane uses two points rather than a target circle. A miss leaves the
## remote charged, so the captain can keep steering toward the next bank.
func fire_cutter(from: Vector2, to: Vector2, tool: CleanupTool) -> bool:
	if _cutting or not _cutter.launch(field, from, to, tool):
		return false
	_cutting = true
	_cut_weight = tool.def.combo_weight
	var end: Vector2 = from + _cutter.direction * _cutter.distance
	_place_lane(from, end, _cutter.radius)
	_lane_mat.set_shader_parameter(&"front", 0.0)
	_lane.visible = true
	AudioBus.play(&"perk_whoosh")
	EventBus.big_tool_fired.emit(&"cutter", Vector3(end.x, 0.0, end.y), _cutter.radius)
	return true


## Fires a big tool at `where` (on the water). `radius` and `max_pieces` come
## from the tool (with its upgrades). False if it's still busy.
func fire(kind: StringName, where: Vector3, radius: float, max_pieces: int) -> bool:
	if is_busy(kind):
		return false
	var at := Vector2(where.x, where.z)
	match kind:
		&"whirlpool":
			_whirl_job = ClearJob.new(field, at, radius, max_pieces, kind)
			_whirl_job.reach_share = 0.0
			_whirl_t = 0.0
			_whirl_flights_left = late.vortex_flights
			_whirl_flight_timer = 0.0
			_whirl_mesh.global_position = Vector3(at.x, 0.0, at.y)
			_whirl_mesh.scale = Vector3(radius * 1.25, 1.0, radius * 1.25)
			_whirl_mesh.visible = true
			juice.splash(where, 2.5)
			ocean.add_ripple(where, 2.0)
			_shake(0.6)
		&"laser":
			_laser_job = ClearJob.new(field, at, radius, max_pieces, kind)
			_laser_job.reach_share = 0.0
			_laser_t = 0.0
			_laser_hit = false
			_laser_echo = null
			_echo_share = GameState.progress.stat(&"laser_echo", 0.0) if GameState.progress != null else 0.0
			_reticle.global_position = Vector3(at.x, where.y + RETICLE_LIFT, at.y)
			_reticle.visible = true
			_beam.visible = true
			_beam.global_position = Vector3(at.x, where.y + late.laser_height * 0.5, at.y)
			_beam.scale = Vector3(radius * late.laser_width_share, late.laser_height, radius * late.laser_width_share)
			_beam_mat.set_shader_parameter(&"power", 0.0)
		_:
			return false
	EventBus.big_tool_fired.emit(kind, where, radius)
	return true


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	if late == null:
		return
	# Earlier collectors may already have spent some of this frame's allowance.
	var budget: int = maxi(0, late.pieces_per_frame - field.pending_removed.size())
	if _laser_t >= 0.0:
		budget -= _update_laser(delta, budget)
	if _whirl_t >= 0.0:
		budget -= _update_whirlpool(delta, maxi(budget, 0))
	if _cutting:
		_update_cutter(delta, maxi(budget, 0))


func _update_cutter(delta: float, budget: int) -> void:
	_types.clear()
	_keys.clear()
	_cutter.step(field, delta, budget, _types, _keys)
	_lane_mat.set_shader_parameter(&"front", _cutter.front)
	var at: Vector2 = _cutter.start + _cutter.direction * _cutter.front
	var where := Vector3(at.x, WaveMath.height_at(at.x, at.y, WaveMath.shader_time), at.y)
	if not _types.is_empty():
		haul(_types, where, &"cutter", _cut_weight)
	if _cutter.is_done():
		_cutting = false
		_lane.visible = false
		_lane_mat.set_shader_parameter(&"front", -1.0)
		juice.splash(where, late.charge_splash)
		juice.pulse_ring(where, _cutter.radius, true)
		ocean.add_ripple(where, late.charge_ripple)


func _update_whirlpool(delta: float, budget: int) -> int:
	_whirl_t += delta
	var life: float = maxf(late.vortex_seconds, 0.1)
	var u: float = minf(_whirl_t / life, 1.0)
	# It swallows from the middle out while it spins.
	_whirl_job.reach_share = smoothstep(0.08, 0.8, u)
	var r: float = _whirl_job.radius
	RenderingServer.global_shader_parameter_set(&"vortex", Vector4(_whirl_job.center.x, _whirl_job.center.y, r, maxf(u, 0.001)))
	_whirl_mat.set_shader_parameter(&"age", u)
	_whirl_mat.set_shader_parameter(&"spin", _whirl_t * WHIRL_TURNS_PER_SECOND * (1.0 + u * 2.0))
	_types.clear()
	_keys.clear()
	var n: int = _whirl_job.step(field, budget, _types, _keys)
	if n > 0:
		var where := Vector3(_whirl_job.center.x, 0.0, _whirl_job.center.y)
		haul(_types, where, &"whirlpool", late.vortex_combo_weight)
		_whirl_spout(delta, n)
	if u >= 1.0 and _whirl_job.is_done():
		# The last gulp: a big splash and a foam ring where it closes.
		var mid := Vector3(_whirl_job.center.x, 0.0, _whirl_job.center.y)
		juice.splash(mid, 3.0)
		juice.pulse_ring(mid, r * 0.6, true)
		juice.hitstop(late.big_clear_hitstop, late.big_clear_hitstop_scale)
		if juice.fx != null:
			juice.fx.boom(mid + Vector3.UP * 0.3, r * 0.15, ToonFx.Smoke.STEAM, false)
		_whirl_t = -1.0
		_whirl_mesh.visible = false
		RenderingServer.global_shader_parameter_set(&"vortex", Vector4.ZERO)
	elif u >= 1.0:
		_whirl_mat.set_shader_parameter(&"age", 0.8) # (budget-limited: hold it open)
	return n


## A waterspout: some of the pieces it just took spiral up into the hopper.
func _whirl_spout(delta: float, n: int) -> void:
	_whirl_flight_timer -= delta
	if _whirl_flights_left <= 0 or _whirl_flight_timer > 0.0:
		return
	var gap: float = late.vortex_seconds * 0.8 / float(maxi(late.vortex_flights, 1))
	_whirl_flight_timer = gap
	var send: int = mini(mini(_whirl_flights_left, 3), mini(n, juice.free_flights() - 8))
	for k: int in send:
		var pick: int = (k * 7919 + _rng.randi_range(0, n - 1)) % n
		show_flight(_keys[pick], _types[pick], 0.0, 0.9 + _rng.randf() * 0.4, 2.5 + _rng.randf() * 2.0, late.vortex_spin_turns)
	_whirl_flights_left -= maxi(send, 0)


## Returns how many pieces it took this frame (they come out of the budget).
func _update_laser(delta: float, budget: int) -> int:
	_laser_t += delta
	var charge: float = late.laser_charge_seconds
	var burn: float = late.laser_burn_seconds
	var fade: float = late.laser_fade_seconds
	var t: float = _laser_t
	var at: Vector2 = _laser_job.center
	var r: float = _laser_job.radius
	var power: float = 0.0
	var heat: float = 0.0
	if t < charge:
		# Charging: the target ring shrinks onto the spot, a thin beam flickers.
		var u: float = t / maxf(charge, 0.01)
		_reticle.scale = Vector3.ONE * r * lerpf(RETICLE_START, 1.0, u * u)
		_reticle.rotation.y = u * PI
		power = 0.15 + 0.1 * sin(t * 60.0)
	elif t < charge + burn:
		var u2: float = (t - charge) / maxf(burn, 0.01)
		_laser_job.reach_share = u2
		power = 1.0 + 0.15 * sin(t * 40.0)
		heat = 1.0
		_reticle.scale = Vector3.ONE * r * (1.0 + 0.04 * sin(t * 30.0))
	else:
		_laser_job.reach_share = 1.0
		var u3: float = (t - charge - burn) / maxf(fade, 0.01)
		power = maxf(1.0 - u3, 0.0)
		heat = power
		_reticle.visible = false
	var thick: float = r * late.laser_width_share * (0.2 + 0.8 * minf(power, 1.0))
	_beam.scale = Vector3(thick, late.laser_height, thick)
	_beam_mat.set_shader_parameter(&"power", power)
	RenderingServer.global_shader_parameter_set(&"laser_burn", Vector4(at.x, at.y, r, heat))
	var n: int = 0
	if t >= charge and not _laser_hit:
		_laser_hit = true
		_impact(Vector3(at.x, WaveMath.height_at(at.x, at.y, WaveMath.shader_time), at.y), r)
		AudioBus.play(&"laser_burn")
	if t >= charge and not _laser_job.is_done():
		_types.clear()
		_keys.clear()
		n = _laser_job.step(field, budget, _types, _keys)
		if n > 0:
			haul(_types, Vector3(at.x, 0.0, at.y), &"laser", late.laser_combo_weight)
	# Wait for the actual burn to finish, not just its animation. A dense
	# patch can take longer. Sample the surrounding water only at that point.
	if _echo_share > 0.0 and t >= charge + burn and _laser_job.is_done():
		if _laser_echo == null:
			_laser_echo = LaserEcho.new(field, _laser_job, _echo_share)
			var where := Vector3(at.x, WaveMath.height_at(at.x, at.y, WaveMath.shader_time), at.y)
			juice.pulse_ring(where, _laser_echo.radius, true)
			AudioBus.play(&"magnet_pulse")
		elif not _laser_echo.is_done():
			_types.clear()
			_keys.clear()
			var extra: int = _laser_echo.step(field, delta, juice.feel.magnet_pulse_time, budget - n, _types, _keys)
			if extra > 0:
				haul(_types, Vector3(at.x, 0.0, at.y), &"laser_echo", 0.0)
				n += extra
	if t >= charge + burn + fade:
		if _laser_job.is_done() and (_laser_echo == null or _laser_echo.is_done()):
			_laser_t = -1.0
			_beam.visible = false
			_reticle.visible = false
			RenderingServer.global_shader_parameter_set(&"laser_burn", Vector4.ZERO)
		else:
			_laser_t = charge + burn + fade # budget-limited: keep eating, beam off
			_beam.visible = false
	return n


## The beam hits the sea: flash of foam, a splash ring, smoke, a big shake.
func _impact(where: Vector3, radius: float) -> void:
	juice.splash(where, 3.0)
	# With an echo the two foam rings mark the two actual edges, in order.
	juice.pulse_ring(where, radius if _echo_share > 0.0 else radius * 1.6, true)
	ocean.add_ripple(where, 3.0)
	juice.flavor_popup("ZAP!", where + Vector3.UP * 2.0, Color("7df9ff"), true)
	_shake(late.laser_shake)
	juice.hitstop(late.big_clear_hitstop, late.big_clear_hitstop_scale)
	if juice.fx == null:
		return
	juice.fx.flash(where + Vector3.UP * 0.6, radius * 0.6, Color("e8fdff"))
	juice.fx.event_streaks(where)
	# A ring of scorched smoke and steam rolls out from where the beam hit.
	for i: int in PUFFS:
		var ang: float = TAU * (float(i) + _rng.randf() * 0.5) / float(PUFFS)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var vel: Vector3 = out * _rng.randf_range(2.0, 4.0) + Vector3.UP * _rng.randf_range(1.5, 3.0)
		var kind: int = ToonFx.Smoke.SMOKE if i % 3 == 0 else ToonFx.Smoke.STEAM
		juice.fx.puff(where + out * radius * 0.6 + Vector3.UP * 0.3, vel, kind,
				radius * 0.3 * _rng.randf_range(0.8, 1.2), PUFF_LIFE * _rng.randf_range(0.8, 1.2), 0.6,
				1.5, i % 4 == 0)


## Shakes whichever camera you're looking through (depth charges use it too).
func shake(amount: float) -> void:
	_shake(amount)


func _shake(amount: float) -> void:
	if view.is_active():
		view.kick(amount * 3.0)
	else:
		camera_rig.shake(amount)


# =============================================================================
# Building the effects
# =============================================================================

func _build() -> void:
	# A single wave-following strip, scaled to the current shot.
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.subdivide_width = 18
	strip.subdivide_depth = 96
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = CUTTER_SHADER
	_lane = _add_mesh("ChannelCutter", strip, _lane_mat)
	_lane.extra_cull_margin = 3.0
	# The whirlpool: a big spinning foam disc on the waves.
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	plane.subdivide_width = 40
	plane.subdivide_depth = 40
	_whirl_mat = ShaderMaterial.new()
	_whirl_mat.shader = WHIRLPOOL_SHADER
	_whirl_mat.set_shader_parameter(&"arms", WHIRL_ARMS)
	_whirl_mesh = _add_mesh("GiantWhirlpool", plane, _whirl_mat)
	# The laser beam: an open tube one unit tall (scaled to the sky).
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	_beam = _add_mesh("LaserBeam", tube, _beam_mat)
	_beam.custom_aabb = AABB(Vector3(-1.0, -0.5, -1.0), Vector3(2.0, 1.0, 2.0))
	# The target ring: red and white stripes, four arrows pointing in.
	var kit := MeshKit.new()
	var stripes: int = 24
	for k: int in stripes:
		var a0: float = TAU * float(k) / float(stripes)
		var a1: float = TAU * float(k + 1) / float(stripes)
		var o0 := Vector3(cos(a0), 0.0, sin(a0))
		var o1 := Vector3(cos(a1), 0.0, sin(a1))
		kit.quad(o0 * 0.92, o1 * 0.92, o1, o0, Color("ff3b30") if k % 2 == 0 else Color("ffffff"), Vector3.UP)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		kit.tri(out * 1.1 + side * 0.1, out * 0.8, out * 1.1 - side * 0.1, Color("ff3b30"), Vector3.UP)
	_reticle = _add_mesh("LaserTarget", kit.commit(), ToonMaterials.toon_plain())


func _add_mesh(node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi
