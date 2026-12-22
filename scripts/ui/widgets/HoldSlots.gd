class_name HoldSlots
extends Control
## The hold meter: one little crate slot per piece of capacity, filled with
## the color of what's inside. Big holds (later upgrades) switch to a bar.

const INK := Color("2b1a0e")
const SLOT_EMPTY := Color("e7cf98")
const SLOT_EDGE := Color("8e5a2e")
const FULL_GLOW := Color("ffd93b")
const WARN := Color("ff5a3c")
# Leave room for an eight-slot hotbar, even in Streamer Mode.
const MAX_BOXES: int = 4
const BOX: float = 30.0
const GAP: float = 6.0

var capacity: int = 1:
	set(v):
		capacity = maxi(v, 1)
		_resize()
var colors := PackedColorArray()
## 0..1 flash (red) when a grab is refused because the hold is full.
var warn: float = 0.0
## 0..1 pulse while the hold is full ("go recycle!").
var full_pulse: float = 0.0

var _box := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_corner_radius_all(6)
	_box.set_border_width_all(3)
	_box.anti_aliasing = true
	_resize()


func set_contents(held_colors: PackedColorArray) -> void:
	colors = held_colors
	queue_redraw()


func _resize() -> void:
	var n: int = mini(capacity, MAX_BOXES)
	custom_minimum_size = Vector2(float(n) * (BOX + GAP) - GAP, BOX)
	queue_redraw()


func _draw() -> void:
	var n: int = mini(capacity, MAX_BOXES)
	var glow: float = full_pulse
	for i: int in n:
		var r := Rect2(Vector2(float(i) * (BOX + GAP), 0.0), Vector2(BOX, BOX))
		var filled: bool = i < _shown_count()
		_box.bg_color = colors[_color_index(i)] if filled else SLOT_EMPTY
		_box.border_color = SLOT_EDGE.lerp(FULL_GLOW, glow).lerp(WARN, warn)
		draw_style_box(_box, r)
		if filled:
			# A little shine so the slot reads as a "thing".
			draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(BOX * 0.28, 4)), Color(1, 1, 1, 0.55))


## With more pieces than boxes, each box stands for several pieces.
func _shown_count() -> int:
	if capacity <= MAX_BOXES:
		return colors.size()
	return ceili(float(colors.size()) / float(capacity) * float(MAX_BOXES))


func _color_index(box: int) -> int:
	if colors.is_empty():
		return 0
	if capacity <= MAX_BOXES:
		return mini(box, colors.size() - 1)
	return mini(int(float(box) / float(MAX_BOXES) * float(colors.size())), colors.size() - 1)
