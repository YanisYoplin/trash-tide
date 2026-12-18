class_name CleanupTool
extends RefCounted
## Base class for every cleanup tool (spec section 7). A tool answers three
## questions: how far can it reach, how many pieces does one use take, and how
## long until it can be used again. Its numbers come from a ToolDef resource.
## Later phases add tools that sweep areas (nets, vacuums, ...) by overriding
## `targets()`.

var def: ToolDef
var _cooldown_left: float = 0.0


func _init(tool_def: ToolDef) -> void:
	def = tool_def


func reach() -> float:
	return def.reach


func ready_to_use() -> bool:
	return _cooldown_left <= 0.0


## 0..1, how recharged the tool is (for UI later).
func charge() -> float:
	if def.cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(_cooldown_left / def.cooldown, 0.0, 1.0)


func tick(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)


## Call after a successful use.
func start_cooldown() -> void:
	_cooldown_left = def.cooldown


## Which pieces one use takes, given the piece under the mouse.
## Returns a list of (cell index, slot) pairs. Bare hands: just that one.
func targets(_field: TrashField, hovered: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if hovered.x >= 0:
		out.append(hovered)
	return out
