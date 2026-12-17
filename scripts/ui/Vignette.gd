extends CanvasLayer
## A very subtle darkening of the screen edges (spec 14.7, optional).
## Toggled with Settings -> Graphics -> Screen vignette.

const VIGNETTE_SHADER: Shader = preload("res://shaders/vignette.gdshader")

@export var world_look: WorldLook

var _rect: ColorRect


func _ready() -> void:
	layer = 5
	if world_look == null:
		world_look = WorldLook.new()
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter(&"strength", world_look.vignette_strength)
	mat.set_shader_parameter(&"vignette_color", world_look.vignette_color)
	_rect.material = mat
	add_child(_rect)
	_apply()
	EventBus.settings_changed.connect(_on_settings_changed)


func _apply() -> void:
	_rect.visible = Settings.vignette and world_look.vignette_strength > 0.0


func _on_settings_changed(section: StringName, _key: StringName) -> void:
	if section == &"graphics":
		_apply()
