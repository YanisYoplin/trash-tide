class_name RopeBar
extends Control
## The "% cleaned" progress bar: a rope-wrapped tube filling up with sloshing
## blue water (spec section 14.6). Drawn in code; the style boxes are made
## once and reused, so redrawing every frame allocates nothing.

const INK := Color("2b1a0e")
const ROPE := Color("d9b26c")
const ROPE_DARK := Color("a87d3e")
const TUBE := Color("3b2a1c")
const WATER := Color("2f7fe0")
const WATER_LIGHT := Color("6fb6ff")
const FOAM := Color("ffffff")
const WAVE_POINTS: int = 24

## 0..1
var fraction: float = 0.0:
	set(v):
		fraction = clampf(v, 0.0, 1.0)
		queue_redraw()

var _wave_pts := PackedVector2Array()
var _ink_box := StyleBoxFlat.new()
var _rope_box := StyleBoxFlat.new()
var _tube_box := StyleBoxFlat.new()
var _water_box := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360, 26)
	_wave_pts.resize(WAVE_POINTS + 1)
	for pair: Array in [[_ink_box, INK], [_rope_box, ROPE], [_tube_box, TUBE], [_water_box, WATER]]:
		var sb: StyleBoxFlat = pair[0]
		sb.bg_color = pair[1]
		sb.anti_aliasing = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var h: float = size.y
		var ir: float = (h - h * 0.44) * 0.5
		_ink_box.set_corner_radius_all(int(h * 0.5 + 2.0))
		_rope_box.set_corner_radius_all(int(h * 0.5))
		_tube_box.set_corner_radius_all(int(ir))
		_water_box.set_corner_radius_all(int(ir))


func _process(_delta: float) -> void:
	if is_visible_in_tree() and fraction > 0.0:
		queue_redraw() # the water sloshes


func _draw() -> void:
	var h: float = size.y
	var rect := Rect2(Vector2.ZERO, size)
	# Rope border: an ink outline, rope color, then diagonal twists.
	draw_style_box(_ink_box, rect.grow(2.0))
	draw_style_box(_rope_box, rect)
	var twist_step: float = h * 0.55
	var x: float = -h
	while x < size.x + h:
		var a := Vector2(clampf(x, 0.0, size.x), h)
		var b := Vector2(clampf(x + h * 0.8, 0.0, size.x), 0.0)
		draw_line(a, b, ROPE_DARK, maxf(h * 0.12, 1.5), true)
		x += twist_step
	# Inner tube.
	var inner := rect.grow(-h * 0.22)
	var ir: float = inner.size.y * 0.5
	draw_style_box(_tube_box, inner)
	# Water, with a wavy top edge and a foam bubble at the front.
	var w: float = inner.size.x * fraction
	if w < 0.5:
		return
	var water := Rect2(inner.position, Vector2(maxf(w, ir * 2.0), inner.size.y))
	draw_style_box(_water_box, water)
	var t: float = Time.get_ticks_msec() * 0.001
	var top: float = inner.position.y + inner.size.y * 0.32
	for i: int in WAVE_POINTS + 1:
		var px: float = water.position.x + ir * 0.5 + (water.size.x - ir) * float(i) / float(WAVE_POINTS)
		_wave_pts[i] = Vector2(px, top + sin(px * 0.08 + t * 3.0) * inner.size.y * 0.1)
	draw_polyline(_wave_pts, WATER_LIGHT, maxf(inner.size.y * 0.22, 1.5), true)
	draw_circle(Vector2(water.end.x - ir, inner.get_center().y), ir * 0.55, FOAM)
