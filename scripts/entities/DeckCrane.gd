class_name DeckCrane
extends Node3D
## The Claw Crane's machine (Phase 3), bolted to the deck of a Fishing Skiff
## or bigger. One use:
##   swing out  the turret turns, the jib tilts and telescopes toward the spot
##   lower      the claw drops on its cable into the water, fingers open
##   clamp      the fingers snap shut ("clamped": the game takes the trash)
##   lift       the clump comes up, dripping
##   swing in   over the Recycler's hopper
##   release    fingers open, the trash tumbles in
##   stow       it swings back out over the side to rest, out of your view
## (you can send it on the next job while it's stowing).
##
## A child of the boat, animated on the 60 Hz physics tick so physics
## interpolation keeps it glued to the bobbing deck (like the Recycler).

## The claw just closed on the water at `where` (time to take the trash).
signal clamped(where: Vector3)

enum Mode { PARKED, SWING_OUT, LOWER, CLAMP, LIFT, SWING_IN, RELEASE, STOW }

## Share of the tool's strike time spent swinging out (the rest lowers the claw).
const SWING_SHARE: float = 0.45
## Shares of the tool's recover time: clamp, lift, swing in, release.
const RECOVER_SHARES: Array[float] = [0.12, 0.3, 0.38, 0.2]
## The jib tilts this much when the job is far away (degrees), and at most this much.
const LUFF_MIN_DEG: float = 8.0
const LUFF_MAX_DEG: float = 68.0
## How far the telescope can slide out in all (m): the sum of
## ToolModels.CRANE_STAGE_TRAVEL (a test checks they match).
const MAX_EXTEND: float = 3.4
## Shortest cable (claw tucked up under the jib) and how far above the hopper it opens (m).
const CABLE_MIN: float = 0.25
const HOPPER_CLEARANCE: float = 0.55
## Most trash pieces drawn in the claw (the rest still count).
const SHOWN_PIECES: int = 6
const FINGERS: int = 3
## Finger angles (degrees): open and shut.
const FINGER_OPEN: float = 38.0
const FINGER_SHUT: float = 4.0
## Height of the jib's root above the top of the mast (m), and its first bit.
const JIB_RISE: float = 0.22
const JIB_ROOT: float = 0.1
## Resting pose: the jib points out over the side (a bit aft), tilted up this much.
const REST_LUFF_DEG: float = 28.0
const REST_AFT: float = 0.4
const STOW_SECONDS: float = 0.7

var tool: ToolDef
var juice: Juice
var renderer: TrashRenderer
var feel: FeelDef
## Where the hopper's mouth is (boat space).
var hopper_local := Vector3.ZERO

var _mode: Mode = Mode.PARKED
var _t: float = 0.0
var _dur: float = 0.0
var _reel_time: float = 1.0
## The crane's pose: turret yaw, jib tilt (rad), telescope (m), cable (m), finger opening 0..1.
var _yaw: float = 0.0
var _luff: float = 0.0
var _extend: float = 0.0
var _cable: float = CABLE_MIN
var _open: float = 1.0
var _from := Vector4.ZERO
var _from_cable: float = CABLE_MIN
var _goal_world := Vector3.ZERO
## What the claw carries: x = type, y = paint, z = seed, w = size (+ combo).
var _load: Array[Vector4] = []
var _load_combo: float = 1.0

var _turret: Node3D
var _luff_node: Node3D
## The telescope sections, biggest first.
var _stages: Array[Node3D] = []
var _cable_mi: MeshInstance3D
var _hub: Node3D
var _fingers: Array[Node3D] = []
var _held: Array[MeshInstance3D] = []


func setup(claw_tool: ToolDef, the_juice: Juice, trash_renderer: TrashRenderer, game_feel: FeelDef,
		hopper: Vector3) -> void:
	tool = claw_tool
	juice = the_juice
	renderer = trash_renderer
	feel = game_feel
	hopper_local = hopper
	name = "DeckCrane"
	_build()
	var rest: Vector4 = _rest_pose()
	_yaw = rest.x
	_luff = rest.y
	_extend = rest.z
	_cable = rest.w
	_open = 1.0
	_place()


## Start a job at a spot on the water (world). False if the crane is busy.
func grab_at(where: Vector3) -> bool:
	if is_busy():
		return false
	# Both manual and automatic grabs come here. Keep one speed for the
	# whole trip, even if another reel level is bought during the swing.
	_reel_time = GameState.progress.stat(&"crane_reel", 1.0) if GameState.progress != null else 1.0
	_goal_world = where
	_load.clear()
	_begin(Mode.SWING_OUT, tool.strike_time * SWING_SHARE)
	return true


## The game hands over what the claw caught (after `clamped`).
func load_pieces(pieces: Array[Vector4], combo: float) -> void:
	_load = pieces.duplicate()
	_load_combo = combo
	for i: int in SHOWN_PIECES:
		var mi: MeshInstance3D = _held[i]
		if i >= _load.size():
			mi.visible = false
			continue
		var p: Vector4 = _load[i]
		renderer.dress_loose_piece(mi, int(p.x), int(p.y), p.z)
		var ang: float = TAU * float(i) / float(SHOWN_PIECES) + p.z * 2.0
		var ring: float = 0.0 if i == 0 else 0.11
		mi.position = Vector3(cos(ang) * ring, -0.28 - 0.05 * float(i % 2), sin(ang) * ring)
		mi.rotation = Vector3(p.z * 3.0, p.z * TAU, 0.0)
		mi.scale = Vector3.ONE * p.w * 0.85
		mi.visible = true


## The old crane is off the boat, so it can't finish its swing. Send only
## pieces already lifted from the sea straight to the same Recycler, keeping
## their original combo. Before the claw closes (or after it drops), it's empty.
func unload_before_removal() -> void:
	for piece: Vector4 in _load:
		juice.recycler.accept(int(piece.x), _load_combo)
	_load.clear()


## Where it's working (world), while busy.
func work_spot() -> Vector3:
	return _goal_world


func is_busy() -> bool:
	return _mode != Mode.PARKED and _mode != Mode.STOW


# =============================================================================
# The 60 Hz animation
# =============================================================================

func _physics_process(delta: float) -> void:
	if tool == null or _mode == Mode.PARKED:
		return
	_t += delta
	var u: float = clampf(_t / maxf(_dur, 0.0001), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	match _mode:
		Mode.SWING_OUT:
			var goal: Vector4 = _aim_for(_to_local(_goal_world))
			_blend(goal, e)
			_cable = lerpf(_from_cable, CABLE_MIN, e)
			_open = 1.0
			if u >= 1.0:
				_begin(Mode.LOWER, tool.strike_time * (1.0 - SWING_SHARE))
		Mode.LOWER:
			# Keep tracking the spot (the boat may drift); drop the claw to the water.
			var goal2: Vector4 = _aim_for(_to_local(_goal_world))
			_yaw = goal2.x
			_luff = goal2.y
			_extend = goal2.z
			_cable = lerpf(_from_cable, goal2.w, e * e)
			if u >= 1.0:
				_begin(Mode.CLAMP, tool.recover_time * RECOVER_SHARES[0])
		Mode.CLAMP:
			_open = 1.0 - e
			if u >= 1.0:
				clamped.emit(_claw_world())
				_begin(Mode.LIFT, tool.recover_time * RECOVER_SHARES[1])
		Mode.LIFT:
			_open = 0.0
			_cable = lerpf(_from_cable, CABLE_MIN, e)
			if u >= 1.0:
				_begin(Mode.SWING_IN, tool.recover_time * RECOVER_SHARES[2])
		Mode.SWING_IN:
			var park: Vector4 = _aim_for(hopper_local + Vector3.UP * HOPPER_CLEARANCE)
			_blend(park, e)
			_cable = lerpf(_from_cable, park.w, e)
			if u >= 1.0:
				# Launch from the final pose, not the previous tick's lower claw.
				_place()
				_drop_load()
				_begin(Mode.RELEASE, tool.recover_time * RECOVER_SHARES[3])
				return
		Mode.RELEASE:
			_open = e
			if u >= 1.0:
				_begin(Mode.STOW, STOW_SECONDS)
		Mode.STOW:
			var rest: Vector4 = _rest_pose()
			_blend(rest, e)
			_cable = lerpf(_from_cable, rest.w, e)
			if u >= 1.0:
				_mode = Mode.PARKED
	_place()


## Where the crane rests between jobs: out over its own side of the boat.
func _rest_pose() -> Vector4:
	var side: float = 1.0 if position.x >= 0.0 else -1.0
	return Vector4(atan2(-side, -REST_AFT), deg_to_rad(REST_LUFF_DEG), 0.0, CABLE_MIN)


func _blend(goal: Vector4, e: float) -> void:
	_yaw = lerp_angle(_from.x, goal.x, e)
	_luff = lerpf(_from.y, goal.y, e)
	_extend = lerpf(_from.z, goal.z, e)


## Opens the claw over the hopper: everything it carried tumbles in.
func _drop_load() -> void:
	var from: Vector3 = _claw_world() + Vector3.DOWN * 0.2
	for i: int in _load.size():
		var p: Vector4 = _load[i]
		if i >= feel.crane_shown_pieces:
			juice.recycler.accept(int(p.x), _load_combo)
			continue
		juice.launch_to_hopper(int(p.x), p.y, p.z, p.w, from, feel.crane_drop_stagger * float(i),
				feel.deposit_flight_time * 0.7, 0.05, _load_combo)
	_load.clear()
	for mi: MeshInstance3D in _held:
		mi.visible = false


# =============================================================================
# Geometry
# =============================================================================

## The crane pose (yaw, luff, extend, cable) that puts the claw over `local`
## (a point in boat space; the claw's fingertips reach its height).
func _aim_for(local: Vector3) -> Vector4:
	# The crane may be built bigger on big ships: work in its own (unscaled) size.
	var rel: Vector3 = (local - position) / maxf(scale.y, 0.01)
	var yaw: float = atan2(-rel.x, -rel.z)
	var r: float = Vector2(rel.x, rel.z).length()
	var base_len: float = JIB_ROOT + ToolModels.CRANE_JIB_INNER
	var luff: float
	var extend: float
	var min_cos: float = cos(deg_to_rad(LUFF_MIN_DEG))
	if r >= base_len * min_cos:
		luff = deg_to_rad(LUFF_MIN_DEG)
		extend = clampf(r / min_cos - base_len, 0.0, MAX_EXTEND)
	else:
		luff = acos(clampf(r / base_len, cos(deg_to_rad(LUFF_MAX_DEG)), 1.0))
		extend = 0.0
	var length: float = base_len + extend
	var pivot_y: float = ToolModels.CRANE_MAST_HEIGHT + JIB_RISE
	# A tall ship's hopper can be above the mast. If winding the cable all
	# the way in isn't enough, raise the jib too. At full stretch, leave
	# the remaining horizontal distance for the trash to fly, not the claw.
	var rise: float = rel.y + ToolModels.CRANE_FINGER + CABLE_MIN - pivot_y
	if rise > sin(luff) * length:
		length = clampf(Vector2(r, rise).length(), base_len, base_len + MAX_EXTEND)
		extend = length - base_len
		luff = asin(minf(rise / length, sin(deg_to_rad(LUFF_MAX_DEG))))
	var tip_y: float = pivot_y + sin(luff) * length
	var cable: float = maxf(tip_y - rel.y - ToolModels.CRANE_FINGER, CABLE_MIN)
	return Vector4(yaw, luff, extend, cable)


func _to_local(world: Vector3) -> Vector3:
	var boat: Node3D = get_parent() as Node3D
	return boat.global_transform.affine_inverse() * world


## Where the jib's tip is, in the turret's space.
func _tip() -> Vector3:
	var length: float = JIB_ROOT + ToolModels.CRANE_JIB_INNER + _extend
	return Vector3(0.0, JIB_RISE + sin(_luff) * length, -cos(_luff) * length)


func _claw_world() -> Vector3:
	return _hub.global_position + _hub.global_basis.y * -0.2


func _place() -> void:
	_turret.rotation = Vector3(0.0, _yaw, 0.0)
	_luff_node.rotation = Vector3(_luff, 0.0, 0.0)
	# Every section slides its share of the reach out of the one before it.
	var slid: float = 0.0
	for k: int in _stages.size():
		slid += _extend * ToolModels.CRANE_STAGE_TRAVEL[k] / MAX_EXTEND
		_stages[k].position = Vector3(0.0, 0.0, -JIB_ROOT - slid)
	var tip: Vector3 = _tip()
	_cable_mi.position = tip
	_cable_mi.scale = Vector3(1.0, _cable, 1.0)
	_hub.position = tip + Vector3.DOWN * _cable
	var ang: float = deg_to_rad(lerpf(FINGER_SHUT, FINGER_OPEN, _open))
	for f: Node3D in _fingers:
		f.rotation = Vector3(ang, f.rotation.y, 0.0)


func _begin(mode: Mode, duration: float) -> void:
	_mode = mode
	_t = 0.0
	_dur = duration * _reel_time
	_from = Vector4(_yaw, _luff, _extend, 0.0)
	_from_cable = _cable


# =============================================================================
# Building
# =============================================================================

func _build() -> void:
	var mat: ShaderMaterial = ToonMaterials.toon_outlined()
	add_child(_mesh("Base", ToolModels.crane_base(), mat))
	_turret = Node3D.new()
	_turret.name = "Turret"
	_turret.position = Vector3(0.0, ToolModels.CRANE_MAST_HEIGHT, 0.0)
	add_child(_turret)
	_luff_node = Node3D.new()
	_luff_node.name = "Jib"
	_luff_node.position = Vector3(0.0, JIB_RISE, 0.0)
	_turret.add_child(_luff_node)
	var outer: MeshInstance3D = _mesh("OuterJib", ToolModels.crane_jib(), mat)
	outer.position = Vector3(0.0, -JIB_RISE, 0.0)
	_luff_node.add_child(outer)
	for k: int in ToolModels.CRANE_STAGE_TRAVEL.size():
		var stage := Node3D.new()
		stage.name = "JibSection%d" % k
		_luff_node.add_child(stage)
		# Small parts: no shadow (see the cable below).
		stage.add_child(_mesh("Model", ToolModels.crane_jib_stage(k), mat, k == 0))
		_stages.append(stage)
	# The thin, small parts cast no shadow: barely visible, and with up to
	# four cranes on a ship every shadow pass is many extra draws.
	_cable_mi = _mesh("Cable", ToolModels.cable(), mat, false)
	_turret.add_child(_cable_mi)
	_hub = Node3D.new()
	_hub.name = "Claw"
	_turret.add_child(_hub)
	_hub.add_child(_mesh("Hub", ToolModels.crane_hub(), mat, false))
	for i: int in FINGERS:
		var f := Node3D.new()
		f.name = "Finger%d" % i
		var ang: float = TAU * float(i) / float(FINGERS)
		f.position = Vector3(sin(ang) * 0.1, -0.15, cos(ang) * 0.1)
		f.rotation = Vector3(0.0, ang + PI, 0.0)
		_hub.add_child(f)
		f.add_child(_mesh("Finger", ToolModels.crane_finger(), mat, false))
		_fingers.append(f)
	for i: int in SHOWN_PIECES:
		var mi: MeshInstance3D = renderer.make_loose_piece(0)
		mi.name = "Caught%d" % i
		mi.visible = false
		_hub.add_child(mi)
		_held.append(mi)


func _mesh(node_name: String, mesh: ArrayMesh, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
