class_name ToonMaterials
extends RefCounted
## Shared toon materials. Every cel-shaded object uses the SAME material
## instance, so the renderer can batch them and never switches shaders mid-frame.

const TOON_SHADER: Shader = preload("res://shaders/toon_base.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
## How hard the first-person hands squeeze their depth toward the camera, so
## they always draw in front of the world (0 = not at all, 0.99 = the most).
const VIEW_MODEL_DEPTH: float = 0.9

static var _toon_outlined: ShaderMaterial
static var _toon_plain: ShaderMaterial
static var _view_model: ShaderMaterial


## Toon shading + ink outline pass (boats, characters, big props).
static func toon_outlined() -> ShaderMaterial:
	if _toon_outlined == null:
		var outline := ShaderMaterial.new()
		outline.shader = OUTLINE_SHADER
		_toon_outlined = ShaderMaterial.new()
		_toon_outlined.shader = TOON_SHADER
		_toon_outlined.next_pass = outline
	return _toon_outlined


## Like toon_outlined(), for the first-person hands: always drawn in front.
static func view_model_outlined() -> ShaderMaterial:
	if _view_model == null:
		var outline := ShaderMaterial.new()
		outline.shader = OUTLINE_SHADER
		outline.set_shader_parameter(&"view_model_depth", VIEW_MODEL_DEPTH)
		_view_model = ShaderMaterial.new()
		_view_model.shader = TOON_SHADER
		_view_model.set_shader_parameter(&"view_model_depth", VIEW_MODEL_DEPTH)
		_view_model.next_pass = outline
	return _view_model


## Toon shading without outlines (small or far-away things on cheap presets).
static func toon_plain() -> ShaderMaterial:
	if _toon_plain == null:
		_toon_plain = ShaderMaterial.new()
		_toon_plain.shader = TOON_SHADER
	return _toon_plain
