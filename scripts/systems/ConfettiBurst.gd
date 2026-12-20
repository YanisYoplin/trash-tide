class_name ConfettiBurst
extends Node3D
## A burst of paper confetti that tumbles down through the air (the NEW
## BOAT! show, milestone celebrations). One MultiMesh made once; throwing
## again just reuses the same flakes.

const COLORS: Array[Color] = [
	Color("ff5a3c"), Color("ffd23f"), Color("2fa79a"), Color("4f86c6"), Color("ff3cac"), Color("6cc04a"),
]
const SIZE := Vector2(0.14, 0.09)
const GRAVITY: float = 3.2
const DRAG: float = 2.2
const FLUTTER: float = 0.6
const ZERO_XFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var _mmi: MultiMeshInstance3D
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _spin := PackedVector3Array()
var _rot := PackedVector3Array()
var _floor: float = 0.0
var _rng := RandomNumberGenerator.new()


## `count` = how many flakes one burst throws.
func setup(count: int) -> void:
	var n: int = maxi(count, 1)
	_rng.seed = 90210
	var quad := QuadMesh.new()
	quad.size = SIZE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = n
	for k: int in n:
		mm.set_instance_transform(k, ZERO_XFORM)
		mm.set_instance_color(k, COLORS[k % COLORS.size()])
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "Confetti"
	_mmi.multimesh = mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mmi.visible = false
	add_child(_mmi)
	_pos.resize(n)
	_vel.resize(n)
	_spin.resize(n)
	_rot.resize(n)


func is_active() -> bool:
	return _mmi != null and _mmi.visible


## Throws every flake out from `top` (world space): they fly about `spread`
## meters, flutter down, and vanish below `floor_y`.
func throw(top: Vector3, spread: float, floor_y: float) -> void:
	_floor = floor_y
	for k: int in _pos.size():
		_pos[k] = top + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4))
		var dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.4, 1.4), _rng.randf_range(-1.0, 1.0))
		_vel[k] = dir * spread * _rng.randf_range(0.7, 1.3)
		_spin[k] = Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-6.0, 6.0), _rng.randf_range(-9.0, 9.0))
		_rot[k] = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	_mmi.visible = true


## Hides every flake right away.
func stop() -> void:
	if _mmi != null:
		_mmi.visible = false


func _process(delta: float) -> void:
	if not is_active():
		return
	var mm: MultiMesh = _mmi.multimesh
	var any_up: bool = false
	for k: int in _pos.size():
		var v: Vector3 = _vel[k]
		# Paper: falls, but air drag quickly slows it to a gentle flutter.
		v.y -= GRAVITY * delta
		v *= exp(-DRAG * delta)
		_vel[k] = v
		var p: Vector3 = _pos[k] + v * delta
		p.x += sin(_rot[k].y * 2.0) * FLUTTER * delta
		_pos[k] = p
		_rot[k] += _spin[k] * delta
		if p.y < _floor:
			mm.set_instance_transform(k, ZERO_XFORM)
			continue
		any_up = true
		mm.set_instance_transform(k, Transform3D(Basis.from_euler(_rot[k]), p))
	if not any_up:
		_mmi.visible = false
