class_name Fireworks
extends Node3D
## Toon fireworks for the ending (spec section 18). Rockets climb out of the
## sea around the boat and burst into balls, rings, willows, stars, hearts and
## (of course) fish. A small pool of bursts is reused; each one is a mesh of
## sparks whose whole flight happens in shaders/firework.gdshader, so a sky
## full of fireworks costs next to nothing.

const SHADER: Shader = preload("res://shaders/firework.gdshader")
const POOL: int = 14
## Color pairs (outer, inner) from the game's own palette.
const COLORS: Array[Color] = [
	Color("ffd23f"), Color("ff5a3c"),
	Color("6fc3ff"), Color("fff4d8"),
	Color("ff7fc0"), Color("ffd23f"),
	Color("7be08a"), Color("fff4d8"),
	Color("b08cff"), Color("6fc3ff"),
	Color("ff9a3c"), Color("ff3c6e"),
]


class Burst:
	var node: MeshInstance3D
	var age: float = -1.0
	var boomed: bool = true


var def: EndingDef
## Rockets are going up by themselves (see `every`).
var running: bool = false
var every: float = 0.5
## Rockets launched since start() (dev tools).
var launched: int = 0

var _boat: Boat
var _meshes: Array[ArrayMesh] = []
var _bursts: Array[Burst] = []
var _wait: float = 0.0
var _last_shape: int = -1
var _rng := RandomNumberGenerator.new()


func setup(ending: EndingDef, the_boat: Boat) -> void:
	def = ending
	_boat = the_boat
	name = "Fireworks"
	_rng.randomize()
	set_process(false)


## The sky show begins: a rocket every `seconds`, the first one after `delay`.
func start(seconds: float, delay: float = 0.0) -> void:
	if _bursts.is_empty():
		_build()
	every = seconds
	_wait = delay
	running = true
	set_process(true)


## No new rockets; the ones in the air finish.
func stop() -> void:
	running = false


func _process(delta: float) -> void:
	if running:
		_wait -= delta
		if _wait <= 0.0:
			_wait = every * _rng.randf_range(0.6, 1.4)
			launch()
	var busy: bool = running
	for b: Burst in _bursts:
		if b.age < 0.0:
			continue
		busy = true
		b.age += delta
		if not b.boomed and b.age >= def.rocket_climb:
			b.boomed = true
			AudioBus.play_at(&"firework_boom", b.node.global_position)
		if b.age > def.rocket_climb + def.burst_seconds:
			b.age = -1.0
			b.node.visible = false
			continue
		b.node.set_instance_shader_parameter(&"age", b.age)
	if not busy:
		set_process(false)


## Sends one rocket up in front of the camera (`shape` -1 = a surprise).
func launch(shape: int = -1) -> void:
	if _bursts.is_empty():
		_build()
	var free: Burst = null
	for b: Burst in _bursts:
		if b.age < 0.0:
			free = b
			break
	var cam: Camera3D = get_viewport().get_camera_3d()
	if free == null or cam == null:
		return
	if shape < 0:
		shape = _rng.randi_range(0, FireworkShapes.Shape.size() - 1)
		if shape == _last_shape:
			shape = (shape + 1) % FireworkShapes.Shape.size()
	_last_shape = shape
	# Somewhere you can see it: off to either side of where the camera looks.
	var ahead: Vector3 = -cam.global_basis.z
	var yaw: float = atan2(-ahead.x, -ahead.z) + deg_to_rad(_rng.randf_range(-cam.fov * 0.62, cam.fov * 0.62))
	var far: float = _rng.randf_range(def.rocket_distance_min, def.rocket_distance_max)
	var from: Vector3 = _boat.global_position if _boat != null else Vector3.ZERO
	var at := Vector3(from.x - sin(yaw) * far, 0.0, from.z - cos(yaw) * far)
	at.y = _rng.randf_range(def.rocket_height_min, def.rocket_height_max)
	var size: float = _rng.randf_range(def.burst_size_min, def.burst_size_max)
	var pick: int = _rng.randi_range(0, floori(COLORS.size() * 0.5) - 1) * 2 # pairs of colors
	free.node.mesh = _meshes[shape]
	# Flat shapes (star, heart, fish) face the camera.
	var back: Vector3 = (cam.global_position - at).normalized()
	free.node.global_transform = Transform3D(Basis.looking_at(-back, Vector3.UP), at)
	free.node.set_instance_shader_parameter(&"burst_size", size)
	free.node.set_instance_shader_parameter(&"climb", def.rocket_climb)
	free.node.set_instance_shader_parameter(&"life", def.burst_seconds)
	free.node.set_instance_shader_parameter(&"launch_offset",
			Vector3(_rng.randf_range(-4.0, 4.0), -at.y, _rng.randf_range(-4.0, 4.0)))
	free.node.set_instance_shader_parameter(&"color_a", COLORS[pick])
	free.node.set_instance_shader_parameter(&"color_b", COLORS[pick + 1])
	free.node.set_instance_shader_parameter(&"age", 0.0)
	free.node.visible = true
	free.age = 0.0
	free.boomed = false
	launched += 1
	AudioBus.play_at(&"firework_launch", Vector3(at.x, 0.0, at.z))


# =============================================================================
# Building (once, the first time they're needed)
# =============================================================================

func _build() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for s: int in FireworkShapes.Shape.size():
		_meshes.append(_make_mesh(FireworkShapes.directions(s, def.sparks), mat))
	for _i: int in POOL:
		var b := Burst.new()
		b.node = MeshInstance3D.new()
		b.node.mesh = _meshes[0]
		b.node.visible = false
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		# The sparks fly far outside the little mesh: never cull it by its box.
		b.node.custom_aabb = AABB(Vector3(-60, -90, -60), Vector3(120, 150, 120))
		add_child(b.node)
		_bursts.append(b)


static func _make_mesh(dirs: PackedVector3Array, mat: Material) -> ArrayMesh:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var corners: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in dirs.size():
		var r: float = rng.randf()
		var base: int = pos.size()
		for c: Vector2 in corners:
			pos.append(dirs[i]) # the shader moves it from here
			uv.append(c)
			uv2.append(Vector2(r, 1.0 if i % 3 == 0 else 0.0))
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	return mesh
