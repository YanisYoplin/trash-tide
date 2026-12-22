class_name ShieldBadge
extends Control
## The Chat Shield's badge (Streamer skill): a little shield that fills up
## clockwise as it recharges and glows when it's ready to block the next
## sabotage.

const INK := Color("2b1a0e")
const SIZE: float = 46.0

var color := Color("7ff0ff")
## 0..1 how charged.
var charge: float = 0.0
var ready_now: bool = false

var _pulse: float = 0.0
var _drawn_charge: float = -1.0


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_pulse = fposmod(_pulse + delta * (2.0 if ready_now else 0.0), TAU)
	# Redraw only while it glows or fills (no work when nothing changes).
	if ready_now or absf(charge - _drawn_charge) > 0.002:
		_drawn_charge = charge
		queue_redraw()


func _draw() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r: float = SIZE * 0.5 - 3.0
	draw_circle(c, r + 3.0, INK)
	draw_circle(c, r, Color(0.12, 0.16, 0.22, 0.85))
	if charge > 0.0:
		draw_arc(c, r - 4.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 32, color.darkened(0.2) if not ready_now else color, 6.0)
	# The shield shape.
	var glow: float = 0.75 + 0.25 * sin(_pulse) if ready_now else 0.45
	var s: float = r * 0.62
	var pts := PackedVector2Array([c + Vector2(0.0, -s), c + Vector2(s * 0.85, -s * 0.6), c + Vector2(s * 0.7, s * 0.35),
			c + Vector2(0.0, s), c + Vector2(-s * 0.7, s * 0.35), c + Vector2(-s * 0.85, -s * 0.6)])
	draw_colored_polygon(pts, Color(color.r, color.g, color.b, glow))
	var outline: PackedVector2Array = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, INK, 2.5)
