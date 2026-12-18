class_name ShopIcons
extends RefCounted
## Little hand-drawn pictures for the shop cards and the hotbar (Phase 3).
## Everything is drawn with simple shapes (no image files): call
## ShopIcons.paint(canvas_item, id, rect) from a Control's _draw().
##
## Drawing happens in a 0..1 square ("unit" coordinates) that is mapped onto
## `rect`, so every icon scales to any size. Ink outlines + flat colors, to
## match the cel-shaded game.

const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const SKIN := Color("f2b98a")
const SKIN_DARK := Color("d98d5f")
const WOOD := Color("c18d57")
const WOOD_DARK := Color("7d4e2b")
const RED := Color("e8503a")
const BLUE := Color("2c6fb8")
const NET := Color("f4e8c9")
const STEEL := Color("b8c6d1")
const STEEL_DARK := Color("6d7f8e")
const ORANGE := Color("f08a32")
const YELLOW := Color("ffc93c")
const GOLD := Color("ffd23f")
const GOLD_DARK := Color("c98a18")
const TEAL := Color("2fa79a")
const GREEN := Color("6cc04a")
const SAIL := Color("fbf3de")
const WATER := Color("8fd3f0")


## Draws icon `id` filling `rect`. `fade` 0..1 greys it out (locked cards).
static func paint(ci: CanvasItem, id: StringName, rect: Rect2, fade: float = 0.0) -> void:
	var p := Pen.new(ci, rect, fade)
	match id:
		&"hands":
			_hands(p)
		&"stick":
			_stick(p)
		&"net":
			_net(p)
		&"crane":
			_crane(p)
		&"magnet":
			_magnet(p)
		&"vacuum":
			_vacuum(p)
		&"pockets":
			_pockets(p)
		&"arms":
			_arms(p)
		&"quick":
			_quick(p)
		&"gears":
			_gears(p)
		&"coins":
			_coins(p)
		&"hopper":
			_hopper(p)
		&"sail":
			_sail(p)
		&"boat":
			_boat(p)
		&"belt":
			_belt(p)
		&"lock":
			_lock(p)
		_:
			p.circle(Vector2(0.5, 0.5), 0.3, CREAM)


## Maps unit coordinates onto the rect and greys out colors when faded.
class Pen:
	var ci: CanvasItem
	var rect: Rect2
	var fade: float
	var line_w: float

	func _init(canvas: CanvasItem, r: Rect2, f: float) -> void:
		ci = canvas
		rect = r
		fade = f
		line_w = maxf(r.size.x * 0.045, 1.5)

	func at(u: Vector2) -> Vector2:
		return rect.position + u * rect.size

	func col(c: Color) -> Color:
		if fade <= 0.0:
			return c
		var g: float = c.get_luminance() * 0.8 + 0.15
		return c.lerp(Color(g, g, g, c.a), fade)

	func poly(pts: PackedVector2Array, fill: Color) -> void:
		var out := PackedVector2Array()
		for q: Vector2 in pts:
			out.append(at(q))
		ci.draw_colored_polygon(out, col(fill))
		out.append(out[0])
		ci.draw_polyline(out, col(INK), line_w, true)

	func circle(c: Vector2, r: float, fill: Color) -> void:
		var pc: Vector2 = at(c)
		var pr: float = r * rect.size.x
		ci.draw_circle(pc, pr + line_w * 0.5, col(INK))
		ci.draw_circle(pc, maxf(pr - line_w * 0.5, 0.5), col(fill))

	func line(a: Vector2, b: Vector2, width: float, c: Color) -> void:
		var w: float = width * rect.size.x
		ci.draw_line(at(a), at(b), col(INK), w + line_w * 1.6, true)
		ci.draw_line(at(a), at(b), col(c), w, true)

	func thin(a: Vector2, b: Vector2, c: Color = INK) -> void:
		ci.draw_line(at(a), at(b), col(c), line_w * 0.8, true)

	func box(center: Vector2, size: Vector2, fill: Color) -> void:
		var h: Vector2 = size * 0.5
		poly(PackedVector2Array([center - h, center + Vector2(h.x, -h.y), center + h,
				center + Vector2(-h.x, h.y)]), fill)

	func arc(c: Vector2, r: float, from_deg: float, to_deg: float, width: float, color: Color) -> void:
		var pts := PackedVector2Array()
		var n: int = 16
		for i: int in n + 1:
			var a: float = deg_to_rad(lerpf(from_deg, to_deg, float(i) / float(n)))
			pts.append(at(c + Vector2(cos(a), sin(a)) * r))
		var w: float = width * rect.size.x
		ci.draw_polyline(pts, col(INK), w + line_w * 1.6, true)
		ci.draw_polyline(pts, col(color), w, true)


# =============================================================================
# The icons
# =============================================================================

static func _hand(p: Pen, c: Vector2, s: float) -> void:
	# A cartoon mitt: palm, thumb and three fingers.
	for i: int in 3:
		var x: float = c.x - 0.12 * s + float(i) * 0.12 * s
		p.poly(PackedVector2Array([Vector2(x - 0.05 * s, c.y), Vector2(x - 0.05 * s, c.y - 0.26 * s),
				Vector2(x, c.y - 0.31 * s), Vector2(x + 0.05 * s, c.y - 0.26 * s), Vector2(x + 0.05 * s, c.y)]), SKIN)
	p.poly(PackedVector2Array([c + Vector2(0.13, 0.0) * s, c + Vector2(0.28, -0.12) * s,
			c + Vector2(0.31, -0.06) * s, c + Vector2(0.18, 0.1) * s]), SKIN)
	p.circle(c + Vector2(0.0, 0.08) * s, 0.17 * s, SKIN)


static func _hands(p: Pen) -> void:
	_hand(p, Vector2(0.48, 0.6), 1.15)


static func _stick(p: Pen) -> void:
	p.line(Vector2(0.18, 0.86), Vector2(0.74, 0.3), 0.07, WOOD)
	p.line(Vector2(0.12, 0.92), Vector2(0.26, 0.78), 0.1, RED)
	# The pincer jaws.
	p.poly(PackedVector2Array([Vector2(0.7, 0.3), Vector2(0.9, 0.06), Vector2(0.94, 0.12), Vector2(0.77, 0.34)]), RED)
	p.poly(PackedVector2Array([Vector2(0.74, 0.27), Vector2(0.92, 0.22), Vector2(0.9, 0.3), Vector2(0.76, 0.33)]), RED)
	p.circle(Vector2(0.73, 0.31), 0.05, GOLD)


static func _net(p: Pen) -> void:
	p.line(Vector2(0.14, 0.9), Vector2(0.46, 0.52), 0.06, WOOD)
	p.circle(Vector2(0.62, 0.36), 0.26, NET)
	for i: int in 5:
		var k: float = -0.18 + float(i) * 0.09
		p.thin(Vector2(0.62 + k, 0.16), Vector2(0.62 + k, 0.56), Color("b9a57a"))
		p.thin(Vector2(0.42, 0.36 + k), Vector2(0.82, 0.36 + k), Color("b9a57a"))
	p.arc(Vector2(0.62, 0.36), 0.26, 0.0, 360.0, 0.05, BLUE)


static func _crane(p: Pen) -> void:
	p.box(Vector2(0.3, 0.9), Vector2(0.4, 0.08), STEEL_DARK)
	p.line(Vector2(0.3, 0.88), Vector2(0.3, 0.32), 0.09, ORANGE)
	p.line(Vector2(0.24, 0.34), Vector2(0.86, 0.14), 0.07, ORANGE)
	p.thin(Vector2(0.82, 0.16), Vector2(0.82, 0.56))
	# The claw.
	p.circle(Vector2(0.82, 0.58), 0.05, STEEL)
	p.line(Vector2(0.82, 0.6), Vector2(0.72, 0.76), 0.035, STEEL)
	p.line(Vector2(0.82, 0.6), Vector2(0.92, 0.76), 0.035, STEEL)
	p.box(Vector2(0.27, 0.3), Vector2(0.14, 0.12), CREAM)


static func _magnet(p: Pen) -> void:
	p.arc(Vector2(0.5, 0.42), 0.24, 180.0, 360.0, 0.16, RED)
	p.line(Vector2(0.26, 0.42), Vector2(0.26, 0.74), 0.16, RED)
	p.line(Vector2(0.74, 0.42), Vector2(0.74, 0.74), 0.16, RED)
	p.box(Vector2(0.26, 0.8), Vector2(0.16, 0.12), CREAM)
	p.box(Vector2(0.74, 0.8), Vector2(0.16, 0.12), CREAM)
	# Zap lines.
	p.thin(Vector2(0.12, 0.92), Vector2(0.04, 0.98), GOLD_DARK)
	p.thin(Vector2(0.88, 0.92), Vector2(0.96, 0.98), GOLD_DARK)


static func _vacuum(p: Pen) -> void:
	p.arc(Vector2(0.2, 0.62), 0.2, 90.0, 300.0, 0.08, STEEL_DARK)
	p.poly(PackedVector2Array([Vector2(0.3, 0.42), Vector2(0.62, 0.3), Vector2(0.9, 0.16),
			Vector2(0.94, 0.4), Vector2(0.64, 0.42), Vector2(0.34, 0.54)]), YELLOW)
	p.line(Vector2(0.92, 0.16), Vector2(0.94, 0.4), 0.05, INK)
	for i: int in 3:
		var y: float = 0.22 + float(i) * 0.08
		p.thin(Vector2(0.98, y), Vector2(1.0 + 0.02, y + 0.02), BLUE)


static func _pockets(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.18, 0.2), Vector2(0.82, 0.2), Vector2(0.78, 0.74),
			Vector2(0.5, 0.9), Vector2(0.22, 0.74)]), Color("4f86c6"))
	p.poly(PackedVector2Array([Vector2(0.18, 0.2), Vector2(0.82, 0.2), Vector2(0.76, 0.38),
			Vector2(0.24, 0.38)]), Color("3a6aa3"))
	p.circle(Vector2(0.5, 0.31), 0.04, GOLD)
	p.thin(Vector2(0.3, 0.5), Vector2(0.7, 0.5), CREAM)
	# A bottle peeking out.
	p.box(Vector2(0.64, 0.12), Vector2(0.1, 0.18), Color("9fdcff"))


static func _arms(p: Pen) -> void:
	p.line(Vector2(0.1, 0.8), Vector2(0.7, 0.4), 0.1, SKIN)
	for i: int in 3:
		var f: float = 0.25 + float(i) * 0.17
		p.thin(Vector2(0.1, 0.8).lerp(Vector2(0.7, 0.4), f) + Vector2(-0.03, -0.05),
				Vector2(0.1, 0.8).lerp(Vector2(0.7, 0.4), f) + Vector2(0.03, 0.05), SKIN_DARK)
	_hand(p, Vector2(0.78, 0.36), 0.62)
	p.line(Vector2(0.12, 0.2), Vector2(0.52, 0.2), 0.02, TEAL)
	p.poly(PackedVector2Array([Vector2(0.52, 0.13), Vector2(0.62, 0.2), Vector2(0.52, 0.27)]), TEAL)


static func _quick(p: Pen) -> void:
	p.circle(Vector2(0.56, 0.54), 0.32, CREAM)
	p.thin(Vector2(0.56, 0.54), Vector2(0.56, 0.32))
	p.thin(Vector2(0.56, 0.54), Vector2(0.72, 0.6))
	p.box(Vector2(0.56, 0.17), Vector2(0.14, 0.07), RED)
	for i: int in 3:
		var y: float = 0.4 + float(i) * 0.14
		p.line(Vector2(0.06, y), Vector2(0.18, y), 0.025, TEAL)


static func _gears(p: Pen) -> void:
	for g: int in 2:
		var c: Vector2 = Vector2(0.38, 0.6) if g == 0 else Vector2(0.7, 0.32)
		var r: float = 0.24 if g == 0 else 0.17
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0 + float(g) * 0.3
			p.box(c + Vector2(cos(a), sin(a)) * r, Vector2(0.09, 0.09), STEEL)
		p.circle(c, r, STEEL if g == 0 else ORANGE)
		p.circle(c, r * 0.35, STEEL_DARK)


static func _coins(p: Pen) -> void:
	for i: int in 3:
		p.circle(Vector2(0.32 + float(i) * 0.06, 0.78 - float(i) * 0.12), 0.18, GOLD)
	p.circle(Vector2(0.66, 0.4), 0.24, GOLD)
	p.circle(Vector2(0.66, 0.4), 0.14, YELLOW)
	p.thin(Vector2(0.88, 0.12), Vector2(0.96, 0.04), GOLD_DARK)
	p.thin(Vector2(0.92, 0.2), Vector2(1.0, 0.18), GOLD_DARK)


static func _hopper(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.12, 0.2), Vector2(0.88, 0.2), Vector2(0.62, 0.56),
			Vector2(0.38, 0.56)]), Color("c8643b"))
	p.box(Vector2(0.5, 0.74), Vector2(0.44, 0.34), Color("9a4a2a"))
	p.circle(Vector2(0.5, 0.74), 0.08, Color("6be0c8"))
	p.box(Vector2(0.4, 0.12), Vector2(0.12, 0.14), Color("9fdcff"))
	p.box(Vector2(0.6, 0.1), Vector2(0.1, 0.1), RED)


static func _sail(p: Pen) -> void:
	p.line(Vector2(0.3, 0.92), Vector2(0.3, 0.08), 0.05, WOOD_DARK)
	p.poly(PackedVector2Array([Vector2(0.34, 0.1), Vector2(0.86, 0.78), Vector2(0.34, 0.78)]), SAIL)
	p.thin(Vector2(0.34, 0.44), Vector2(0.6, 0.44), Color("e9dcc0"))
	p.poly(PackedVector2Array([Vector2(0.3, 0.06), Vector2(0.12, 0.1), Vector2(0.3, 0.16)]), RED)
	for i: int in 3:
		var y: float = 0.3 + float(i) * 0.15
		p.line(Vector2(0.9, y), Vector2(1.0, y), 0.02, TEAL)


static func _boat(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.04, 0.6), Vector2(0.96, 0.6), Vector2(0.8, 0.86),
			Vector2(0.2, 0.86)]), Color("2f74b5"))
	p.poly(PackedVector2Array([Vector2(0.04, 0.6), Vector2(0.96, 0.6), Vector2(0.92, 0.68),
			Vector2(0.08, 0.68)]), CREAM)
	p.line(Vector2(0.48, 0.6), Vector2(0.48, 0.1), 0.04, WOOD_DARK)
	p.poly(PackedVector2Array([Vector2(0.52, 0.12), Vector2(0.84, 0.54), Vector2(0.52, 0.54)]), SAIL)
	p.box(Vector2(0.26, 0.5), Vector2(0.22, 0.18), CREAM)
	p.line(Vector2(0.0, 0.94), Vector2(1.0, 0.94), 0.04, WATER)


static func _belt(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.08, 0.62), Vector2(0.92, 0.42), Vector2(0.92, 0.56),
			Vector2(0.08, 0.76)]), Color("3d4650"))
	for i: int in 4:
		var f: float = 0.15 + float(i) * 0.24
		var a: Vector2 = Vector2(0.08, 0.62).lerp(Vector2(0.92, 0.42), f)
		p.thin(a, a + Vector2(0.0, 0.14), STEEL)
	p.circle(Vector2(0.12, 0.72), 0.07, STEEL)
	p.circle(Vector2(0.88, 0.52), 0.07, STEEL)
	p.box(Vector2(0.36, 0.48), Vector2(0.14, 0.14), Color("9fdcff"))
	p.box(Vector2(0.62, 0.38), Vector2(0.12, 0.16), RED)
	p.line(Vector2(0.3, 0.88), Vector2(0.3, 0.74), 0.05, TEAL)
	p.line(Vector2(0.72, 0.88), Vector2(0.72, 0.6), 0.05, TEAL)


static func _lock(p: Pen) -> void:
	p.arc(Vector2(0.5, 0.42), 0.18, 180.0, 360.0, 0.08, STEEL_DARK)
	p.box(Vector2(0.5, 0.64), Vector2(0.52, 0.4), GOLD)
	p.circle(Vector2(0.5, 0.6), 0.06, INK)
	p.thin(Vector2(0.5, 0.64), Vector2(0.5, 0.74))
