extends Node3D
## A tiny sailor in a coloured sou'wester and matching flotation vest. Boots
## stay planted; the body leans and the arm casts over the rail. Meshes only:
## neither picking trash nor walking the deck can collide with a deckhand.

const COATS: Array[Color] = [Color("16c7ba"), Color("ffd54a"), Color("ff6951"), Color("b092ff")]
const SKIN: Array[Color] = [Color("ad6647"), Color("f4be91"), Color("784833"), Color("dd935e")]
const NAVY := Color("203452")
const CREAM := Color("fff4cd")
const GRIP := Vector3(0.19, 0.43, 0.0)
const REST := Vector3(0.25, 0.8, -0.34)
## The big ships have high gunwales. Lift the arm *before* the pole slides
## out, then flick it over the rail. Measurements are in sailor space.
const OVER_RAIL := Vector3(0.3, 1.56, -1.48)

var _body: MeshInstance3D
var _arm: MeshInstance3D
var _glove: MeshInstance3D
var _gear: MeshInstance3D
var _line: MeshInstance3D
var _jaws: Array[MeshInstance3D] = []
var _kind: StringName
var _side: float
var _phase: float
var _length: float


func build(i: int, feet: Vector3, kind: StringName) -> void:
	position = feet
	_side = signf(feet.x)
	_phase = float(i) * PI * 0.5
	_kind = kind
	var boots := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		var ankle := Vector3(s * 0.13, 0.08, 0.0)
		boots.frustum(ankle, Vector3.UP, 0.31, 0.066, 0.087, 8, NAVY)
		boots.ellipsoid(ankle + Vector3.FORWARD * 0.035, Vector3(0.095, 0.08, 0.14), 4, 8, COATS[i])
	_part(boots.commit())
	_body = _part(_jacket(i))
	_arm = _part(DeckhandModels.arm())
	_glove = _part(DeckhandModels.hand())
	var rod := MeshKit.new()
	rod.frustum(Vector3.ZERO, Vector3.FORWARD, 1.0, 0.025, 0.017, 6, ToolModels.BRASS)
	_line = _part(rod.commit())
	_line.hide()
	match kind:
		&"net":
			_gear = _part(ToolModels.net())
			_length = ToolModels.NET_POLE_LENGTH + ToolModels.NET_HOOP_RADIUS
		&"stick":
			_gear = _part(ToolModels.stick())
			_length = ToolModels.STICK_LENGTH
			var jaw: ArrayMesh = ToolModels.stick_jaw()
			for s: float in [-1.0, 1.0]:
				var tooth: MeshInstance3D = _part(jaw)
				tooth.reparent(_gear, false)
				tooth.position = ToolModels.STICK_JAW_PIVOT + Vector3.RIGHT * s * 0.012
				_jaws.append(tooth)
		&"magnet":
			_gear = _part(ToolModels.magnet())
			_length = 0.28
		&"vacuum":
			_gear = _part(ToolModels.vacuum())
			_length = ToolModels.NOZZLE_LENGTH
	pose(0.0, 0.0, Vector3.ZERO)


func tip_node() -> Node3D:
	return _gear if _gear != null else _glove


func tip_offset() -> Vector3:
	return Vector3.FORWARD * _length


## Target is in deck space. Calm rocking becomes a lean into the cast and
## an upward flick on the return. The pole telescopes, not the net or jaws.
func pose(delta: float, amount: float, target: Vector3) -> void:
	_phase = fposmod(_phase + delta * 2.8, TAU)
	var dir: Vector3 = target - position
	var idle: float = -_side * PI * 0.5
	var yaw: float = lerp_angle(idle, atan2(-dir.x, -dir.z), amount)
	basis = Basis(Vector3.UP, yaw)
	var lean := Basis(Vector3.RIGHT, -amount * 0.29 + 0.035 * sin(_phase))
	_body.transform = Transform3D(lean, Vector3(0.0, 0.34 + 0.014 * cos(_phase), 0.0))
	var shoulder: Vector3 = _body.transform * GRIP
	var end: Vector3 = basis.inverse() * dir
	var hand: Vector3 = REST + Vector3.UP * 0.05 * sin(_phase)
	var lift: float = smoothstep(0.0, 0.66, amount)
	var dip: float = smoothstep(0.62, 1.0, amount)
	var above: Vector3 = OVER_RAIL
	# A cast along the ship's length has to stretch further over the rail.
	above.z /= maxf(cos(yaw - idle), 0.55)
	hand = hand.lerp(above, lift)
	if _gear == null:
		hand = hand.lerp(end, dip)
	else:
		var rest_aim := Vector3(0.0, 0.64, -1.0)
		var toward: Vector3 = (end - hand).normalized()
		var axis: Vector3 = rest_aim.lerp(toward, dip).normalized()
		if axis.is_zero_approx():
			axis = Vector3.FORWARD
		var point := Basis.looking_at(axis, Vector3.RIGHT if absf(axis.y) > 0.999 else Vector3.UP)
		var slide: float = 0.0
		if _kind == &"net" or _kind == &"stick":
			slide = maxf(hand.distance_to(end) - _length, 0.0) * dip
		_line.visible = slide > 0.01
		if _line.visible:
			_line.transform = Transform3D(point.scaled_local(Vector3(1.0, 1.0, slide)), hand)
		_gear.transform = Transform3D(point, hand + axis * slide)
		if not _jaws.is_empty():
			_jaws[0].rotation.y = 0.65 * (1.0 - amount)
			_jaws[1].rotation.y = -_jaws[0].rotation.y
	var arm: Vector3 = hand - shoulder
	var down := Basis(Quaternion(Vector3.DOWN, arm.normalized()))
	_arm.transform = Transform3D(down.scaled_local(Vector3(1.0, arm.length(), 1.0)), shoulder)
	_glove.transform = Transform3D(down, hand)


func _part(mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = ToonMaterials.toon_outlined()
	add_child(part)
	return part


## Face, rain hat, flotation vest and bracing left arm share one mesh.
static func _jacket(i: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var coat: Color = COATS[i]
	kit.frustum(Vector3.ZERO, Vector3.UP, 0.46, 0.19, 0.17, 10, coat)
	kit.frustum(Vector3.UP * 0.14, Vector3.UP, 0.06, 0.19, 0.19, 10, CREAM)
	kit.frustum(Vector3.UP * 0.25, Vector3.UP, 0.04, 0.19, 0.19, 10, NAVY)
	kit.bar(Vector3(-0.18, 0.41, 0.0), Vector3(-0.23, 0.2, -0.13), 0.1, NAVY)
	kit.ellipsoid(Vector3(-0.23, 0.2, -0.13), Vector3.ONE * 0.077, 4, 7, CREAM)
	var head := Vector3(0.0, 0.68, 0.0)
	kit.ellipsoid(head, Vector3(0.265, 0.26, 0.25), 7, 12, SKIN[i])
	for s: float in [-1.0, 1.0]:
		var eye := head + Vector3(0.094 * s, 0.0, -0.233)
		kit.ellipsoid(eye, Vector3(0.035, 0.055, 0.023), 4, 6, NAVY)
		kit.ellipsoid(eye + Vector3(0.0, 0.02, -0.021), Vector3.ONE * 0.012, 3, 5, CREAM)
		kit.bar(head + Vector3(0.0, -0.115, -0.221), head + Vector3(0.05 * s, -0.092, -0.225), 0.012, NAVY)
	kit.ellipsoid(head + Vector3.UP * 0.14, Vector3(0.28, 0.21, 0.28), 6, 12, coat)
	kit.frustum(head + Vector3.UP * 0.1, Vector3.UP, 0.06, 0.355, 0.278, 14, coat)
	kit.frustum(head + Vector3.UP * 0.16, Vector3.UP, 0.046, 0.285, 0.275, 14, NAVY)
	kit.disc(head + Vector3(0.0, 0.19, -0.282), Vector3.FORWARD, 0.06, 8, CREAM)
	return kit.commit()
