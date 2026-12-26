class_name DeckhandHands
extends Node3D
## The deckhand's two cartoon hands, seen in first person.
##
## They live inside the camera (so they move with your view) and act out every
## cleanup action:
##   grab   -> the right arm shoots out (stretching like rubber if it has to),
##             the fingers close around the piece and yank it aboard
##   carry  -> small trash sits in your right palm; big trash gets a two-handed hug
##   drop   -> the hands swing over the Recycler's funnel and let go
##   oops   -> "too far": the arm falls short, grabs at air and boings back;
##             "hands full": whatever you're holding gives a wiggle
##
## The game rules happen instantly (PlayerControl); the hands are the show.
## With any other tool (Phase 3), ToolHands takes over: it sets `driven` and
## poses both arms every frame with drive(), and hangs the tool's prop on a
## hand (hand_node()).
## Positions in this script are in CAMERA space: +X right, +Y up, -Z ahead.
## The left hand is the right hand mirrored, so the left arm's numbers are kept
## in a mirrored copy of camera space (x flipped) and flipped back at the end.

## The hand reached the piece (time for the splash).
signal touched(type_index: int, where: Vector3)
## The hand let go of a piece above the Recycler (its world transform right then).
signal released(type_index: int, paint: float, seed_value: float, piece_scale: float, where: Transform3D)
## The arm starts reaching toward a point in the world (your body leans in).
signal reach_started(where: Vector3)
## The arm is coming back (your body straightens up).
signal reach_ended()

enum Mode { IDLE, REACH, CLOSE, PULL, CARRY, DROP, RELEASE, RETURN, FALL_OUT, FALL_BACK, CHEER }

## Mirrors camera space left <-> right.
const MIRROR := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
## Share of a finger's bend at the knuckle (the rest bends the tip part).
const BASE_SHARE: float = 0.55
## Fingers fan out a little when the hand is open (degrees, index..little).
const SPREAD_DEGREES: Array[float] = [-7.0, -2.0, 3.0, 9.0]
## Outer fingers curl a touch more (index..little).
const CURL_SCALE: Array[float] = [0.9, 1.0, 1.04, 1.1]
## Thumb directions (hand space) when open and when gripping.
const THUMB_OPEN := Vector3(-0.62, -0.22, -0.75)
const THUMB_CLOSED := Vector3(0.3, -0.72, -0.62)
## Middle of the palm (hand space, before scaling): where held trash sits.
const PALM_CENTER := Vector3(0.0, -0.02, -0.058)
## Split of the "too far" swipe: this share reaching out, the rest coming back.
const FALL_OUT_SHARE: float = 0.42
## Overshoot of the rubber-band snap back after a "too far" swipe.
const FALL_BACK_OVERSHOOT: float = 1.8
## "Hands full!" wiggle: speed (radians per second) and size (m).
const SHAKE_SPEED: float = 55.0
const SHAKE_SIZE: float = 0.014
## Resting bob speed (cycles per second).
const BOB_RATE: float = 0.27


## One arm: its nodes and its current pose.
class Arm:
	var side: float = 1.0 ## +1 = right arm, -1 = left arm (mirrored)
	var hand: Node3D
	var sleeve: MeshInstance3D
	var bases: Array[Node3D] = []
	var tips: Array[Node3D] = []
	var thumb: Node3D
	var wrist := Vector3.ZERO
	var roll: float = 0.0 ## radians around the forearm (0 = palm down)
	var curl: float = 0.0 ## 0 = flat hand, 1 = fist
	var up_world: float = 0.0 ## 0 = "palm down" means the camera's down, 1 = the world's
	var from_wrist := Vector3.ZERO
	var from_roll: float = 0.0
	var from_curl: float = 0.0

	## Remember the pose this move starts from.
	func snapshot() -> void:
		from_wrist = wrist
		from_roll = roll
		from_curl = curl

	## Move from the remembered pose toward a goal (e: 0 = start, 1 = goal).
	func blend(goal_wrist: Vector3, goal_roll: float, goal_curl: float, e: float) -> void:
		wrist = from_wrist.lerp(goal_wrist, e)
		roll = lerp_angle(from_roll, goal_roll, e)
		curl = clampf(lerpf(from_curl, goal_curl, e), -0.2, 1.0)


var def: HandsDef
var renderer: TrashRenderer
## How fast the view is turning (set by the camera every frame).
var look_velocity := Vector2.ZERO
## True while another script (ToolHands) poses the arms.
var driven: bool = false

var _right := Arm.new()
var _left := Arm.new()
var _mode: Mode = Mode.IDLE
var _t: float = 0.0
var _dur: float = 0.0
var _clock: float = 0.0
var _to_cam := Transform3D.IDENTITY
var _cam_up := Vector3.UP
var _sway := Vector3.ZERO
var _shake: float = 0.0
var _offset := Vector3.ZERO
var _thumb_open := Quaternion.IDENTITY
var _thumb_closed := Quaternion.IDENTITY

# --- The piece you're grabbing / holding ---------------------------------
var _piece: MeshInstance3D
var _type: int = -1
var _paint: float = 0.0
var _seed: float = 0.0
var _scale: float = 1.0
var _big: bool = false
var _half := Vector3.ZERO ## half its size (m, along its own axes)
var _center_mesh := Vector3.ZERO ## middle of its model (model space, unscaled)
var _rest := Vector2.ZERO ## where it floats (x, z) before waves push it around
var _height: float = 0.0 ## its height above the wavy surface
var _rot_world := Basis.IDENTITY
var _carry_rot := Basis.IDENTITY
var _piece_xf := Transform3D.IDENTITY ## camera space, without the sway offset
var _attach := Transform3D.IDENTITY ## piece relative to the right hand when gripped
var _carry_xf := Transform3D.IDENTITY
var _goal_r := Vector3.ZERO
var _goal_r_roll: float = 0.0
var _goal_l := Vector3.ZERO
var _goal_l_roll: float = 0.0
var _drop_target: Callable
var _drop_pending: bool = false
var _fall_target := Vector3.ZERO
var _fall_length: float = 0.0


func setup(hands_def: HandsDef, trash_renderer: TrashRenderer) -> void:
	def = hands_def
	renderer = trash_renderer
	name = "Hands"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the camera (-50) and the player's clicks (10), before the effects (20).
	process_priority = 15
	_thumb_open = Quaternion(LookMath.basis_facing(THUMB_OPEN, Vector3.UP))
	_thumb_closed = Quaternion(LookMath.basis_facing(THUMB_CLOSED, Vector3.UP))
	_build()
	for arm: Arm in [_right, _left]:
		arm.wrist = def.idle_wrist
		arm.roll = deg_to_rad(def.idle_roll)
		arm.curl = def.idle_curl
	_begin(Mode.IDLE, 0.0)


# =============================================================================
# What the hands can be asked to do
# =============================================================================

## True when a hand is free to grab something new.
func can_take() -> bool:
	return (_mode == Mode.IDLE or _mode == Mode.RETURN or _mode == Mode.RELEASE
			or _mode == Mode.FALL_OUT or _mode == Mode.FALL_BACK or _mode == Mode.CHEER)


## True while a piece is on its way into your hands or in them.
func is_holding() -> bool:
	return _mode == Mode.REACH or _mode == Mode.CLOSE or _mode == Mode.PULL or _mode == Mode.CARRY


## True once a piece is settled in your hands.
func is_carrying() -> bool:
	return _mode == Mode.CARRY


## True when the hands are resting with nothing to do.
func is_idle() -> bool:
	return _mode == Mode.IDLE


## Reach out and grab a floating piece. `world_pos` is the piece's origin in
## the sea (lifted if it was hovered), `world_rot` its turn (no scale).
func start_grab(type_index: int, paint: float, seed_value: float, piece_scale: float,
		world_pos: Vector3, world_rot: Basis) -> void:
	_type = type_index
	_paint = paint
	_seed = seed_value
	_scale = piece_scale
	_big = not renderer.types[type_index].is_small
	var box: AABB = renderer.meshes[type_index].get_aabb()
	_half = box.size * 0.5 * piece_scale
	_center_mesh = box.position + box.size * 0.5
	_rot_world = world_rot.orthonormalized()
	var d: Vector3 = WaveMath.displacement(world_pos.x, world_pos.z, WaveMath.shader_time)
	_rest = Vector2(world_pos.x - d.x, world_pos.z - d.z)
	_height = world_pos.y - d.y
	if _big:
		_carry_rot = Basis(Vector3.UP, deg_to_rad(def.carry_big_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(def.carry_big_tilt))
	else:
		_carry_rot = Basis(Vector3.UP, deg_to_rad(def.carry_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(def.carry_tilt))
	_drop_pending = false
	renderer.dress_loose_piece(_piece, type_index, int(paint), seed_value, true)
	_piece.visible = true
	_refresh_frame()
	_piece_xf = _sea_piece_xform()
	var dist: float = (_piece_xf * _center_mesh - def.shoulder).length()
	_begin(Mode.REACH, def.reach_time + def.reach_time_per_meter * dist)
	reach_started.emit(world_pos)


## Drop what you're holding into the Recycler. `target` returns the funnel's
## world position (it moves with the boat). If the piece is still on its way
## in, the drop happens as soon as it's in your hands.
func start_drop(target: Callable) -> void:
	_drop_target = target
	if _mode == Mode.CARRY:
		_begin(Mode.DROP, def.drop_move_time)
	elif is_holding():
		_drop_pending = true


## "Too far!": swipe toward `world` but fall short, stretching at most
## `max_length` meters from the shoulder.
func fall_short(world: Vector3, max_length: float) -> void:
	if not can_take():
		return
	_fall_target = world
	_fall_length = max_length
	_begin(Mode.FALL_OUT, def.fall_short_time * FALL_OUT_SHARE)
	reach_started.emit(world)


## "Hands full!": give whatever you're holding a wiggle.
func shake() -> void:
	_shake = 1.0


## Milestone! Both fists go up and pump for `seconds` (Phase 4). Only when
## your hands are free; returns false if they're busy.
func cheer(seconds: float) -> bool:
	if driven or not (_mode == Mode.IDLE or _mode == Mode.RETURN):
		return false
	_begin(Mode.CHEER, maxf(seconds, def.cheer_raise_time * 2.0))
	return true


func is_cheering() -> bool:
	return _mode == Mode.CHEER


## Phase 3 tools: pose both arms directly (camera space, right-hand numbers
## for the right arm; the left wrist is given in normal camera space too).
## `up` = 0: "palm down" means the camera's down, 1: the world's down.
func drive(right_wrist: Vector3, right_roll: float, right_curl: float, right_up: float,
		left_wrist: Vector3, left_roll: float, left_curl: float, left_up: float) -> void:
	_right.wrist = right_wrist
	_right.roll = right_roll
	_right.curl = right_curl
	_right.up_world = right_up
	_left.wrist = _mirror(left_wrist)
	_left.roll = left_roll
	_left.curl = left_curl
	_left.up_world = left_up


## Hand over the arms to another script (true) or take them back (false).
func set_driven(on: bool) -> void:
	if on == driven:
		return
	driven = on
	if not on:
		# Ease back to the resting pose from wherever the tool left the arms.
		_begin(Mode.RETURN, def.return_time)


## The hand's node (props hang on it). It's scaled by HandsDef.hand_scale.
func hand_node(right: bool) -> Node3D:
	return _right.hand if right else _left.hand


## Sway, bob and wiggle added to everything in your hands this frame.
func view_offset() -> Vector3:
	return _offset


## The piece in your hands: x = type, y = paint job, z = seed, w = size.
func held_info() -> Vector4:
	return Vector4(float(_type), _paint, _seed, _scale)


## Lets go of whatever you're carrying (switching tools): returns where it
## was in the world, and the hands go back to resting. (Only while carrying.)
func let_go() -> Transform3D:
	var world: Transform3D = global_transform * Transform3D(_piece_xf.basis, _piece_xf.origin + _offset)
	_piece.visible = false
	_drop_pending = false
	_begin(Mode.RETURN, def.return_time)
	return world


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	advance(delta)


## Moves the hands forward in time by `delta` seconds (tests call this directly).
func advance(delta: float) -> void:
	if def == null:
		return
	_clock = fposmod(_clock + delta, 1000.0)
	_t += delta
	_refresh_frame()
	_update_offset(delta)
	if driven:
		_apply()
		return
	var u: float = clampf(_t / maxf(_dur, 0.0001), 0.0, 1.0)
	match _mode:
		Mode.IDLE:
			_pose_idle(_right, 1.0)
			_pose_idle(_left, 1.0)
		Mode.REACH:
			_update_reach(u)
		Mode.CLOSE:
			_update_close(u)
		Mode.PULL:
			_update_pull(u)
		Mode.CARRY:
			_update_carry()
		Mode.DROP:
			_update_drop(u)
		Mode.RELEASE:
			_update_release(u)
		Mode.RETURN:
			_pose_idle(_right, _smooth(u))
			_pose_idle(_left, _smooth(u))
			if u >= 1.0:
				_begin(Mode.IDLE, 0.0)
		Mode.FALL_OUT:
			_update_fall_out(u)
		Mode.FALL_BACK:
			_update_fall_back(u)
		Mode.CHEER:
			_update_cheer()
	_apply()


func _update_cheer() -> void:
	var up: float = clampf(_t / def.cheer_raise_time, 0.0, 1.0)
	var down: float = clampf((_dur - _t) / def.cheer_raise_time, 0.0, 1.0)
	var e: float = _smooth(minf(up, down))
	# Left and right pump in turn.
	var phase: float = _clock * TAU * def.cheer_rate
	for arm: Arm in [_right, _left]:
		var pump: float = absf(sin(phase + (0.0 if arm.side > 0.0 else PI * 0.5))) * def.cheer_pump
		var wrist: Vector3 = def.cheer_wrist + Vector3(0.0, pump, 0.0)
		arm.up_world = 0.0
		if _t >= _dur - def.cheer_raise_time:
			# Coming down: blend from the cheer back to resting.
			arm.wrist = def.idle_wrist.lerp(wrist, e)
			arm.roll = lerp_angle(deg_to_rad(def.idle_roll), deg_to_rad(def.cheer_roll), e)
			arm.curl = lerpf(def.idle_curl, 1.0, e)
		else:
			arm.blend(wrist, deg_to_rad(def.cheer_roll), 1.0, e)
	if _t >= _dur:
		_begin(Mode.IDLE, 0.0)


func _update_reach(u: float) -> void:
	_piece_xf = _sea_piece_xform()
	var e: float = _ease_out_cubic(u)
	_right.up_world = e
	_right.blend(_reach_wrist(), 0.0, 0.0, e)
	_pose_idle(_left, _smooth(u))
	if u >= 1.0:
		touched.emit(_type, global_transform * (_piece_xf * _center_mesh))
		_begin(Mode.CLOSE, def.close_time)


func _update_close(u: float) -> void:
	_piece_xf = _sea_piece_xform()
	_right.up_world = 1.0
	_right.blend(_reach_wrist(), 0.0, 1.0, u)
	_pose_idle(_left, 1.0)
	if u >= 1.0:
		# Grip! From now on the piece rides in the hand.
		_attach = _hand_pose(_right).affine_inverse() * _piece_xf
		_carry_goals()
		reach_ended.emit()
		_begin(Mode.PULL, def.pull_time)


func _update_pull(u: float) -> void:
	var e: float = _ease_out_back(u, def.pull_overshoot)
	_right.up_world = 1.0 - _smooth(u)
	_right.blend(_goal_r, _goal_r_roll, 1.0, e)
	if _big:
		# The left hand comes in to help with big things.
		var u2: float = clampf((u - 0.3) / 0.7, 0.0, 1.0)
		_left.blend(_goal_l, _goal_l_roll, 1.0, _ease_out_back(u2, def.pull_overshoot))
	else:
		_pose_idle(_left, 1.0)
	var held: Transform3D = _hand_pose(_right) * _attach
	_piece_xf = held.interpolate_with(_carry_xf, _smooth(u))
	if u >= 1.0:
		_begin(Mode.CARRY, 0.0)
		if _drop_pending:
			_drop_pending = false
			_begin(Mode.DROP, def.drop_move_time)


func _update_carry() -> void:
	_right.up_world = 0.0
	_right.blend(_goal_r, _goal_r_roll, 1.0, 1.0)
	if _big:
		_left.blend(_goal_l, _goal_l_roll, 1.0, 1.0)
	else:
		_pose_idle(_left, 1.0)
	_piece_xf = _carry_xf


func _update_drop(u: float) -> void:
	var d: Vector3 = _drop_delta() * _smooth(u)
	_right.up_world = 0.0
	_right.blend(_goal_r + d, _goal_r_roll, 1.0, 1.0)
	if _big:
		_left.blend(_goal_l + _mirror(d), _goal_l_roll, 1.0, 1.0)
	else:
		_pose_idle(_left, 1.0)
	_piece_xf = Transform3D(_carry_xf.basis, _carry_xf.origin + d)
	if u >= 1.0:
		var world: Transform3D = global_transform * Transform3D(_piece_xf.basis, _piece_xf.origin + _offset)
		released.emit(_type, _paint, _seed, _scale, world)
		_piece.visible = false
		_begin(Mode.RELEASE, def.release_time)


func _update_release(u: float) -> void:
	# Stay over the funnel and open up.
	var d: Vector3 = _drop_delta()
	_right.blend(_goal_r + d, _goal_r_roll, -0.1, u)
	if _big:
		_left.blend(_goal_l + _mirror(d), _goal_l_roll, -0.1, u)
	else:
		_pose_idle(_left, 1.0)
	if u >= 1.0:
		_begin(Mode.RETURN, def.return_time)


func _update_fall_out(u: float) -> void:
	var c: Vector3 = _to_cam * _fall_target
	var to: Vector3 = c - def.shoulder
	var dist: float = to.length()
	var out: Vector3 = def.shoulder + to / maxf(dist, 0.001) * minf(dist * 0.8, _fall_length)
	var e: float = _ease_out_cubic(u)
	_right.up_world = e
	_right.blend(out, 0.0, -0.15, e)
	_pose_idle(_left, 1.0)
	if u >= 1.0:
		reach_ended.emit()
		_begin(Mode.FALL_BACK, def.fall_short_time * (1.0 - FALL_OUT_SHARE))


func _update_fall_back(u: float) -> void:
	_right.up_world = 1.0 - u
	_right.blend(def.idle_wrist, deg_to_rad(def.idle_roll), def.idle_curl,
			_ease_out_back(u, FALL_BACK_OVERSHOOT))
	# The fingers clutch at nothing, then relax.
	_right.curl = lerpf(sin(minf(u * 2.5, 1.0) * PI * 0.5), def.idle_curl, _smooth(u))
	_pose_idle(_left, 1.0)
	if u >= 1.0:
		_begin(Mode.IDLE, 0.0)


# =============================================================================
# Poses
# =============================================================================

func _pose_idle(arm: Arm, e: float) -> void:
	arm.up_world = arm.up_world * (1.0 - e)
	arm.blend(def.idle_wrist, deg_to_rad(def.idle_roll), def.idle_curl, e)


## Where the floating piece is right now (camera space), riding the waves.
func _sea_piece_xform() -> Transform3D:
	var d: Vector3 = WaveMath.displacement(_rest.x, _rest.y, WaveMath.shader_time)
	var world := Vector3(_rest.x + d.x, d.y + _height, _rest.y + d.z)
	var b: Basis = (_to_cam.basis * _rot_world).orthonormalized()
	return Transform3D(b.scaled(Vector3.ONE * _scale), _to_cam * world)


## Where the right wrist goes so the palm lands on top of the piece.
func _reach_wrist() -> Vector3:
	var c: Vector3 = _piece_xf * _center_mesh
	var dir: Vector3 = (c - def.shoulder).normalized()
	var top: float = LookMath.extent_along(_piece_xf.basis.orthonormalized(), _half, _cam_up)
	var s: float = def.hand_scale
	return c + _cam_up * (top + def.grab_height + absf(PALM_CENTER.y) * s) + dir * (PALM_CENTER.z * s)


## Works out how you carry the current piece (hands + piece, camera space).
func _carry_goals() -> void:
	var s: float = def.hand_scale
	var rot: Basis = _carry_rot
	if not _big:
		# In the right palm.
		_goal_r = def.carry_wrist
		_goal_r_roll = deg_to_rad(def.carry_roll)
		var hb: Basis = LookMath.basis_facing(_goal_r - def.shoulder, Vector3.UP) \
				* Basis(Vector3.FORWARD, _goal_r_roll)
		var palm: Vector3 = _goal_r + hb * (PALM_CENTER * s)
		var palm_n: Vector3 = -hb.y
		var in_palm: Vector3 = palm + palm_n * (LookMath.extent_along(rot, _half, palm_n) + 0.004)
		_carry_xf = Transform3D(rot.scaled(Vector3.ONE * _scale), in_palm - rot * (_center_mesh * _scale))
		_goal_l = def.idle_wrist
		_goal_l_roll = deg_to_rad(def.idle_roll)
		return
	# A two-handed hug: hands on either side, palms in.
	var ext := Vector3(LookMath.extent_along(rot, _half, Vector3.RIGHT),
			LookMath.extent_along(rot, _half, Vector3.UP),
			LookMath.extent_along(rot, _half, Vector3.BACK))
	var center: Vector3 = def.carry_big_center + Vector3(0.0, 0.0, -ext.z)
	_carry_xf = Transform3D(rot.scaled(Vector3.ONE * _scale), center - rot * (_center_mesh * _scale))
	var grip: float = ext.x + def.carry_big_grip_gap + absf(PALM_CENTER.y) * s
	var back := Vector3(0.0, 0.0, -PALM_CENTER.z * s)
	_goal_r = center + Vector3(grip, 0.0, 0.0) + back
	_goal_l = _mirror(center - Vector3(grip, 0.0, 0.0) + back)
	_goal_r_roll = PI * 0.5
	_goal_l_roll = PI * 0.5


## How far the carried piece must move to hang just above the funnel (big
## pieces only go part of the way; they get tossed the rest).
func _drop_delta() -> Vector3:
	if not _drop_target.is_valid():
		return Vector3.ZERO
	var hopper: Vector3 = _drop_target.call()
	var world_rot: Basis = (global_transform.basis * _carry_rot).orthonormalized()
	var lift: float = def.drop_height + LookMath.extent_along(world_rot, _half, Vector3.UP)
	var share: float = def.big_drop_share if _big else 1.0
	var above: Vector3 = _to_cam * (hopper + Vector3.UP * lift)
	var carry: Vector3 = _carry_xf * _center_mesh
	# If you're looking away, lower the catch out of view instead of
	# swinging it through your face. The usual toss finishes the trip.
	# Blend as you turn so the wrists never snap across the screen.
	var reach: float = smoothstep(0.0, -def.carry_wrist.z, -above.z)
	return (Vector3.DOWN * def.tool_swap_drop).lerp((above - carry) * share, reach)


## The hand's transform in camera space (no sway), mirrored for the left hand.
func _hand_pose(arm: Arm) -> Transform3D:
	var world_up: Vector3 = _cam_up if arm.side > 0.0 else _mirror(_cam_up)
	var hint: Vector3 = Vector3.UP.lerp(world_up, arm.up_world)
	var b: Basis = LookMath.basis_facing(arm.wrist - def.shoulder, hint) * Basis(Vector3.FORWARD, arm.roll)
	var t := Transform3D(b.scaled(Vector3.ONE * def.hand_scale), arm.wrist)
	if arm.side < 0.0:
		t = Transform3D(MIRROR, Vector3.ZERO) * t
	return t


# =============================================================================
# Putting it on screen
# =============================================================================

func _apply() -> void:
	_apply_arm(_right)
	_apply_arm(_left)
	if _piece.visible:
		_piece.transform = Transform3D(_piece_xf.basis, _piece_xf.origin + _offset)


func _apply_arm(arm: Arm) -> void:
	var pose: Transform3D = _hand_pose(arm)
	pose.origin += _offset
	arm.hand.transform = pose
	var bend: float = deg_to_rad(lerpf(def.finger_open_degrees, def.finger_closed_degrees, arm.curl))
	var open: float = 1.0 - clampf(arm.curl, 0.0, 1.0)
	for i: int in arm.bases.size():
		var a: float = bend * CURL_SCALE[i]
		arm.bases[i].basis = Basis(Vector3.UP, deg_to_rad(SPREAD_DEGREES[i]) * open) \
				* Basis(Vector3.RIGHT, -a * BASE_SHARE)
		arm.tips[i].basis = Basis(Vector3.RIGHT, -a * (1.0 - BASE_SHARE))
	arm.thumb.basis = Basis(_thumb_open.slerp(_thumb_closed, clampf(arm.curl, 0.0, 1.0)))
	# The sleeve runs from the shoulder to the cuff, stretching (and thinning) as needed.
	var shoulder: Vector3 = def.shoulder if arm.side > 0.0 else _mirror(def.shoulder)
	var to: Vector3 = pose * HandModels.CUFF_CENTER - shoulder
	var length: float = maxf(to.length(), 0.001)
	var thin: float = pow(maxf(length / def.arm_length, 1.0), -0.5 * def.stretch_thinning)
	var f: Basis = LookMath.basis_facing(to, Vector3.UP)
	arm.sleeve.transform = Transform3D(Basis(f.x * thin, f.y * thin, f.z * length), shoulder)


func _refresh_frame() -> void:
	_to_cam = global_transform.affine_inverse()
	_cam_up = (_to_cam.basis * Vector3.UP).normalized()


## Sway (lagging behind quick turns), a resting bob, and the "hands full" wiggle.
func _update_offset(delta: float) -> void:
	var lag := Vector3(look_velocity.x, -look_velocity.y, 0.0) * def.look_sway
	lag = lag.limit_length(def.look_sway_limit)
	_sway = _sway.lerp(lag, 1.0 - exp(-def.look_sway_sharpness * delta))
	_shake = maxf(_shake - delta / maxf(def.shake_time, 0.01), 0.0)
	var bob: float = sin(_clock * TAU * BOB_RATE) * def.bob_amount
	_offset = _sway + Vector3(sin(_clock * SHAKE_SPEED) * SHAKE_SIZE * _shake, bob, 0.0)


func _begin(mode: Mode, duration: float) -> void:
	_mode = mode
	_t = 0.0
	_dur = duration
	_right.snapshot()
	_left.snapshot()


# =============================================================================
# Building the hands
# =============================================================================

func _build() -> void:
	var mat: ShaderMaterial = ToonMaterials.view_model_outlined()
	var palm: ArrayMesh = HandModels.palm()
	var thumb: ArrayMesh = HandModels.thumb()
	var sleeve: ArrayMesh = HandModels.sleeve()
	var bases: Array[ArrayMesh] = []
	var tips: Array[ArrayMesh] = []
	for i: int in HandModels.KNUCKLES.size():
		bases.append(HandModels.finger_base(HandModels.SEGMENTS[i].x))
		tips.append(HandModels.finger_tip(HandModels.SEGMENTS[i].y, false))
	var bandaged: ArrayMesh = HandModels.finger_tip(HandModels.SEGMENTS[0].y, true)
	for arm: Arm in [_right, _left]:
		arm.side = 1.0 if arm == _right else -1.0
		arm.sleeve = _mesh_node("Sleeve", sleeve, mat)
		add_child(arm.sleeve)
		arm.hand = Node3D.new()
		arm.hand.name = "RightHand" if arm.side > 0.0 else "LeftHand"
		add_child(arm.hand)
		arm.hand.add_child(_mesh_node("Palm", palm, mat))
		for i: int in HandModels.KNUCKLES.size():
			var base := Node3D.new()
			base.position = HandModels.KNUCKLES[i]
			arm.hand.add_child(base)
			base.add_child(_mesh_node("Base", bases[i], mat))
			var tip := Node3D.new()
			tip.position = Vector3(0.0, 0.0, -HandModels.SEGMENTS[i].x)
			base.add_child(tip)
			var tip_mesh: ArrayMesh = bandaged if (i == 0 and arm.side > 0.0) else tips[i]
			tip.add_child(_mesh_node("Tip", tip_mesh, mat))
			arm.bases.append(base)
			arm.tips.append(tip)
		arm.thumb = Node3D.new()
		arm.thumb.position = HandModels.THUMB_BASE
		arm.hand.add_child(arm.thumb)
		arm.thumb.add_child(_mesh_node("Thumb", thumb, mat))
	_piece = renderer.make_loose_piece(0)
	_piece.name = "HeldPiece"
	_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_piece.visible = false
	add_child(_piece)


func _mesh_node(node_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


# =============================================================================
# Little helpers
# =============================================================================

static func _mirror(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


static func _smooth(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


static func _ease_out_cubic(u: float) -> float:
	var v: float = 1.0 - u
	return 1.0 - v * v * v


## Ease out with an overshoot of strength `k` (0 = none).
static func _ease_out_back(u: float, k: float) -> float:
	var v: float = u - 1.0
	return 1.0 + (k + 1.0) * v * v * v + k * v * v
