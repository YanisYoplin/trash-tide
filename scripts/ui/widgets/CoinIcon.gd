class_name CoinIcon
extends Control
## A chunky toon gold coin, drawn in code (no image files needed).
## Used by the HUD counter and by the coins that fly into it.

const INK := Color("2b1a0e")
const GOLD := Color("f2b632")
const GOLD_LIGHT := Color("ffd96a")
const GOLD_DEEP := Color("d98c1c")
const SHINE := Color("fff6d0")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(34, 34)


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5
	var c: Vector2 = size * 0.5
	draw_circle(c, r, INK)
	draw_circle(c + Vector2(0.0, r * 0.06), r * 0.84, GOLD_DEEP)
	draw_circle(c - Vector2(0.0, r * 0.04), r * 0.8, GOLD)
	draw_circle(c - Vector2(0.0, r * 0.04), r * 0.56, GOLD_LIGHT)
	# A little embossed wave: this game's money is ocean money.
	var pts := PackedVector2Array()
	for i: int in 9:
		var t: float = float(i) / 8.0
		pts.append(c + Vector2((t - 0.5) * r * 0.9, sin(t * TAU) * r * 0.14 - r * 0.02))
	draw_polyline(pts, GOLD_DEEP, maxf(r * 0.16, 1.5), true)
	# Shine.
	draw_circle(c + Vector2(-r * 0.36, -r * 0.4), r * 0.12, SHINE)
