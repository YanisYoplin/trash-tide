class_name Boat
extends Node3D
## The player's boat: it floats, it sails, and it only goes where the water
## is clean (spec section 9).
##
## FLOATING: every physics tick (60 a second) it samples the water height under
## its bow, stern and both sides (WaveMath, the same math the ocean shader
## uses) and springs toward that height and tilt. On top of that it leans into
## turns and lifts its bow when it speeds up.
##
## SAILING: W/S (or the arrow keys) set the sail: ahead, brake, back up.
## A/D steer. The boat speeds up and slows down smoothly, turns with a little
## inertia and drifts a touch in turns. The wind changes its top speed a bit:
## fastest with the wind from the side, slowest straight into it.
##
## TRASH IS A WALL: before every move, the hull's footprint (see HullShape) is
## checked against the trash grid. If any point of the waterline would land on
## a cell with trash, the move is refused: the boat slides along the "shore"
## if it can, otherwise it stops with a BUMP (EventBus.boat_bumped -> splash,
## jolt, trash wobble). No physics engine: just a few grid lookups per tick.
##
## THE RIG: the boom and sail swing out to the downwind side (and flap when you
## point into the wind), the pennant points downwind, and the tiller turns as
## you steer. Physics interpolation smooths everything to any frame rate.

## The boat never moves more than this per collision check (m), so even at
## high time speeds (cheats) it can't skip over a thin wall of trash.
const MAX_STEP: float = 0.2
## The four grid axes and their diagonals, relative to the boat.
const SHOVE_DIRECTIONS: int = 8

@export var boat_def: BoatDef

## Compass heading in radians (0 = bow toward -Z, positive = turned left).
var heading: float = 0.0
## The trash grid. Without one (tests), the whole sea is open water.
var field: TrashField
## The wind (sail trim, pennant, top speed). Without one: calm, full speed.
var wind: Wind
## Read W/A/S/D every tick. Dev tools and tests switch this off and set
## `throttle` and `steer` themselves.
var read_input: bool = true
# F2 and F3 use the same stick as the helm and deck. The sea stays live.
var panel_open: bool = false
## True while you hold the tiller (the keys steer). When you walk away
## (DeckWalker), the Autopilot steers if you own it, or the boat lets go of
## the sail and coasts to a stop.
var at_helm: bool = true:
	set(value):
		if value == at_helm:
			return
		at_helm = value
		if not value and autopilot != null:
			autopilot.engage(cruise_throttle(), heading)
## Steers while you're away from the tiller (null or level 0 = nobody does).
var autopilot: Autopilot
## Sail: -1 = back up, 0 = let go, 1 = full ahead.
var throttle: float = 0.0
## Tiller: -1 = turn left, 1 = turn right.
var steer: float = 0.0
## Speed and direction on the sea (m/s, world X/Z).
var velocity := Vector2.ZERO
## How fast the boat is turning (radians per second, positive = left).
var turn_rate: float = 0.0
## 0..1: how hard the sail is flapping (1 = pointing straight into the wind).
var sail_luff: float = 0.0
## Bumps so far (dev tools and tests count them).
var bumps: int = 0

## Holds the model parts, so the "NEW BOAT!" show can make the whole boat bounce.
var _model_root: Node3D
var _parts: BoatModels.Parts
var _hull: MeshInstance3D
var _boom: MeshInstance3D
var _pennant: MeshInstance3D
var _rudder: MeshInstance3D
var _spinners: Array[MeshInstance3D] = []
## The other wing sails on the big ships (they turn with the boom).
var _extra_booms: Array[MeshInstance3D] = []
var _spin_angle: float = 0.0
var _footprint := PackedVector2Array()

var _heave: float = 0.0
var _heave_vel: float = 0.0
var _pitch: float = 0.0
var _pitch_vel: float = 0.0
var _roll: float = 0.0
var _roll_vel: float = 0.0

var _forward_speed: float = 0.0
## Ploughing (Phase 5.5): pieces we may still shove this moment, and how long
## we stay slowed down after shoving some.
var _plough_budget: float = 0.0
var _plough_time: float = 0.0
## True while trash we CAN shove is waiting for the push to recharge.
var _plough_waiting: bool = false
## Pieces shoved aside so far (the F1 overlay and the tests read it).
var ploughed: int = 0
var _accel: float = 0.0
var _touch := Vector3.ZERO
var _boom_angle: float = 0.0
var _boom_vel: float = 0.0
var _boom_side: float = 1.0
var _pennant_angle: float = 0.0
var _rudder_angle: float = 0.0
var _speed_multiplier: float = 1.0
# Skill tree effects (Phase 4).
var _turn_multiplier: float = 1.0
var _hull_scale: float = 1.0
var _wind_assist: float = 0.0
var _boost: float = 1.0
var _boost_left: float = 0.0
var _boost_punch: float = 1.0


func _ready() -> void:
	add_to_group(&"player_boat")
	if boat_def == null:
		boat_def = BoatDef.new()
	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)
	_build_model()
	# Start already sitting on the water (no spring "drop" on frame one).
	_heave = WaveMath.height_at(global_position.x, global_position.z, WaveMath.sim_time) + boat_def.waterline_offset
	_apply_transform()
	reset_physics_interpolation()
	EventBus.boat_changed.emit(boat_def)


## Swaps in a different boat (a shop purchase): new model, new hull outline,
## new speeds. The boat keeps its place, heading and speed.
## Top of the mast in boat space (the masthead lantern hangs here).
func mast_top() -> Vector3:
	return _parts.pennant_pivot if _parts != null else Vector3.UP * 3.0


func change_def(next: BoatDef) -> void:
	boat_def = next
	for mi: MeshInstance3D in [_hull, _boom, _pennant, _rudder]:
		_model_root.remove_child(mi)
		mi.queue_free()
	for mi: MeshInstance3D in _spinners + _extra_booms:
		_model_root.remove_child(mi)
		mi.queue_free()
	_spinners.clear()
	_extra_booms.clear()
	_build_model()
	_heave = WaveMath.height_at(global_position.x, global_position.z, WaveMath.sim_time) + boat_def.waterline_offset
	_apply_transform()
	settle_rig()
	EventBus.boat_changed.emit(boat_def)


## Squashes/stretches the boat model (1 = normal). Only the looks change.
func set_model_scale(s: Vector3) -> void:
	_model_root.scale = s


## How much faster than its own top speed the boat sails (Bigger Sails).
func set_speed_multiplier(m: float) -> void:
	_speed_multiplier = maxf(m, 0.01)


## How much quicker the boat turns (Quick Rudder on the sea chart).
func set_turn_multiplier(m: float) -> void:
	_turn_multiplier = maxf(m, 0.01)


## How big the hull counts as when it squeezes between trash (Narrow Keel:
## 0.92 = 8% slimmer). The boat you see stays the same size.
func set_hull_scale(m: float) -> void:
	if is_equal_approx(m, _hull_scale):
		return
	_hull_scale = clampf(m, 0.2, 1.0)
	_footprint = HullShape.footprint(boat_def, _hull_scale)


## Trade Winds: 1 = the wind never slows you down, whichever way you point.
func set_wind_assist(share: float) -> void:
	_wind_assist = clampf(share, 0.0, 1.0)


## Nitro Gust: shoves the boat ahead at `multiplier` x top speed for `seconds`,
## picking up speed `punch` times quicker than normal.
func boost(multiplier: float, seconds: float, punch: float) -> void:
	_boost = maxf(multiplier, 1.0)
	_boost_punch = maxf(punch, 1.0)
	_boost_left = seconds


## True while a Nitro Gust is pushing.
func is_boosting() -> bool:
	return _boost_left > 0.0


func _build_model() -> void:
	_parts = BoatModels.build(boat_def.model_builder)
	var mat: ShaderMaterial = ToonMaterials.toon_outlined()
	_hull = _part("Model", _parts.hull, Vector3.ZERO, mat)
	_boom = _part("Boom", _parts.boom, _parts.boom_pivot, mat)
	_pennant = _part("Pennant", _parts.pennant, _parts.pennant_pivot, mat)
	_rudder = _part("Rudder", _parts.rudder, _parts.rudder_pivot, mat)
	for k: int in _parts.spinners.size():
		_spinners.append(_part("Spinner%d" % k, _parts.spinners[k], _parts.spinner_pivots[k], mat))
	for k: int in _parts.extra_booms.size():
		_extra_booms.append(_part("Wing%d" % (k + 2), _parts.extra_booms[k], _parts.extra_boom_pivots[k], mat))
	_footprint = HullShape.footprint(boat_def, _hull_scale)
	RenderingServer.global_shader_parameter_set(&"boat_hull",
			Vector4(boat_def.waterline_half_width, boat_def.waterline_half_length,
				boat_def.waterline_bow_pinch, boat_def.waterline_center_offset))


## Where the tiller's knob is right now (boat space): the Deckhand holds it.
func tiller_handle() -> Vector3:
	return _model_root.transform * (_rudder.transform * _parts.tiller_handle)


## The hull outline used for trash checks (boat space X/Z).
func footprint() -> PackedVector2Array:
	return _footprint


func _part(node_name: String, mesh: ArrayMesh, pivot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pivot
	_model_root.add_child(mi)
	return mi


## Puts the boat somewhere (dev tools, cheats), stopped, facing `new_heading`.
func place(x: float, z: float, new_heading: float) -> void:
	heading = wrapf(new_heading, -PI, PI)
	velocity = Vector2.ZERO
	turn_rate = 0.0
	_forward_speed = 0.0
	_accel = 0.0
	_boost_left = 0.0
	global_position = Vector3(x, global_position.y, z)
	_heave = WaveMath.height_at(x, z, WaveMath.sim_time) + boat_def.waterline_offset
	_apply_transform()
	settle_rig()


## Speed along the bow (m/s, negative = backing up).
func forward_speed() -> float:
	return _forward_speed


## The sail setting that keeps the speed you have right now (Cruise
## Control holds it when you let go of the tiller: the boat neither speeds
## up nor slows down).
func cruise_throttle() -> float:
	if _forward_speed < 0.0:
		return clampf(_forward_speed / maxf(boat_def.reverse_speed, 0.01), -1.0, 0.0)
	var top: float = boat_def.max_speed * _speed_multiplier * _wind_push()
	return clampf(_forward_speed / maxf(top, 0.01), 0.0, 1.0)


## How much the wind helps (1 = full speed) on the current heading.
func _wind_push() -> float:
	var push: float = wind.speed_factor(heading, WaveMath.sim_time) if wind != null else 1.0
	return lerpf(push, maxf(push, 1.0), _wind_assist) # Trade Winds: no slow directions


## A knock from outside (bumping into trash): the boat rocks away from where
## it was hit. `amount` = how hard (radians per second of tilt).
func jolt(where: Vector3, amount: float) -> void:
	var rel := Vector2(where.x - global_position.x, where.z - global_position.z)
	if rel.length_squared() < 1e-6:
		return
	rel = rel.normalized()
	var c: float = cos(heading)
	var s: float = sin(heading)
	var across: float = c * rel.x - s * rel.y # + = hit on the right side
	var along: float = s * rel.x + c * rel.y # - = hit at the bow
	_pitch_vel += -along * amount
	_roll_vel += across * amount


## True if the whole hull fits on open water at this spot and heading.
func fits(x: float, z: float, at_heading: float) -> bool:
	return _blocked_points(x, z, at_heading) == 0


## The shop leaves the sea running. A real pause still stops travel even
## though the boat keeps bobbing with the waves behind the settings menu.
func sailing_ok() -> bool:
	return GameState.simulation_running() and not get_tree().paused


func _physics_process(delta: float) -> void:
	if sailing_ok():
		var steps: int = clampi(ceili(velocity.length() * delta / MAX_STEP), 1, 16)
		for _i: int in steps:
			_sail(delta / float(steps))
	else:
		throttle = 0.0
		steer = 0.0
	_float(delta)
	_apply_transform()
	_update_rig(delta)


func _process(delta: float) -> void:
	# Radar, wind turbines, the uplink dish: they just keep turning.
	if not _spinners.is_empty():
		_spin_angle = fposmod(_spin_angle + delta, 1000.0)
		for k: int in _spinners.size():
			_spinners[k].basis = Basis(_parts.spinner_axes[k], TAU * _parts.spinner_speeds[k] * _spin_angle)
	# Tell the shaders where the hull is (foam ring, reach line, wake, trash
	# rocking by), using the same smoothed transform that is drawn this frame.
	var gt: Transform3D = get_global_transform_interpolated()
	RenderingServer.global_shader_parameter_set(&"boat_pose",
			Vector4(gt.origin.x, gt.origin.z, LookMath.heading_of(gt.basis), 1.0))
	RenderingServer.global_shader_parameter_set(&"boat_motion",
			Vector4(velocity.x, velocity.y, _forward_speed / maxf(boat_def.max_speed * _speed_multiplier, 0.01), 0.0))
	RenderingServer.global_shader_parameter_set(&"sail_state", Vector4(sail_luff, 0.0, 0.0, 0.0))


# =============================================================================
# Sailing
# =============================================================================

## One tick of sailing (`delta` seconds). Tests call it directly.
func sail_step(delta: float) -> void:
	_sail(delta)


func _sail(delta: float) -> void:
	var d: BoatDef = boat_def
	if read_input:
		if at_helm:
			# In the shop the keys and sticks belong to the menu. Coast if
			# we're at the tiller; an engaged Autopilot keeps steering below.
			var manual: bool = GameState.is_playing() and not panel_open
			throttle = Input.get_axis(&"sail_back", &"sail_forward") if manual else 0.0
			steer = Input.get_axis(&"sail_left", &"sail_right") if manual else 0.0
		else:
			var cmd: Vector2 = Vector2.ZERO
			if autopilot != null:
				cmd = autopilot.command(global_position, heading, boat_def, delta, _forward_speed)
			throttle = cmd.x
			steer = cmd.y
	var fwd := Vector2(-sin(heading), -cos(heading))
	var right := Vector2(cos(heading), -sin(heading))
	var vf: float = velocity.dot(fwd)
	var vr: float = velocity.dot(right)

	# 1. The sail sets the speed along the hull.
	var push: float = _wind_push()
	var top: float = d.max_speed * _speed_multiplier * push
	# Shoving trash aside slows you down.
	var ploughing: float = clampf(_plough_time / maxf(d.plough_slow_seconds, 0.01), 0.0, 1.0)
	_plough_time = maxf(_plough_time - delta, 0.0)
	top *= lerpf(1.0, d.plough_speed_keep, ploughing)
	var goal: float = 0.0
	var rate: float = d.coast_drag
	if _boost_left > 0.0:
		# Nitro Gust: the wind shoves you ahead, whatever the tiller says.
		_boost_left -= delta
		goal = d.max_speed * _speed_multiplier * maxf(push, 1.0) * _boost
		rate = d.acceleration * _boost_punch if vf < goal else d.coast_drag
	elif throttle > 0.01:
		goal = throttle * top
		rate = d.acceleration if vf < goal else (d.brake if ploughing > 0.0 else d.coast_drag)
	elif throttle < -0.01:
		goal = throttle * d.reverse_speed * lerpf(1.0, d.plough_speed_keep, ploughing)
		rate = d.brake if vf > 0.0 else d.acceleration
	var before: float = vf
	vf = move_toward(vf, goal, rate * delta)
	_accel = (vf - before) / maxf(delta, 1e-4)
	# 2. The keel stops the boat from sliding sideways (a little drift is fun).
	vr *= exp(-d.keel_grip * delta)
	velocity = fwd * vf + right * vr
	_forward_speed = vf

	# 3. The tiller turns the boat: slowly on the spot, fully once moving.
	var moving: float = clampf(absf(vf) / d.turn_full_speed, 0.0, 1.0)
	var max_turn: float = deg_to_rad(lerpf(d.turn_rate_still_deg, d.turn_rate_deg, moving)) * _turn_multiplier
	turn_rate = lerpf(turn_rate, -steer * max_turn, 1.0 - exp(-d.turn_response * delta))
	var x: float = global_position.x
	var z: float = global_position.z
	# Normally 0. If trash ever ends up under the hull, any move that doesn't
	# make it worse is allowed, so the boat can never get stuck for good.
	var stuck: int = _blocked_points(x, z, heading)
	var seeking: bool = read_input and not at_helm and autopilot != null and autopilot.level == 2
	var sweeping: bool = seeking and autopilot.sweep_reach > 0.0
	var plough_delta: float = delta
	if absf(turn_rate) > 1e-5:
		var new_heading: float = wrapf(heading + turn_rate * delta, -PI, PI)
		if _blocked_points(x, z, new_heading) <= stuck:
			heading = new_heading
		elif seeking:
			# A long hull can't spin around its centre against the chart
			# border. Pivot about the point touching it instead. The new
			# position must still pass the ordinary trash collision check.
			var lever: float = d.waterline_half_length + absf(d.waterline_center_offset)
			var pivot: Vector2 = _edge_correction(x, z, new_heading).limit_length(lever * absf(turn_rate * delta))
			# In a narrow swept lane the stern can catch on pieces outside
			# the V. Shove them aside with the same budget as forward travel.
			var turned_pieces: int = 0
			if sweeping:
				turned_pieces = _plough(x + pivot.x, z + pivot.y, delta, new_heading, true)
				plough_delta = 0.0
				if turned_pieces > 0:
					_note_plough(global_position, turned_pieces)
			if (pivot != Vector2.ZERO or turned_pieces > 0) and fits(x + pivot.x, z + pivot.y, new_heading):
				x += pivot.x
				z += pivot.y
				global_position = Vector3(x, global_position.y, z)
				heading = new_heading
				stuck = 0
			else:
				turn_rate = 0.0
		else:
			# The hull swings into trash beside it: shove that aside, just
			# like sailing ahead does. Only a pile too thick for this boat
			# (or no room to put it) stops the turn.
			var swung: int = _plough(x, z, plough_delta, new_heading)
			plough_delta = 0.0
			if swung > 0:
				_note_plough(global_position, swung)
			if _blocked_points(x, z, new_heading) <= stuck:
				heading = new_heading
			elif not _plough_waiting:
				turn_rate = 0.0

	# 4. Move, if the hull fits there. Otherwise slide along the trash, or bump.
	var step: Vector2 = velocity * delta
	if step.length_squared() < 1e-12:
		return
	# Sailing into trash, ahead or backing up: shove it out of the way first
	# (if we can).
	_plough_waiting = false
	var bow := Vector2.ZERO
	var moved: int = 0
	var backing: bool = _forward_speed < 0.0
	if _forward_speed != 0.0:
		bow = Vector2(-sin(heading), -cos(heading)) * d.plough_lookahead * signf(_forward_speed)
		moved = _plough(x + step.x + bow.x, z + step.y + bow.y, plough_delta, heading, sweeping, backing)
	var blocked: int = _blocked_points(x + step.x, z + step.y, heading)
	# That probe can miss a piece pressed against the side. Use the same
	# tick's remaining allowance, checking again only if something moved.
	if blocked > (0 if sweeping else stuck) and _forward_speed != 0.0:
		var side_moved: int = _plough(x + step.x, z + step.y, 0.0, heading, sweeping, backing)
		if side_moved > 0:
			moved += side_moved
			blocked = _blocked_points(x + step.x, z + step.y, heading)
	if moved > 0:
		_note_plough(Vector3(x, 0.0, z) + Vector3(bow.x, 0.0, bow.y) * 4.0, moved)
	if blocked <= stuck:
		global_position = Vector3(x + step.x, global_position.y, z + step.y)
		return
	if seeking:
		# Sail along the boundary instead of bouncing into it repeatedly
		# when approaching a final piece lying right against the line.
		var correction: Vector2 = _edge_correction(x + step.x, z + step.y, heading)
		if correction != Vector2.ZERO:
			var glide: Vector2 = step + correction
			if glide.length() <= step.length() and fits(x + glide.x, z + glide.y, heading):
				global_position = Vector3(x + glide.x, global_position.y, z + glide.y)
				velocity = glide / delta
				_forward_speed = velocity.dot(fwd)
				return
	var normal: Vector2 = _contact(x + step.x, z + step.y, heading)
	var slide: Vector2 = step - normal * step.dot(normal)
	if slide.length_squared() > 1e-12 and _blocked_points(x + slide.x, z + slide.y, heading) <= stuck:
		global_position = Vector3(x + slide.x, global_position.y, z + slide.y)
	var into: float = velocity.dot(normal) # negative = pushing into the trash
	if into < 0.0 and (_plough_waiting or sweeping):
		# Leaning on trash we're about to shove or sweep: no bounce or bonk.
		velocity -= normal * into
		_forward_speed = velocity.dot(Vector2(-sin(heading), -cos(heading)))
	elif into < 0.0:
		velocity -= normal * into * (1.0 + d.bump_bounce)
		_forward_speed = velocity.dot(Vector2(-sin(heading), -cos(heading)))
		if -into >= d.bump_min_speed:
			bumps += 1
			EventBus.boat_bumped.emit(_touch, clampf(-into / maxf(d.max_speed, 0.01), 0.0, 1.0))


func _note_plough(at: Vector3, moved: int) -> void:
	_plough_time = boat_def.plough_slow_seconds
	ploughed += moved
	EventBus.boat_ploughed.emit(at, moved)


## Ploughing: every trash cell under the hull at (x, z) that's thin enough
## for this boat gets shoved out to the side it's on (and a little back,
## like a bow wave). Limited to plough_rate pieces a second. Returns how many
## pieces moved. `backing` = the boat is reversing, so "ahead" is behind the
## stern. (Trash Seeker with booms keeps its own rule: its V is at the bow.)
func _plough(x: float, z: float, delta: float, angle: float = heading, sweeping: bool = false,
		backing: bool = false) -> int:
	var d: BoatDef = boat_def
	if field == null or d.plough_max_cell <= 0 or d.plough_rate <= 0.0:
		return 0
	# The budget refills every tick, and saves up for a moment at most.
	_plough_budget = minf(_plough_budget + d.plough_rate * delta,
			maxf(d.plough_rate * delta * 4.0, float(d.plough_max_cell)))
	var c: float = cos(angle)
	var s: float = sin(angle)
	var bow := Vector2(-s, -c)
	var right := Vector2(c, -s)
	if backing and not sweeping:
		bow = -bow
	# Keep out of the hull AND the lane ahead of it (a hull length on), so
	# the trash never lands where the boat is about to go.
	var body: Vector4 = HullShape.hull_segment(d, Vector3(x, 0.0, z), angle)
	var ahead: Vector2 = bow * d.waterline_half_length
	var hull := Vector4(body.x + ahead.x, body.y + ahead.y, body.z, body.w)
	var keep: float = d.waterline_half_width * _hull_scale + d.plough_clearance
	var moved: int = 0
	_plough_waiting = false
	for p: Vector2 in _footprint:
		var wx: float = x + c * p.x + s * p.y
		var wz: float = z - s * p.x + c * p.y
		var cell: Vector2i = field.world_to_cell(wx, wz)
		# Past the edge of the map there's no cell to shove (the edge is a
		# wall for sailing, so is_navigable says "blocked" out there).
		if not field.in_bounds(cell) or field.is_navigable(cell):
			continue
		var i: int = field.index_of(cell)
		var n: int = field.count[i]
		if n > d.plough_max_cell:
			continue
		if float(n) > _plough_budget:
			_plough_waiting = true
			continue
		var off: float = (field.cell_center(cell) - Vector2(x, z)).dot(right)
		var out: Vector2 = right if off >= 0.0 else -right
		var m: int = field.shove_cell(i, (out - bow * 0.35).normalized(), hull, keep, d.plough_reach_cells, d.plough_max_cell)
		if m < n and sweeping:
			# A full row or the chart edge can leave no room on this side.
			# Divert the jam around the hull, still within normal plough
			# range. It's OK to land ahead: the booms will pick it up.
			for k: int in SHOVE_DIRECTIONS:
				var side: Vector2 = out.rotated(float(k) * TAU / float(SHOVE_DIRECTIONS))
				m += field.shove_cell(i, side, body, keep, d.plough_reach_cells)
				if m >= n:
					break
		_plough_budget -= float(m)
		moved += m
	return moved


## Minimum shift that puts every waterline sample inside the chart.
## A tiny inset keeps points on the high edge inside the last grid cell.
func _edge_correction(x: float, z: float, angle: float) -> Vector2:
	var lo: Vector2 = field.origin + Vector2.ONE * 0.0001
	var hi: Vector2 = field.origin + Vector2.ONE * (field.cell_size * field.size - 0.0001)
	var shift := Vector2.ZERO
	var c: float = cos(angle)
	var s: float = sin(angle)
	for p: Vector2 in _footprint:
		var at := Vector2(x + c * p.x + s * p.y, z - s * p.x + c * p.y)
		shift += (at + shift).clamp(lo, hi) - (at + shift)
	return shift


## How many footprint points would sit on trash (0 = the hull fits).
func _blocked_points(x: float, z: float, at_heading: float) -> int:
	if field == null:
		return 0
	var n: int = 0
	var c: float = cos(at_heading)
	var s: float = sin(at_heading)
	for p: Vector2 in _footprint:
		var wx: float = x + c * p.x + s * p.y
		var wz: float = z - s * p.x + c * p.y
		if not field.is_navigable(field.world_to_cell(wx, wz)):
			n += 1
	return n


## Which way the trash pushes back: a unit vector from the trash toward the
## boat. Also remembers where they touch (_touch, at the water line).
func _contact(x: float, z: float, at_heading: float) -> Vector2:
	var c: float = cos(at_heading)
	var s: float = sin(at_heading)
	var push := Vector2.ZERO
	var touch := Vector2.ZERO
	var n: int = 0
	for p: Vector2 in _footprint:
		var wx: float = x + c * p.x + s * p.y
		var wz: float = z - s * p.x + c * p.y
		if field.is_navigable(field.world_to_cell(wx, wz)):
			continue
		push += Vector2(x - wx, z - wz).normalized()
		touch += Vector2(wx, wz)
		n += 1
	if n == 0:
		return Vector2.ZERO
	touch /= float(n)
	_touch = Vector3(touch.x, 0.0, touch.y)
	if push.length_squared() > 1e-8:
		return push.normalized()
	return -Vector2(-sin(at_heading), -cos(at_heading))


# =============================================================================
# Floating
# =============================================================================

func _float(delta: float) -> void:
	var t: float = WaveMath.sim_time
	var d: BoatDef = boat_def
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var right := Vector3(cos(heading), 0.0, -sin(heading))
	var p: Vector3 = global_position
	var reach_l: float = d.hull_half_length * 0.8
	var reach_w: float = d.hull_half_width * 0.9
	var h_bow: float = WaveMath.height_at(p.x + fwd.x * reach_l, p.z + fwd.z * reach_l, t)
	var h_stern: float = WaveMath.height_at(p.x - fwd.x * reach_l, p.z - fwd.z * reach_l, t)
	var h_star: float = WaveMath.height_at(p.x + right.x * reach_w, p.z + right.z * reach_w, t)
	var h_port: float = WaveMath.height_at(p.x - right.x * reach_w, p.z - right.z * reach_w, t)

	var target_heave: float = (h_bow + h_stern + h_star + h_port) * 0.25 + d.waterline_offset
	var max_tilt: float = deg_to_rad(d.max_tilt_deg)
	var rock: float = deg_to_rad(d.idle_rock_deg)
	var target_pitch: float = atan2(h_bow - h_stern, reach_l * 2.0) * d.pitch_scale + sin(t * 0.73) * rock * 0.5
	var target_roll: float = atan2(h_star - h_port, reach_w * 2.0) * d.roll_scale + sin(t * 0.91 + 1.7) * rock
	# Sailing: the bow lifts as you speed up and rides a bit high at speed;
	# the boat leans into its turns.
	var top: float = maxf(d.max_speed * _speed_multiplier, 0.01)
	target_pitch += deg_to_rad(d.accel_pitch_deg) * clampf(_accel / maxf(d.acceleration, 0.01), -1.0, 1.0)
	target_pitch += deg_to_rad(d.speed_pitch_deg) * clampf(_forward_speed / top, -1.0, 1.0)
	var turn_share: float = turn_rate / maxf(deg_to_rad(d.turn_rate_deg), 0.01)
	target_roll += deg_to_rad(d.turn_bank_deg) * turn_share * clampf(absf(_forward_speed) / top, 0.0, 1.0)
	target_pitch = clampf(target_pitch, -max_tilt, max_tilt)
	target_roll = clampf(target_roll, -max_tilt, max_tilt)

	var s: Vector2 = _spring(_heave, _heave_vel, target_heave, d.heave_frequency, d.damping_ratio, delta)
	_heave = s.x
	_heave_vel = s.y
	s = _spring(_pitch, _pitch_vel, target_pitch, d.tilt_frequency, d.damping_ratio, delta)
	_pitch = s.x
	_pitch_vel = s.y
	s = _spring(_roll, _roll_vel, target_roll, d.tilt_frequency, d.damping_ratio, delta)
	_roll = s.x
	_roll_vel = s.y


func _apply_transform() -> void:
	var b := Basis.from_euler(Vector3(_pitch, heading, _roll), EULER_ORDER_YXZ)
	global_transform = Transform3D(b, Vector3(global_position.x, _heave, global_position.z))


# =============================================================================
# The rig: boom + sail, pennant, tiller
# =============================================================================

func _update_rig(delta: float) -> void:
	# The tiller follows your steering (pushed away from the turn).
	_rudder_angle = lerpf(_rudder_angle, steer * deg_to_rad(boat_def.tiller_swing_deg),
			1.0 - exp(-boat_def.tiller_sharpness * delta))
	_rudder.rotation = Vector3(0.0, _rudder_angle, 0.0)
	if wind == null:
		sail_luff = 0.0
		return
	var w: WindDef = wind.def
	# The wind the sail feels: the real wind minus the boat's own speed, in
	# boat space (+X = right, -Z = ahead).
	var apparent: Vector2 = wind.velocity_at(WaveMath.sim_time) - velocity
	var c: float = cos(heading)
	var s: float = sin(heading)
	var lx: float = c * apparent.x - s * apparent.y
	var lz: float = s * apparent.x + c * apparent.y
	var strength: float = Vector2(lx, lz).length()
	if strength < 1e-3:
		sail_luff = 0.0
		return
	# 0 = the wind comes straight over the bow, 180 = straight from behind.
	var off: float = rad_to_deg(acos(clampf(lz / strength, -1.0, 1.0)))
	# The boom swings out on the side the wind blows toward. With the wind
	# almost dead astern it keeps its side (no banging back and forth).
	if absf(lx) > strength * 0.15:
		_boom_side = signf(lx)
	var trim: float = clampf(off * 0.5, w.boom_min_deg, w.boom_max_deg)
	var sp: Vector2 = _spring(_boom_angle, _boom_vel, deg_to_rad(trim) * _boom_side,
			w.boom_frequency * 4.0, w.boom_damping, delta)
	_boom_angle = sp.x
	_boom_vel = sp.y
	_boom.rotation = Vector3(0.0, _boom_angle, 0.0)
	for wing: MeshInstance3D in _extra_booms:
		wing.rotation = _boom.rotation
	# Pointing into the wind: the sail can't fill, so it flaps.
	sail_luff = 1.0 - smoothstep(w.luff_angle_deg * 0.5, w.luff_angle_deg, off)
	# The pennant streams downwind.
	_pennant_angle = lerp_angle(_pennant_angle, atan2(lx, lz), 1.0 - exp(-w.pennant_sharpness * delta))
	_pennant.rotation = Vector3(0.0, _pennant_angle, 0.0)


## Lets the boom and pennant settle where the wind puts them (start, teleports).
func settle_rig() -> void:
	for _i: int in 240:
		_update_rig(1.0 / 60.0)
	reset_physics_interpolation()


## One step of a damped spring. Returns (new position, new velocity).
static func _spring(x: float, v: float, target: float, frequency: float, damping: float, dt: float) -> Vector2:
	var omega: float = TAU * frequency * 0.25
	var accel: float = omega * omega * (target - x) - 2.0 * damping * omega * v
	var nv: float = v + accel * dt
	return Vector2(x + nv * dt, nv)
