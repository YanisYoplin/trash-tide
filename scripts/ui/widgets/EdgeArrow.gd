class_name EdgeArrow
extends Control
## A chunky arrow that sits near the edge of the screen and points toward
## something you can't see right now (used for "the Recycler is this way"
## while you're carrying trash). The HUD moves it; it only draws itself.

const INK := Color("2b1a0e")
const FILL := Color("7ee06a")
const SHINE := Color("c9ffb8")
## Size of the arrow (1 = 44 px long).
const ARROW_SCALE: float = 1.35

## Which way it points (radians; 0 = right, PI/2 = down).
var angle: float = 0.0:
	set(value):
		angle = value
		queue_redraw()

# The arrow shape (pointing right), built once.
var _fill := PackedVector2Array()
var _outline := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(72, 72)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	var shape: Array[Vector2] = [Vector2(22, 0), Vector2(2, -17), Vector2(2, -8), Vector2(-18, -8),
			Vector2(-18, 8), Vector2(2, 8), Vector2(2, 17)]
	for p: Vector2 in shape:
		_fill.append(p * ARROW_SCALE)
		_outline.append(p * ARROW_SCALE * 1.18)


func _draw() -> void:
	draw_set_transform(size * 0.5, angle, Vector2.ONE)
	draw_colored_polygon(_outline, INK)
	draw_colored_polygon(_fill, FILL)
	draw_line(Vector2(-14, -4) * ARROW_SCALE, Vector2(0, -4) * ARROW_SCALE, SHINE, 3.0, true)
