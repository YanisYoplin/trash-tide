class_name Sonar
extends Node3D
## Helpers for the last 1% (Phase 5, spec section 7):
##   Sonar Ping     press R once only a sliver of trash is left (2%): a ring
##                  races out over the sea and drops a blinking buoy on each of
##                  the biggest clumps still floating. A buoy sinks away when
##                  its clump is cleaned up.
##   Echo Salvage   optional: the same ping sends scattered pieces straight
##                  to the Recycler, starting with the sparsest patches.
##                  With Auto Echo, ping once to start and again to stop.
##   Light pillars  once fewer than 1,000 pieces are left, every spot that
##                  still holds trash (one pillar per 1 m cell, so a little
##                  clump doesn't stack into a blinding wall) gets a tall
##                  glowing pillar you can see from far away.
## The mini-map shows the buoys and, after a ping, a gold bearing to the
## closest real piece. It follows the catch until the ocean is clean.
##
## The pillar list is built a few chunks per frame and checked a few times a
## second, so neither ever costs a noticeable frame.

const BEAM_SHADER: Shader = preload("res://shaders/laser_beam.gdshader")
## Chunks scanned per frame while building the pillar list.
const SCAN_CHUNKS_PER_FRAME: int = 48
## How often (per second) the buoys check whether their clump is gone.
const BEACON_CHECKS: float = 2.0
## The ping ring's band (share of its radius) and how long it fades at the end.
const RING_BAND: float = 0.035
const RING_FADE: float = 0.6

var late: LateGameDef
var field: TrashField
var boat: Boat
var juice: Juice
var big_tools: BigTools
## The upgrade is permanent, but repeating starts only with a player's ping.
var repeating: bool = false

# One job per ping. Rank chunks once, but only look up their live pieces
# when there's room in this frame's removal budget.
var _echo_chunks := PackedInt64Array()
var _echo_next: int = 0
var _echo_limit: int = 0
var _echo_taken: int = 0
var _echo_automatic: bool = false
var _echo_keys := PackedInt32Array()
var _echo_types := PackedInt32Array()

var _cooldown: float = 0.0
var _cooldown_duration: float = 0.0
var _was_unlocked: bool = false
# A successful ping starts tracking. Keep the actual slot, not a clump
# centre: a drone may take one piece while leaving its neighbours behind.
var _tracking: bool = false
var _nearest := Vector2i(-1, -1)
var _nearest_timer: float = 0.0
# The ping ring.
var _ring: MeshInstance3D
var _ring_radius: float = -1.0
var _ring_center := Vector3.ZERO
# Buoys: where (x, z), how many pieces (y), and when the ring reaches them.
var _clumps := PackedVector3Array()
var _beacon_on := PackedByteArray()
var _beacon_age := PackedFloat32Array()
var _beacons: MultiMeshInstance3D
var _beams: MultiMeshInstance3D
var _check_timer: float = 0.0
# Light pillars.
var _pillars: MultiMeshInstance3D
## One piece per cell that still holds trash (its slot key: cell x 32 + slot).
var _pillar_keys := PackedInt32Array()
var _scan_pieces := PackedInt32Array()
var _scan_next: int = -1
var _pillar_timer: float = 0.0
var _pillars_live: int = 0


func setup(late_def: LateGameDef, trash_field: TrashField, the_boat: Boat, the_juice: Juice) -> void:
	late = late_def
	field = trash_field
	boat = the_boat
	juice = the_juice
	name = "Sonar"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build()


## The Ocean+ refit adds a share of the ocean, not a share of the old limit.
func _unlock_share() -> float:
	var extra: float = GameState.progress.stat(&"early_sonar", 0.0) if GameState.progress != null else 0.0
	return late.sonar_unlock_share + extra


## True once little enough trash is left for the Sonar to work.
func is_unlocked() -> bool:
	return field.remaining > 0 and float(field.remaining) <= _unlock_share() * float(field.total_trash)


## 0..1: how recharged the Sonar is.
func charge() -> float:
	return 1.0 - clampf(_cooldown / maxf(_cooldown_duration, 0.01), 0.0, 1.0)


## Where the buoys are (x, z) and how big each clump is (y). Only the ones
## the ring has reached and that are still there.
func beacons(out: PackedVector3Array) -> void:
	out.clear()
	for i: int in _clumps.size():
		if _beacon_on[i] == 1:
			out.append(_clumps[i])


## World X/Z of the nearest piece, or no pointer before a ping or after
## collection. Checking one bit is cheap enough even between Sonar updates.
func nearest_piece() -> Vector2:
	if _nearest.x < 0 or not is_unlocked() or not field.is_slot_alive(_nearest.x, _nearest.y):
		return Vector2.INF
	return field.slot_position(_nearest.x, _nearest.y)


func _update_nearest(delta: float) -> void:
	if not _tracking:
		return
	if not is_unlocked():
		# After a chat dump, restore the bearing when the catch can resume.
		_tracking = field.remaining > 0 and (repeating or _echo_limit > 0)
		_nearest = Vector2i(-1, -1)
		_nearest_timer = 0.0
		return
	_nearest_timer -= delta
	if _nearest_timer > 0.0:
		return
	_nearest_timer = 1.0 / late.sonar_updates
	_nearest = field.nearest_piece(Vector2(boat.global_position.x, boat.global_position.z))


## True only if this press sent a ping. Stopping cancels future pings,
## not the catch already on its way or the time left to recharge.
func ping() -> bool:
	# A standalone map can be pinged without a voyage. During a voyage,
	# menus own the controls, even when the simulation keeps running.
	if GameState.progress != null and not GameState.is_playing():
		return false
	var top: Vector3 = boat.global_position + Vector3.UP * 2.0
	if repeating:
		repeating = false
		EventBus.toast_requested.emit(InputDefaults.words("Auto Echo off. Press {key:sonar_ping} when ready to restart."), &"info")
		return false
	if not is_unlocked():
		var reason: String = "Ocean clean!" if field.remaining == 0 else "Sonar wakes up at %s%% clean." % _unlock_text()
		juice.popup(reason, top, Juice.POPUP_WARN_COLOR, false, true)
		return false
	if _cooldown > 0.0 or _echo_limit > 0:
		var wait_text: String = "Sonar recharging..." if _cooldown > 0.0 else "Echo Salvage still collecting..."
		juice.popup(wait_text, top, Juice.POPUP_WARN_COLOR, false, true)
		return false
	_send_ping(false)
	return true


func _send_ping(automatic: bool) -> void:
	# Take the upgrades once per ping. Buying more in the live shop won't
	# shift a moving charge bar or change a half-finished haul.
	_echo_automatic = automatic
	_start_echo()
	repeating = _echo_limit > 0 and GameState.progress.stat(&"auto_echo", 0.0) > 0.0
	_cooldown_duration = late.sonar_cooldown
	if _echo_limit > 0:
		_cooldown_duration *= GameState.progress.stat(&"echo_cooldown", 1.0)
	_cooldown = _cooldown_duration
	_was_unlocked = true
	_tracking = true
	_nearest_timer = 0.0
	_update_nearest(0.0)
	_clumps = field.clumps(late.sonar_max_beacons, late.sonar_min_clump)
	_beacon_on.resize(_clumps.size())
	_beacon_on.fill(0)
	_beacon_age.resize(_clumps.size())
	_beacon_age.fill(-1.0)
	_ring_center = boat.global_position
	_ring_radius = 0.0
	_ring.visible = true
	juice.pulse_ring(_ring_center, 12.0, true)
	# A second ping can have fewer targets. Hide any leftover buoy models.
	_beacons.multimesh.visible_instance_count = _clumps.size()
	_beams.multimesh.visible_instance_count = _clumps.size()
	if _echo_limit == 0 and not automatic:
		var top: Vector3 = boat.global_position + Vector3.UP * 2.0
		var count_text: String = "1 clump" if _clumps.size() == 1 else "%d clumps" % _clumps.size()
		juice.popup("PING! %s!\nGold arrow: nearest piece." % count_text, top, Color("7df9ff"), true)
	EventBus.sonar_pinged.emit(_clumps.size())


func _unlock_text() -> String:
	return "%d" % roundi(100.0 - _unlock_share() * 100.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sonar_ping") and GameState.is_playing():
		ping()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if late == null:
		return
	if GameState.simulation_running():
		_cooldown = maxf(_cooldown - delta, 0.0)
		var unlocked: bool = is_unlocked()
		# A chat dump can temporarily put us outside Sonar range. Keep the
		# player's choice, but don't ping or collect again until it's unlocked.
		if repeating and unlocked and _cooldown == 0.0 and _echo_limit == 0:
			_send_ping(true)
		if _echo_limit > 0 and (unlocked or field.remaining == 0):
			_step_echo()
			unlocked = is_unlocked()
		if unlocked and not _was_unlocked and not repeating:
			juice.popup(InputDefaults.words("SONAR READY! Press {key:sonar_ping}."), boat.global_position + Vector3.UP * 2.5, Color("7df9ff"), true)
		_was_unlocked = unlocked
		_update_nearest(delta)
	if field.remaining == 0:
		repeating = false
	_update_ring(delta)
	_update_beacons(delta)
	_update_pillars(delta)


# =============================================================================
# Echo Salvage
# =============================================================================

func _start_echo() -> void:
	if big_tools == null or GameState.progress == null:
		return
	_echo_limit = roundi(GameState.progress.stat(&"echo_salvage", 0.0))
	if _echo_limit <= 0:
		return
	# Extra capacity is flat, not doubled again by Echo Array.
	_echo_limit += roundi(GameState.progress.stat(&"echo_limit", 0.0))
	_echo_taken = 0
	_echo_next = 0
	_echo_chunks.clear()
	# Sort by piece count, with the chunk number in the low half. Unlike the
	# buoys, this covers the whole ocean and visits the smallest patches first.
	for chunk: int in field.chunk_counts.size():
		var pieces: int = field.chunk_counts[chunk]
		if pieces > 0:
			_echo_chunks.append((pieces << 32) | chunk)
	_echo_chunks.sort()


func _step_echo() -> void:
	# Earlier tools may already have spent some of the renderer's budget.
	var budget: int = mini(_echo_limit - _echo_taken, late.pieces_per_frame - field.pending_removed.size())
	_echo_keys.clear()
	var stop: int = mini(_echo_next + SCAN_CHUNKS_PER_FRAME, _echo_chunks.size())
	while _echo_next < stop and _echo_keys.size() < budget and field.remaining > 0:
		var chunk: int = _echo_chunks[_echo_next] & TrashField.MASK32
		var before: int = _echo_keys.size()
		field.list_chunk_pieces(chunk, _echo_keys, budget)
		if _echo_keys.size() - before < field.chunk_counts[chunk]:
			break # Finish this patch next frame.
		_echo_next += 1
	_echo_types.clear()
	for key: int in _echo_keys:
		var ty: int = field.remove_piece(field.cell_index_of_key(key), key % TrashField.SLOTS)
		if ty >= 0: # Only the tool that actually took the piece gets paid.
			_echo_types.append(ty)
	if not _echo_types.is_empty():
		_echo_taken += _echo_types.size()
		big_tools.haul(_echo_types, _ring_center, &"echo_salvage", 0.0)
		_check_timer = 0.0
		_pillar_timer = 0.0
	if _echo_taken >= _echo_limit or _echo_next >= _echo_chunks.size() or field.remaining == 0:
		_echo_limit = 0
		_nearest_timer = 0.0
		if _echo_taken > 0 and not _echo_automatic:
			var amount: String = "1 piece" if _echo_taken == 1 else "%d pieces" % _echo_taken
			var hint: String = " Gold arrow: nearest piece." if is_unlocked() else ""
			if repeating and field.remaining > 0:
				hint = InputDefaults.words(" Press {key:sonar_ping} to stop Auto Echo.")
			EventBus.toast_requested.emit("Echo Salvage sent %s to the Recycler.%s" % [amount, hint], &"good")


# =============================================================================
# The ping ring and the buoys
# =============================================================================

func _update_ring(delta: float) -> void:
	if _ring_radius < 0.0:
		return
	_ring_radius += late.sonar_ring_speed * delta
	var r: float = _ring_radius
	if r >= late.sonar_range + late.sonar_ring_speed * RING_FADE:
		_ring_radius = -1.0
		_ring.visible = false
	else:
		var fade: float = 1.0 - clampf((r - late.sonar_range) / (late.sonar_ring_speed * RING_FADE), 0.0, 1.0)
		_ring.global_position = Vector3(_ring_center.x, 0.25, _ring_center.z)
		_ring.scale = Vector3(r * fade + 0.001, 1.0, r * fade + 0.001)
	# Buoys pop up as the ring passes over them.
	for i: int in _clumps.size():
		if _beacon_age[i] >= 0.0:
			continue
		var c: Vector3 = _clumps[i]
		if Vector2(c.x - _ring_center.x, c.z - _ring_center.z).length() <= r:
			_beacon_age[i] = 0.0
			if _clump_alive(c): # Echo Salvage or a drone may have beaten the ring here.
				_beacon_on[i] = 1
				AudioBus.play_at(&"beacon_blip", c)


func _update_beacons(delta: float) -> void:
	if _clumps.is_empty():
		return
	_check_timer -= delta
	var check: bool = _check_timer <= 0.0
	if check:
		_check_timer = 1.0 / BEACON_CHECKS
	var mm: MultiMesh = _beacons.multimesh
	var beams: MultiMesh = _beams.multimesh
	var t: float = WaveMath.shader_time
	var any: bool = false
	for i: int in _clumps.size():
		var c: Vector3 = _clumps[i]
		if _beacon_on[i] == 1 and check and not _clump_alive(c):
			_beacon_on[i] = 0
			juice.splash(Vector3(c.x, 0.0, c.z), 1.2)
		if _beacon_on[i] == 0:
			mm.set_instance_transform(i, Juice.ZERO_XFORM)
			beams.set_instance_transform(i, Juice.ZERO_XFORM)
			continue
		any = true
		_beacon_age[i] += delta
		# Pops up out of the water with a bounce, then bobs.
		var pop: float = minf(_beacon_age[i] * 3.0, 1.0)
		var s: float = (1.0 + sin(pop * PI) * 0.35) * pop
		var d: Vector3 = WaveMath.displacement(c.x, c.z, t)
		var pos := Vector3(c.x + d.x, d.y, c.z + d.z)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s * 1.6), pos))
		var blink: float = 0.6 + 0.4 * sin(float(i) * 1.3 + t * 5.0)
		var h: float = late.beacon_height * pop
		beams.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.18 * blink, h, 0.18 * blink)),
				pos + Vector3.UP * (2.2 + h * 0.5)))
	if not any and _ring_radius < 0.0:
		_clumps.clear()


## True while the clump's chunk (16 x 16 m) still holds trash.
func _clump_alive(c: Vector3) -> bool:
	var cell: Vector2i = field.world_to_cell(c.x, c.z)
	if not field.in_bounds(cell):
		return false
	return field.chunk_counts[field.chunk_of_index(field.index_of(cell))] > 0


# =============================================================================
# Light pillars
# =============================================================================

func _update_pillars(delta: float) -> void:
	var wants: bool = field.remaining > 0 and field.remaining <= late.pillar_threshold
	if not wants:
		if _pillars.visible or _scan_next >= 0:
			_pillars.visible = false
			_pillar_keys.clear()
			_scan_next = -1
		return
	if _scan_next < 0 and _pillar_keys.is_empty():
		_scan_next = 0 # start listing what's left, a few chunks per frame
	if _scan_next >= 0:
		var chunks: int = field.chunk_counts.size()
		var stop: int = mini(_scan_next + SCAN_CHUNKS_PER_FRAME, chunks)
		for c: int in range(_scan_next, stop):
			_scan_pieces.clear()
			field.list_chunk_pieces(c, _scan_pieces, late.pillar_threshold)
			# The list comes cell by cell: keep the first piece of each cell.
			var last_cell: int = -1
			for key: int in _scan_pieces:
				@warning_ignore("integer_division")
				var cell: int = key / TrashField.SLOTS
				if cell != last_cell and _pillar_keys.size() < late.pillar_threshold:
					_pillar_keys.append(key)
				last_cell = cell
		_scan_next = stop if stop < chunks else -1
		if _scan_next < 0:
			_show_pillars()
		return
	_pillar_timer -= delta
	if _pillar_timer > 0.0:
		return
	_pillar_timer = 1.0 / maxf(late.pillar_updates, 0.5)
	# Hide the pillars of spots that are clean now.
	var mm: MultiMesh = _pillars.multimesh
	var live: int = 0
	for k: int in _pillar_keys.size():
		var key: int = _pillar_keys[k]
		if key < 0:
			continue
		@warning_ignore("integer_division")
		var cell: int = key / TrashField.SLOTS
		if field.count[cell] > 0:
			live += 1
		else:
			_pillar_keys[k] = -1
			mm.set_instance_transform(k, Juice.ZERO_XFORM)
	_pillars_live = live


func _show_pillars() -> void:
	var mm: MultiMesh = _pillars.multimesh
	var n: int = mini(_pillar_keys.size(), mm.instance_count)
	mm.visible_instance_count = n
	for k: int in n:
		var key: int = _pillar_keys[k]
		@warning_ignore("integer_division")
		var cell: int = key / TrashField.SLOTS
		var p: Vector2 = field.slot_position(cell, key % TrashField.SLOTS)
		var h: float = late.pillar_height
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(late.pillar_width, h, late.pillar_width)),
				Vector3(p.x, h * 0.5, p.y)))
	_pillars_live = n
	_pillars.visible = true
	juice.popup("Every last piece is glowing!", boat.global_position + Vector3.UP * 2.5, Color("ffe14d"), true)


## How many light pillars are standing (tests, F1).
func pillar_count() -> int:
	return _pillars_live if _pillars.visible else 0


# =============================================================================
# Building
# =============================================================================

func _build() -> void:
	# The ping ring: a flat band of cyan and white dashes (unit radius).
	var kit := MeshKit.new()
	var dashes: int = 96
	for k: int in dashes:
		var a0: float = TAU * float(k) / float(dashes)
		var a1: float = TAU * float(k + 1) / float(dashes)
		var o0 := Vector3(cos(a0), 0.0, sin(a0))
		var o1 := Vector3(cos(a1), 0.0, sin(a1))
		kit.quad(o0 * (1.0 - RING_BAND), o1 * (1.0 - RING_BAND), o1, o0,
				Color("7df9ff") if k % 2 == 0 else Color("ffffff"), Vector3.UP)
	_ring = MeshInstance3D.new()
	_ring.name = "PingRing"
	_ring.mesh = kit.commit()
	_ring.material_override = ToonMaterials.toon_plain()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.custom_aabb = AABB(Vector3(-1.0, -1.0, -1.0), Vector3(2.0, 2.0, 2.0))
	_ring.visible = false
	add_child(_ring)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 10
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	var beacon_mat: ShaderMaterial = ToonMaterials.toon_outlined()
	_beacons = _multi("Beacons", LateGameModels.beacon(), beacon_mat, late.sonar_max_beacons)
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = BEAM_SHADER
	beam_mat.set_shader_parameter(&"edge_color", Color("ff6a4a"))
	beam_mat.set_shader_parameter(&"rim_color", Color("ffd23f"))
	beam_mat.set_shader_parameter(&"glow", 1.6)
	beam_mat.set_shader_parameter(&"ring_speed", -1.2)
	beam_mat.set_shader_parameter(&"min_radius_per_meter", late.beam_min_radius_per_meter)
	_beams = _multi("BeaconBeams", tube, beam_mat, late.sonar_max_beacons)
	var pillar_mat := ShaderMaterial.new()
	pillar_mat.shader = BEAM_SHADER
	pillar_mat.set_shader_parameter(&"edge_color", Color("ffe14d"))
	pillar_mat.set_shader_parameter(&"rim_color", Color("ff9d2b"))
	pillar_mat.set_shader_parameter(&"glow", 1.3)
	pillar_mat.set_shader_parameter(&"ring_speed", -0.6)
	pillar_mat.set_shader_parameter(&"rings", 8.0)
	pillar_mat.set_shader_parameter(&"min_radius_per_meter", late.beam_min_radius_per_meter)
	_pillars = _multi("LightPillars", tube, pillar_mat, late.pillar_threshold)
	_pillars.visible = false


func _multi(node_name: String, mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	for k: int in n:
		mm.set_instance_transform(k, Juice.ZERO_XFORM)
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 400.0, 2e5))
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
