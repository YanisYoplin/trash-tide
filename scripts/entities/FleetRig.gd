extends Node3D
## One display-only fleet boat. Fleet calls pose on physics ticks. Never instantiate
## the player Boat here: that would move the player's foam, tools and reach line.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const FleetModels = preload("res://scripts/entities/FleetModels.gd")
const SAILING: SailingDef = preload("res://data/sailing.tres")
const SPARKLE: Shader = preload("res://shaders/sparkle.gdshader")

var _model: FleetModels.Model
var _wake: MeshInstance3D
var _work: MultiMeshInstance3D
var _star: MeshInstance3D
var _placed: bool = false


func setup(i: int) -> void:
	var paint: Color = FleetLog.RULES.colors[i]
	_model = FleetModels.build(i, paint)
	_part("Hull", _model.hull, ToonMaterials.toon_outlined())
	_wake = _part("Wake", FleetModels.wake(_model.half_beam, SAILING), ToonMaterials.toon_plain())
	_wake.position.z = _model.stern
	_wake.hide()
	_star = _part("Signature", FleetModels.star(), ToonMaterials.toon_plain())
	_star.position = _model.masthead
	_star.hide()
	_work = _sparkles(paint)
	_work.hide()
	add_child(_work)


func pose(at: Vector2, heading: float, moving: bool, working: bool, upgraded: bool) -> void:
	# Follow the same waves as the captain, even when cleaning far from home.
	var t: float = WaveMath.sim_time
	var aft := Vector2(sin(heading), cos(heading))
	var side := Vector2(aft.y, -aft.x) * _model.half_beam
	var bow: float = _water(at + aft * _model.bow, t)
	var stern: float = _water(at + aft * _model.stern, t)
	var port: float = _water(at - side, t)
	var starboard: float = _water(at + side, t)
	var pitch: float = atan2(bow - stern, _model.stern - _model.bow)
	var roll: float = atan2(starboard - port, _model.half_beam * 2.0)
	var height: float = (bow + stern + port + starboard) * 0.25
	transform = Transform3D(Basis.from_euler(Vector3(pitch, heading, roll)), Vector3(at.x, height, at.y))
	_wake.visible = moving
	if moving:
		# A short wave can lift the hull's middle above the water at its stern.
		_wake.position.y = stern - height + _model.stern * sin(pitch)
	_work.visible = working
	_star.visible = upgraded
	if upgraded:
		_star.rotation.y = t
	if not _placed:
		_placed = true
		reset_physics_interpolation()


static func _water(point: Vector2, t: float) -> float:
	return WaveMath.height_at(point.x, point.y, t)


func _part(label: String, mesh: ArrayMesh, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


## A single batch of twinkles around the bow while hauling. Like the golden
## duck, all motion runs in the sparkle shader; no particles spawned per catch.
func _sparkles(paint: Color) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = SPARKLE
	mat.set_shader_parameter(&"floating", false) # the rig already rides the waves
	mat.set_shader_parameter(&"star_size", SAILING.sparkle_spread)
	mat.set_shader_parameter(&"color_edge", paint)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = SAILING.sparkle_stars * 2
	for k: int in batch.instance_count:
		var f: float = float(k) / float(batch.instance_count)
		batch.set_instance_transform(k, Transform3D.IDENTITY)
		batch.set_instance_custom_data(k, Color(f, _model.half_beam, 0.5 + f, f))
	var reach: float = _model.half_beam + SAILING.sparkle_spread
	batch.custom_aabb = AABB(Vector3(-reach, 0.0, -reach), Vector3(reach * 2.0, 2.0, reach * 2.0))
	var result := MultiMeshInstance3D.new()
	result.name = "Working"
	result.position.z = _model.bow
	result.multimesh = batch
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result
