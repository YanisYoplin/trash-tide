class_name ShaderWarmup
extends Node3D
## Shader warm-up (spec 22, Phase 6). The first time the graphics card draws a
## material it has to build ("compile") it, which can freeze the game for a
## moment: the first splash, the first coin, the first whirlpool... So while the
## boot splash covers the screen, this draws one tiny copy of EVERY material in
## the world (hidden pools and effects included) right in front of the camera,
## a batch per frame, then removes them. Spatial shaders that no object uses yet
## get a tiny quad too. Afterwards nothing hitches the first time you see it.

signal finished

## Copies drawn per frame, and how many frames each batch stays up.
const PER_FRAME: int = 24
const HOLD_FRAMES: int = 2
## Where the copies sit: this far in front of the camera, this small.
const DISTANCE: float = 3.0
const PROXY_SCALE: float = 0.05
const SHADER_DIR: String = "res://shaders/"

## 0..1 while it runs.
var progress: float = 0.0

# Each job is [mesh, material (or null = the mesh's own), multimesh template (or null), cast shadow].
var _jobs: Array[Array] = []
var _next: int = 0
var _live: Array[Node3D] = []
var _hold: int = 0
var _camera: Camera3D
var _running: bool = false
var _quad: QuadMesh


## Collects every material under `root`, plus every spatial shader file nobody
## uses yet, then starts drawing them.
func start(root: Node, camera: Camera3D) -> void:
	_camera = camera
	_jobs.clear()
	var seen_keys: Dictionary[String, bool] = {}
	var seen_shaders: Dictionary[Shader, bool] = {}
	_collect(root, seen_keys, seen_shaders)
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE
	for path: String in _shader_files(SHADER_DIR):
		var sh := load(path) as Shader
		if sh == null or seen_shaders.has(sh) or sh.get_mode() != Shader.MODE_SPATIAL:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = sh
		_jobs.append([_quad, mat, null, false])
	_next = 0
	_running = camera != null
	if not _running:
		progress = 1.0
		finished.emit.call_deferred()


func job_count() -> int:
	return _jobs.size()


func _process(_delta: float) -> void:
	if not _running:
		return
	if _hold > 0:
		_hold -= 1
		return
	for n: Node3D in _live:
		n.queue_free()
	_live.clear()
	if _next >= _jobs.size():
		_running = false
		progress = 1.0
		finished.emit()
		return
	var cam_xf: Transform3D = _camera.global_transform
	var end: int = mini(_next + PER_FRAME, _jobs.size())
	for i: int in range(_next, end):
		var col: int = i - _next
		var offset := Vector3((float(col % 6) - 2.5) * 0.3, (floorf(col / 6.0) - 2.0) * 0.3, -DISTANCE)
		_live.append(_spawn(_jobs[i], cam_xf * offset))
	_next = end
	_hold = HOLD_FRAMES
	progress = float(_next) / float(maxi(_jobs.size(), 1))


func _spawn(job: Array, at: Vector3) -> Node3D:
	var mesh: Mesh = job[0]
	var mat: Material = job[1]
	var template: MultiMesh = job[2]
	var shadow: bool = job[3]
	var gi: GeometryInstance3D
	if template != null:
		var mm := MultiMesh.new()
		mm.transform_format = template.transform_format
		mm.use_colors = template.use_colors
		mm.use_custom_data = template.use_custom_data
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		if mm.use_colors:
			mm.set_instance_color(0, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		gi = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		gi = mi
	if mat != null:
		gi.material_override = mat
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Never culled away: the whole point is that it gets drawn.
	gi.extra_cull_margin = 16384.0
	add_child(gi)
	gi.global_position = at
	gi.scale = Vector3.ONE * PROXY_SCALE
	return gi


## Walks the tree; one job per different (material, mesh format, multimesh?) .
func _collect(n: Node, seen: Dictionary[String, bool], shaders: Dictionary[Shader, bool]) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.material_override
				if mat == null:
					mat = mi.get_surface_override_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				_add(mi.mesh, s, mat, null, mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
						seen, shaders)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm: MultiMesh = mmi.multimesh
		if mm != null and mm.mesh != null:
			for s: int in mm.mesh.get_surface_count():
				var mat: Material = mmi.material_override
				if mat == null:
					mat = mm.mesh.surface_get_material(s)
				_add(mm.mesh, s, mat, mm, mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
						seen, shaders)
	for c: Node in n.get_children():
		_collect(c, seen, shaders)


func _add(mesh: Mesh, surface: int, mat: Material, mm: MultiMesh, shadow: bool,
		seen: Dictionary[String, bool], shaders: Dictionary[Shader, bool]) -> void:
	var format: int = 0
	if mesh is ArrayMesh:
		format = (mesh as ArrayMesh).surface_get_format(surface)
	var mat_id: int = mat.get_instance_id() if mat != null else 0
	var key: String = "%d|%d|%d|%d" % [mat_id, format, 1 if mm != null else 0,
			(int(mm.use_colors) * 2 + int(mm.use_custom_data)) if mm != null else 0]
	if seen.has(key):
		return
	seen[key] = true
	var m: Material = mat
	while m != null:
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			shaders[(m as ShaderMaterial).shader] = true
		m = m.next_pass
	_jobs.append([mesh, mat, mm, shadow])


## Every .gdshader file in a folder and its subfolders. (ResourceLoader's
## listing also works in the exported game, where files are stored renamed.)
static func _shader_files(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			out.append_array(_shader_files(dir_path.path_join(entry.trim_suffix("/"))))
		elif entry.ends_with(".gdshader"):
			out.append(dir_path.path_join(entry))
	return out
