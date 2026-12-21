extends SceneTree
## Photo studio for the wildlife models: shows each animal alone against ocean
## blue, with the game's own creature material (toon light + ink outline),
## from several sides. Used to check model fixes up close. From the project
## folder (needs a real window, so no --headless):
##   godot --path . --script res://tools/creature_studio.gd -- --out=<folder> [--only=orca,whale]
## Saves <animal>_<view>.png in that folder.

const CREATURE_SHADER: Shader = preload("res://shaders/creature.gdshader")
const CREATURE_OUTLINE: Shader = preload("res://shaders/creature_outline.gdshader")
const BACKDROP := Color("2a63c9")
## How many frames to wait before each photo (lets the outline/shadows settle).
const SETTLE_FRAMES: int = 3

## Each view: where the camera sits (in body lengths from the animal's middle)
## and how the animal is turned (x = pitch in degrees: 70 = leaping nose up).
const VIEWS: Array[Array] = [
	["side", Vector3(1.15, 0.12, 0.0), 0.0],
	["front", Vector3(-0.75, 0.45, -0.85), 0.0],
	["back", Vector3(0.7, 0.4, 0.95), 0.0],
	["top", Vector3(0.0, 1.45, 0.02), 0.0],
	["below", Vector3(0.55, -0.8, 0.3), 0.0],
	["leap", Vector3(1.25, 0.1, 0.0), 70.0],
]

var _out: String = ""
var _only := PackedStringArray()
var _camera: Camera3D
var _holder: Node3D
var _model: MeshInstance3D


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",", false)
	if _out.is_empty():
		printerr("Give a folder: -- --out=<folder>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_build_stage()
	_run.call_deferred()


func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKDROP
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	_holder = Node3D.new()
	root.add_child(_holder)
	_model = MeshInstance3D.new()
	_holder.add_child(_model)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	root.add_child(_camera)
	_camera.make_current()


func _run() -> void:
	var animals: Array[Array] = [
		["dolphin", CreatureModels.dolphin(), 2.7],
		["orca", CreatureModels.orca(), 5.6],
		["whale", CreatureModels.whale(), 12.8],
		["turtle", CreatureModels.turtle(), 1.4],
		["fish", CreatureModels.fish(), 0.45],
		["gull", CreatureModels.gull_flying(), 1.2],
	]
	for animal: Array in animals:
		var animal_name: String = animal[0]
		if not _only.is_empty() and not _only.has(animal_name):
			continue
		var mesh: ArrayMesh = animal[1]
		var length: float = animal[2]
		var mat := ShaderMaterial.new()
		mat.shader = CREATURE_SHADER
		var outline := ShaderMaterial.new()
		outline.shader = CREATURE_OUTLINE
		mat.next_pass = outline
		_model.mesh = mesh
		_model.material_override = mat
		var box: AABB = mesh.get_aabb()
		print("%s: %d vertices, size %.2f x %.2f x %.2f m" % [animal_name,
				mesh.surface_get_array_len(0), box.size.x, box.size.y, box.size.z])
		for view: Array in VIEWS:
			var where: Vector3 = view[1]
			_holder.rotation_degrees = Vector3(float(view[2]), 0.0, 0.0)
			_camera.position = where * length
			var up: Vector3 = Vector3.FORWARD if absf(where.normalized().y) > 0.9 else Vector3.UP
			_camera.look_at(Vector3.ZERO, up)
			for _f: int in SETTLE_FRAMES:
				await process_frame
			var img: Image = root.get_texture().get_image()
			img.save_png(_out.path_join("%s_%s.png" % [animal_name, String(view[0])]))
	quit(0)
