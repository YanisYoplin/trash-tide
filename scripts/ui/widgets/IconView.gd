class_name IconView
extends Control
## Shows one ShopIcons picture. `bob` makes it float gently up and down
## (affordable shop cards); `fade` greys it out (locked cards).

var icon: StringName = &"hands":
	set(v):
		icon = v
		queue_redraw()
var fade: float = 0.0:
	set(v):
		fade = v
		queue_redraw()
## Draws a little padlock badge in the corner (the card is locked).
var locked: bool = false:
	set(v):
		locked = v
		queue_redraw()
## Pixels of up-and-down float (0 = still).
var bob: float = 0.0
var _phase: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase = randf() * TAU


func _process(delta: float) -> void:
	if bob > 0.0:
		_phase = fposmod(_phase + delta * 2.6, TAU)
		queue_redraw()


func _draw() -> void:
	var pad: float = size.x * 0.06
	var lift: float = sin(_phase) * bob if bob > 0.0 else 0.0
	ShopIcons.paint(self, icon, Rect2(Vector2(pad, pad + lift), size - Vector2(pad, pad) * 2.0), fade)
	if locked:
		var badge: float = size.x * 0.46
		ShopIcons.paint(self, &"lock", Rect2(size - Vector2(badge, badge * 1.05), Vector2(badge, badge)))
