extends Node3D
## Two draws for both nets: one for the rope lattice and one for striped corks.
## Only the tow points ride the ship. Each knot rides its own bit of ocean.

const PANELS: int = 4
const KNOTS: int = PANELS + 1
const LINES_PER_SIDE: int = 2 + PANELS * 4 + 2 # bridles, panels, end cords
const LIFT: float = 0.16

var _cords: MultiMesh
var _corks: MultiMesh
var _front := PackedVector3Array()
var _back := PackedVector3Array()
var _line: int = 0


func _init() -> void:
	name = "TowLines"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_front.resize(KNOTS)
	_back.resize(KNOTS)
	var line := MeshKit.new()
	line.box(Vector3.ZERO, Vector3(0.055, 0.055, 1.0), Color("ffedb3"))
	_cords = _batch(line.commit(), LINES_PER_SIDE * 2)
	var cork := MeshKit.new()
	cork.ellipsoid(Vector3.ZERO, Vector3(0.19, 0.21, 0.19), 4, 8, Color("ff7624"))
	cork.frustum(Vector3.DOWN * 0.055, Vector3.UP, 0.11, 0.2, 0.2, 8, Color("fff8da"))
	cork.frustum(Vector3.UP * 0.16, Vector3.UP, 0.09, 0.095, 0.075, 8, Color("13bcb0"))
	_corks = _batch(cork.commit(), KNOTS * 2)


func _batch(mesh: ArrayMesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = mm
	batch.material_override = ToonMaterials.toon_plain()
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return mm


func place(xf: Transform3D, hull: BoatDef, width: float, reach: float) -> void:
	var flat := Basis(Vector3.UP, LookMath.heading_of(xf.basis))
	var stern := Vector3(xf.origin.x, 0.0, xf.origin.z) + flat.z * hull.hull_half_length
	_line = 0
	for side: int in 2:
		var sign_x: float = -1.0 if side == 0 else 1.0
		var tow: Vector3 = xf * Vector3(sign_x * hull.hull_half_width * 0.75,
				hull.stand_position.y * 0.5, hull.hull_half_length)
		for k: int in KNOTS:
			var distance: float = hull.hull_half_width + width * float(k) / float(PANELS)
			var mouth: Vector3 = stern + flat.x * (sign_x * distance)
			_front[k] = _surface(mouth)
			_back[k] = _surface(mouth + flat.z * reach)
			_corks.set_instance_transform(side * KNOTS + k, Transform3D(flat, _front[k]))
		# Two bridles stretch down from the transom. Cross the cords between
		# the floats and the trailing edge so the player can see through the mesh.
		_connect(tow, _front[0])
		_connect(tow, _front[PANELS])
		_connect(_front[0], _back[0])
		_connect(_front[PANELS], _back[PANELS])
		for k: int in PANELS:
			_connect(_front[k], _front[k + 1])
			_connect(_back[k], _back[k + 1])
			_connect(_front[k], _back[k + 1])
			_connect(_back[k], _front[k + 1])


func _surface(p: Vector3) -> Vector3:
	return p + WaveMath.displacement(p.x, p.z, WaveMath.shader_time) + Vector3.UP * LIFT


func _connect(a: Vector3, b: Vector3) -> void:
	var axis: Vector3 = b - a
	var frame: Basis = LookMath.basis_facing(axis, Vector3.UP)
	frame.z *= axis.length()
	_cords.set_instance_transform(_line, Transform3D(frame, (a + b) * 0.5))
	_line += 1
