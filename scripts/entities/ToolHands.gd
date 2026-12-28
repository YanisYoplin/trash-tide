class_name ToolHands
extends Node3D
## Your hands holding a tool, in first person (Phase 3).
##
## With bare hands, DeckhandHands does everything. With any other tool, this
## node takes over the arms: it places the tool's prop in front of you and
## puts your hands on it (DeckhandHands.drive), then acts out each use:
##   Grabber Stick  the pole lunges, the red pincer snaps shut on the piece
##   Scoop Net      the hoop slaps into the water, then scoops up and back
##   Magnet Pulse   a forward thrust (the pulse ring comes from Juice)
##   Vacuum Hose    two hands on a wobbling nozzle, a whirl of suction lines
##   Claw Crane     a thumb mashes the big red button on the remote
##   Whirlpool      a big seashell horn jumps up for a mighty toot (Phase 5)
##   Orbital Laser  a thumb mashes FIRE on the satellite remote (Phase 5)
## Switching tools lowers one prop out of view and raises the next.
##
## Like DeckhandHands it lives in CAMERA space (+X right, +Y up, -Z ahead) and
## must not use autoloads (tests build it on its own).

## The tool reached its target (time to take the trash). World position.
signal struck(where: Vector3)

enum Mode { OFF, SWAP_OUT, SWAP_IN, IDLE, STRIKE, RECOVER }

const SUCTION_SHADER: Shader = preload("res://shaders/suction.gdshader")
## Suction cone size (m): length, radius at the nozzle, radius far away.
const SUCTION_LENGTH: float = 1.5
const SUCTION_NEAR: float = 0.07
const SUCTION_FAR: float = 0.6
## Keep the hand at least this far in front of your eyes (m).
const MIN_GRIP_AHEAD: float = 0.22

var def: HandsDef
var hands: DeckhandHands
## The tool in your hands (and the one coming up during a swap).
var tool: ToolDef
var kind: StringName = &"hands"

var _next: ToolDef
var _mode: Mode = Mode.OFF
var _t: float = 0.0
var _dur: float = 0.0
var _clock: float = 0.0
var _to_cam := Transform3D.IDENTITY
var _cam_up := Vector3.UP
## The prop's pose: where the right hand grips it and which way it points.
var _grip := Vector3.ZERO
var _dir := Vector3.FORWARD
var _from_grip := Vector3.ZERO
var _from_dir := Vector3.FORWARD
var _target_world := Vector3.ZERO
var _sucking: bool = false
var _suck: float = 0.0
var _press: float = 0.0
var _jaw: float = 1.0 ## 1 = open, 0 = shut

var _props: Dictionary[StringName, Node3D] = {}
var _prop: Node3D
var _jaws: Array[Node3D] = []
var _nozzle_tip: Node3D
var _suction: MeshInstance3D
var _suction_mat: ShaderMaterial


func setup(hands_def: HandsDef, deckhand_hands: DeckhandHands) -> void:
	def = hands_def
	hands = deckhand_hands
	name = "ToolHands"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Before DeckhandHands (15) draws the arms, after the player's clicks (10).
	process_priority = 14
	_build()


# =============================================================================
# What it can be asked to do
# =============================================================================

## Pick up a different tool (lowers the old one, raises the new one).
func set_tool(next: ToolDef) -> void:
	if tool != null and next.id == tool.id and _next == null:
		return
	_next = next
	if _mode == Mode.OFF:
		if next.kind == &"hands":
			_finish_swap()
			return
		# Coming from bare hands: the hands hand over, the tool rises.
		_swap_in()
	elif _mode != Mode.SWAP_OUT:
		_begin(Mode.SWAP_OUT, def.tool_swap_time)


## One use, aimed at a point in the world (the stick's tip / the net's hoop
## go there; the magnet thrusts toward it; the remote's button gets pressed).
func strike(where: Vector3) -> void:
	if not can_strike():
		return
	_target_world = where
	if _is_button(kind):
		_press = 1.0
		struck.emit(where)
		return
	_begin(Mode.STRIKE, maxf(tool.strike_time, 0.01))


## Vacuum: keep sucking (true) or stop (false). Call every frame.
func set_sucking(on: bool) -> void:
	_sucking = on and kind == &"vacuum" and _mode == Mode.IDLE


## True while the vacuum hose is pulling (its sound loops).
func is_sucking() -> bool:
	return _sucking


## True when the tool is ready for another use.
func can_strike() -> bool:
	return _mode == Mode.IDLE or (_mode == Mode.RECOVER and _t > _dur * 0.5)


## True while a tool (not bare hands) is in your hands.
func is_active() -> bool:
	return _mode != Mode.OFF


## The vacuum nozzle's mouth (trash gets sucked in here).
func nozzle_tip() -> Node3D:
	return _nozzle_tip


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	advance(delta)


## Moves the hands forward in time (tests call this directly).
func advance(delta: float) -> void:
	if def == null or _mode == Mode.OFF:
		return
	_clock = fposmod(_clock + delta, 1000.0)
	_t += delta
	_to_cam = global_transform.affine_inverse()
	_cam_up = (_to_cam.basis * Vector3.UP).normalized()
	var u: float = clampf(_t / maxf(_dur, 0.0001), 0.0, 1.0)
	var rest: Array[Vector3] = _rest_pose()
	var drop := Vector3.ZERO
	match _mode:
		Mode.SWAP_OUT:
			_grip = rest[0]
			_dir = rest[1]
			drop = Vector3.DOWN * def.tool_swap_drop * _smooth(u)
			if u >= 1.0:
				_finish_swap()
				if _mode == Mode.OFF:
					return
		Mode.SWAP_IN:
			_grip = rest[0]
			_dir = rest[1]
			drop = Vector3.DOWN * def.tool_swap_drop * (1.0 - DeckhandHands._ease_out_back(u, 1.4))
			if u >= 1.0:
				_begin(Mode.IDLE, 0.0)
		Mode.IDLE:
			_grip = rest[0]
			_dir = rest[1]
		Mode.STRIKE:
			var goal: Array[Vector3] = _strike_pose(_to_cam * _target_world)
			var e: float = DeckhandHands._ease_out_cubic(u)
			_grip = _from_grip.lerp(goal[0], e)
			_dir = _from_dir.slerp(goal[1].normalized(), e).normalized()
			_jaw = 1.0 - smoothstep(0.75, 1.0, u)
			if u >= 1.0:
				struck.emit(_target_world)
				_begin(Mode.RECOVER, maxf(tool.recover_time, 0.01))
		Mode.RECOVER:
			var e2: float = DeckhandHands._ease_out_back(u, 1.2)
			_grip = _from_grip.lerp(rest[0], e2)
			if kind == &"net":
				# Scoop: the hoop swings up on its way back.
				_grip += _cam_up * def.net_scoop_lift * sin(u * PI)
			_dir = _from_dir.slerp(rest[1], minf(e2, 1.0)).normalized()
			_jaw = smoothstep(0.5, 1.0, u)
			if u >= 1.0:
				_begin(Mode.IDLE, 0.0)
	# The vacuum hums and wobbles while it sucks.
	_suck = move_toward(_suck, 1.0 if _sucking else 0.0, delta * 6.0)
	if kind == &"vacuum" and _suck > 0.0:
		var w: float = def.vacuum_wobble * _suck
		var ph: float = _clock * TAU * def.vacuum_wobble_rate
		_grip += Vector3(sin(ph) * w, cos(ph * 1.3) * w, 0.0)
		_dir = (_dir + Vector3(sin(ph * 0.7), cos(ph * 0.9), 0.0) * w * 2.0).normalized()
	_press = move_toward(_press, 0.0, delta * 5.0)
	_apply(drop)


# =============================================================================
# Poses: [right-hand grip, tool direction] in camera space
# =============================================================================

func _rest_pose() -> Array[Vector3]:
	match kind:
		&"stick":
			return [def.stick_grip, def.stick_aim.normalized()]
		&"net":
			return [def.net_grip, def.net_aim.normalized()]
		&"magnet":
			return [def.magnet_grip, def.magnet_aim.normalized()]
		&"vacuum":
			return [def.vacuum_grip, (def.vacuum_focus - def.vacuum_grip).normalized()]
	if kind == &"whirlpool":
		# The horn: held up, and on a toot it jumps up toward your mouth.
		var lift := Vector3(-0.05, 0.12, 0.08) * _press
		return [def.remote_grip + Vector3(-0.02, 0.06, 0.0) + lift, Vector3(0.0, 0.45, -1.0).normalized()]
	return [def.remote_grip + Vector3(0.0, 0.0, -0.05) * _press, def.remote_aim.normalized()]


## Tools you use by pressing a button (or blowing a horn): no swing.
static func _is_button(tool_kind: StringName) -> bool:
	return tool_kind == &"crane" or tool_kind == &"whirlpool" or tool_kind == &"laser" or tool_kind == &"cutter"


## Where the hand goes so the tool's business end lands on `target` (camera space).
func _strike_pose(target: Vector3) -> Array[Vector3]:
	var rest: Array[Vector3] = _rest_pose()
	match kind:
		&"stick", &"net":
			var length: float = ToolModels.STICK_LENGTH if kind == &"stick" \
					else ToolModels.NET_POLE_LENGTH + ToolModels.NET_HOOP_RADIUS
			var dir: Vector3 = (target - rest[0]).normalized()
			var grip: Vector3 = target - dir * length
			# Stretchy cartoon arms: the hand may go far out, but never behind your eyes.
			grip.z = minf(grip.z, -MIN_GRIP_AHEAD)
			return [grip, (target - grip).normalized()]
		&"magnet":
			var toward: Vector3 = (target - rest[0]).normalized()
			var grip2: Vector3 = rest[0] + toward * def.magnet_thrust
			return [grip2, toward]
	return rest


# =============================================================================
# Putting it on screen
# =============================================================================

func _apply(drop: Vector3) -> void:
	var offset: Vector3 = hands.view_offset() + drop
	var up_hint: Vector3 = _cam_up.lerp(Vector3.UP, 0.5).normalized()
	var b: Basis = LookMath.basis_facing(_dir, up_hint)
	if _prop != null:
		_prop.transform = Transform3D(b, _grip + offset)
	for i: int in _jaws.size():
		var side: float = -1.0 if i == 0 else 1.0
		var ang: float = deg_to_rad(lerpf(def.jaw_closed, def.jaw_open, _jaw)) * side
		_jaws[i].basis = Basis(Vector3.UP, ang)
	if _suction != null:
		_suction.visible = _suck > 0.01
		if _suction.visible:
			_suction_mat.set_shader_parameter(&"strength", _suck)
			_suction_mat.set_shader_parameter(&"now", _clock)
	# Hands onto the tool. (DeckhandHands adds the same sway offset itself.)
	var roll: float = deg_to_rad(def.pole_roll)
	var right_grip: Vector3 = _grip + drop
	var right: Vector3 = _wrist_for(right_grip, roll, true)
	var left: Vector3
	var left_roll: float = deg_to_rad(def.idle_roll)
	var left_curl: float = def.idle_curl
	var left_up: float = 0.0
	match kind:
		&"net":
			left = _wrist_for(right_grip + _dir * ToolModels.NET_LEFT_GRIP, roll, false)
			left_roll = roll
			left_curl = 1.0
			left_up = 1.0
		&"vacuum":
			left = _wrist_for(right_grip + _dir * ToolModels.NOZZLE_LEFT_GRIP, -roll * 0.5, false)
			left_roll = -roll * 0.5
			left_curl = 1.0
		_:
			left = Vector3(-def.idle_wrist.x, def.idle_wrist.y, def.idle_wrist.z) + drop
	var right_curl: float = 1.0 - _press * 0.35 if _is_button(kind) else 1.0
	hands.drive(right, roll, right_curl, 1.0, left, left_roll, left_curl, left_up)


## The wrist position that puts the palm (fist) on `grip`. The hand's turn
## depends on where the wrist is, so this settles in a few small steps.
func _wrist_for(grip: Vector3, roll: float, right: bool) -> Vector3:
	var g: Vector3 = grip if right else Vector3(-grip.x, grip.y, grip.z)
	var w: Vector3 = g
	var palm: Vector3 = DeckhandHands.PALM_CENTER * def.hand_scale
	for _i: int in 3:
		var b: Basis = LookMath.basis_facing(w - def.shoulder, Vector3.UP) * Basis(Vector3.FORWARD, roll)
		w = g - b * palm
	return w if right else Vector3(-w.x, w.y, w.z)


func _begin(mode: Mode, duration: float) -> void:
	_mode = mode
	_t = 0.0
	_dur = duration
	_from_grip = _grip
	_from_dir = _dir


func _swap_in() -> void:
	tool = _next
	kind = _next.kind
	_next = null
	_show_prop(kind)
	hands.set_driven(true)
	var rest: Array[Vector3] = _rest_pose()
	_grip = rest[0]
	_dir = rest[1]
	_jaw = 1.0
	_begin(Mode.SWAP_IN, def.tool_swap_time * 1.5)


func _finish_swap() -> void:
	if _next == null:
		_begin(Mode.IDLE, 0.0)
		return
	if _next.kind == &"hands":
		tool = _next
		kind = &"hands"
		_next = null
		_show_prop(&"")
		_sucking = false
		_suck = 0.0
		if _suction != null:
			_suction.visible = false
		hands.set_driven(false)
		_mode = Mode.OFF
		return
	_swap_in()


func _show_prop(prop_kind: StringName) -> void:
	_prop = null
	for k: StringName in _props:
		_props[k].visible = k == prop_kind
		if k == prop_kind:
			_prop = _props[k]


# =============================================================================
# Building the props
# =============================================================================

func _build() -> void:
	var mat: ShaderMaterial = ToonMaterials.view_model_outlined()
	var stick: Node3D = _add_prop(&"stick", ToolModels.stick(), mat)
	for i: int in 2:
		var jaw := Node3D.new()
		jaw.position = ToolModels.STICK_JAW_PIVOT
		stick.add_child(jaw)
		jaw.add_child(_mesh("Jaw", ToolModels.stick_jaw(), mat))
		_jaws.append(jaw)
	_add_prop(&"net", ToolModels.net(), mat)
	_add_prop(&"magnet", ToolModels.magnet(), mat)
	var vac: Node3D = _add_prop(&"vacuum", ToolModels.vacuum(), mat)
	_nozzle_tip = Node3D.new()
	_nozzle_tip.name = "NozzleTip"
	_nozzle_tip.position = Vector3(0.0, 0.0, -ToolModels.NOZZLE_LENGTH)
	vac.add_child(_nozzle_tip)
	# The suction whirl: a see-through cone of spinning lines in front of the mouth.
	var cone := CylinderMesh.new()
	cone.top_radius = SUCTION_NEAR
	cone.bottom_radius = SUCTION_FAR
	cone.height = SUCTION_LENGTH
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_suction_mat = ShaderMaterial.new()
	_suction_mat.shader = SUCTION_SHADER
	_suction = MeshInstance3D.new()
	_suction.name = "Suction"
	_suction.mesh = cone
	_suction.material_override = _suction_mat
	_suction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The cylinder's +Y end (narrow) sits at the mouth; it widens ahead (-Z).
	_suction.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
			Vector3(0.0, 0.0, -ToolModels.NOZZLE_LENGTH - SUCTION_LENGTH * 0.5))
	_suction.visible = false
	vac.add_child(_suction)
	_add_prop(&"crane", ToolModels.remote(), mat)
	_add_prop(&"whirlpool", ToolModels.horn(), mat)
	_add_prop(&"laser", ToolModels.laser_remote(), mat)
	_add_prop(&"cutter", ToolModels.cutter_remote(), mat)
	_show_prop(&"")


func _add_prop(prop_kind: StringName, mesh: ArrayMesh, mat: Material) -> Node3D:
	var root := Node3D.new()
	root.name = String(prop_kind).capitalize() + "Prop"
	root.visible = false
	add_child(root)
	root.add_child(_mesh("Model", mesh, mat))
	_props[prop_kind] = root
	return root


func _mesh(node_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


static func _smooth(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)
