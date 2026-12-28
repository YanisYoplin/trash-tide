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
		# Phase 4: Eco Points, the skill chart and the Lucky Duck.
		&"eco":
			_eco(p)
		&"captain":
			_captain(p)
		&"reach":
			_arms(p)
		&"crit":
			_crit(p)
		&"whirlpool":
			_whirlpool(p)
		&"combo":
			_combo(p)
		&"grinder":
			_grinder(p)
		&"helm":
			_helm(p)
		&"ram":
			_ram(p)
		&"wind":
			_wind(p)
		&"drone":
			_drone(p)
		&"sticky":
			_sticky(p)
		&"moon":
			_moon(p)
		&"chat":
			_chat(p)
		&"shield":
			_shield(p)
		&"heart":
			_heart(p)
		&"star":
			_star_icon(p)
		&"duck":
			_duck(p)
		&"booms":
			_booms(p)
		&"charges":
			_charges(p)
		&"laser":
			_laser(p)
		&"storm_coil":
			p.circle(Vector2(0.5, 0.5), 0.43, Color("285282"))
			p.arc(Vector2(0.5, 0.5), 0.34, 30.0, 320.0, 0.055, WATER)
			p.poly(PackedVector2Array([Vector2(0.53, 0.03), Vector2(0.76, 0.03), Vector2(0.55, 0.4),
					Vector2(0.8, 0.4), Vector2(0.29, 0.98), Vector2(0.42, 0.57), Vector2(0.19, 0.57)]), GOLD)
		&"cutter":
			_cutter(p)
		&"wake_net":
			_wake_net(p)
		&"echo":
			_echo(p)
		&"shredder":
			_recycler_icon(p, Color("3f9e5a"), Color("ffd23f"))
		&"steam":
			_recycler_icon(p, Color("c8432f"), Color("ff8a2b"))
		&"plasma":
			_recycler_icon(p, Color("f2f6f8"), Color("c45cff"))
		&"black_hole":
			_black_hole(p)
		&"barge":
			_ship(p, Color("2a7d8c"), Color("ffcf3f"), 1, 1, 0)
		&"clipper":
			_ship(p, Color("2e6b4f"), Color("f1c84c"), 2, 1, 0)
		&"mothership":
			_ship(p, Color("f6f7f2"), Color("2fb5a8"), 2, 2, 1)
		&"tidebreaker":
			_ship(p, Color("d9472f"), Color("2b2a33"), 2, 2, 0)
		&"ark":
			_ship(p, Color("24527a"), Color("f1c84c"), 3, 3, 2)
		&"sentinel":
			_ship(p, Color("166459"), Color("ff9743"), 2, 3, 1)
		&"horizon":
			_ship(p, Color("423b79"), Color("77ede4"), 3, 3, 0)
			p.poly(_star_points(Vector2(0.74, 0.2), 4, 0.16, 0.06, 0.0), GOLD)
		&"crew":
			_crew(p)
		&"sonar":
			_sonar(p)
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


# --- Phase 4 ----------------------------------------------------------------

const LEAF := Color("5cbf4a")
const LEAF_DARK := Color("2f8a3a")
const NAVY := Color("23365e")
const PINK := Color("f06a8a")
const PURPLE := Color("8a5fc4")
const GOO := Color("7ad65a")


## A point on a star: `points` tips, radius r (tips) and inner (valleys).
static func _star_points(c: Vector2, points: int, r: float, inner: float, turn: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in points * 2:
		var a: float = turn + PI * float(i) / float(points)
		var rr: float = r if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


## The Eco Point: a fresh green leaf.
static func _eco(p: Pen) -> void:
	var pts := PackedVector2Array()
	for i: int in 13:
		var t: float = float(i) / 12.0
		var along: Vector2 = Vector2(0.2, 0.82).lerp(Vector2(0.86, 0.14), t)
		var bulge: float = sin(t * PI) * 0.22
		pts.append(along + Vector2(0.7, 0.7) * bulge)
	for i: int in range(11, 0, -1):
		var t: float = float(i) / 12.0
		var along: Vector2 = Vector2(0.2, 0.82).lerp(Vector2(0.86, 0.14), t)
		var bulge: float = sin(t * PI) * 0.22
		pts.append(along - Vector2(0.7, 0.7) * bulge)
	p.poly(pts, LEAF)
	p.thin(Vector2(0.22, 0.8), Vector2(0.8, 0.2), LEAF_DARK)
	for i: int in 3:
		var a: Vector2 = Vector2(0.22, 0.8).lerp(Vector2(0.8, 0.2), 0.3 + float(i) * 0.18)
		p.thin(a, a + Vector2(0.12, 0.04), LEAF_DARK)
		p.thin(a, a + Vector2(-0.04, -0.12), LEAF_DARK)
	p.line(Vector2(0.1, 0.92), Vector2(0.22, 0.8), 0.035, WOOD_DARK)


## Two deckhands in matching striped watch caps.
static func _crew(p: Pen) -> void:
	for i: int in 2:
		var x: float = 0.28 + float(i) * 0.44
		var coat: Color = TEAL if i == 0 else ORANGE
		p.box(Vector2(x, 0.74), Vector2(0.43, 0.3), coat)
		p.circle(Vector2(x, 0.46), 0.21, SKIN if i == 0 else SKIN_DARK)
		p.circle(Vector2(x, 0.29), 0.17, coat)
		p.box(Vector2(x, 0.34), Vector2(0.42, 0.1), CREAM)
		for side: float in [-1.0, 1.0]:
			p.circle(Vector2(x + side * 0.075, 0.48), 0.022, INK)


## The Captain: a sea captain's cap with a gold badge.
static func _captain(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.12, 0.5), Vector2(0.2, 0.26), Vector2(0.5, 0.18),
			Vector2(0.8, 0.26), Vector2(0.88, 0.5)]), CREAM)
	p.box(Vector2(0.5, 0.56), Vector2(0.76, 0.14), NAVY)
	p.poly(PackedVector2Array([Vector2(0.16, 0.62), Vector2(0.84, 0.62), Vector2(0.74, 0.8),
			Vector2(0.26, 0.8)]), Color("1a1f2e"))
	p.circle(Vector2(0.5, 0.42), 0.1, GOLD)
	p.thin(Vector2(0.5, 0.36), Vector2(0.5, 0.48), GOLD_DARK)
	p.thin(Vector2(0.44, 0.45), Vector2(0.56, 0.45), GOLD_DARK)
	p.line(Vector2(0.2, 0.56), Vector2(0.8, 0.56), 0.02, GOLD)


## A CRIT: a gold starburst with a red heart in it.
static func _crit(p: Pen) -> void:
	p.poly(_star_points(Vector2(0.5, 0.5), 8, 0.44, 0.24, -PI * 0.5), GOLD)
	p.poly(_star_points(Vector2(0.5, 0.5), 8, 0.26, 0.15, -PI * 0.5 + PI / 8.0), ORANGE)
	p.box(Vector2(0.5, 0.44), Vector2(0.07, 0.18), CREAM)
	p.circle(Vector2(0.5, 0.62), 0.04, CREAM)


## A whirlpool: a blue spiral.
static func _whirlpool(p: Pen) -> void:
	p.circle(Vector2(0.5, 0.5), 0.42, WATER)
	var prev := Vector2(0.5, 0.5)
	for i: int in 40:
		var t: float = float(i) / 39.0
		var a: float = t * TAU * 2.4
		var q: Vector2 = Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.03 + t * 0.34)
		if i > 0:
			p.ci.draw_line(p.at(prev), p.at(q), p.col(BLUE), p.line_w * 1.6, true)
		prev = q
	p.circle(Vector2(0.5, 0.5), 0.06, Color("1f4f8a"))


## The combo: a flame.
static func _combo(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.5, 0.06), Vector2(0.66, 0.3), Vector2(0.76, 0.24),
			Vector2(0.84, 0.56), Vector2(0.74, 0.82), Vector2(0.5, 0.94), Vector2(0.26, 0.82),
			Vector2(0.16, 0.56), Vector2(0.28, 0.34), Vector2(0.36, 0.42)]), ORANGE)
	p.poly(PackedVector2Array([Vector2(0.5, 0.4), Vector2(0.64, 0.6), Vector2(0.62, 0.8),
			Vector2(0.5, 0.88), Vector2(0.38, 0.8), Vector2(0.36, 0.62)]), YELLOW)


## The Golden Grinder: a gold gear with a coin.
static func _grinder(p: Pen) -> void:
	var c := Vector2(0.46, 0.54)
	for i: int in 10:
		var a: float = TAU * float(i) / 10.0
		p.box(c + Vector2(cos(a), sin(a)) * 0.33, Vector2(0.1, 0.1), GOLD)
	p.circle(c, 0.33, GOLD)
	p.circle(c, 0.13, GOLD_DARK)
	p.circle(Vector2(0.78, 0.22), 0.14, YELLOW)
	p.thin(Vector2(0.78, 0.15), Vector2(0.78, 0.29), GOLD_DARK)


## Quick Rudder: a ship's wheel.
static func _helm(p: Pen) -> void:
	var c := Vector2(0.5, 0.5)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var d := Vector2(cos(a), sin(a))
		p.line(c, c + d * 0.42, 0.045, WOOD)
		p.circle(c + d * 0.44, 0.045, WOOD_DARK)
	p.arc(c, 0.3, 0.0, 360.0, 0.07, WOOD)
	p.circle(c, 0.1, GOLD)


## Ram Scoop: a bow bashing through trash.
static func _ram(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.06, 0.42), Vector2(0.62, 0.42), Vector2(0.82, 0.6),
			Vector2(0.62, 0.78), Vector2(0.06, 0.78)]), Color("2f74b5"))
	p.line(Vector2(0.06, 0.48), Vector2(0.64, 0.48), 0.03, CREAM)
	for i: int in 3:
		var a: float = deg_to_rad(-50.0 + float(i) * 50.0)
		var d := Vector2(cos(a), sin(a))
		p.line(Vector2(0.86, 0.6) + d * 0.06, Vector2(0.86, 0.6) + d * 0.14, 0.03, GOLD)
	p.box(Vector2(0.86, 0.26), Vector2(0.1, 0.14), Color("9fdcff"))
	p.box(Vector2(0.72, 0.16), Vector2(0.1, 0.1), RED)


## Wind: three curly gusts.
static func _wind(p: Pen) -> void:
	for i: int in 3:
		var y: float = 0.28 + float(i) * 0.22
		var x0: float = 0.08 + float(i % 2) * 0.1
		var x1: float = 0.66 - float(i) * 0.06
		p.line(Vector2(x0, y), Vector2(x1, y), 0.045, CREAM)
		p.arc(Vector2(x1, y - 0.08), 0.08, 90.0, 360.0, 0.045, CREAM)


## A cleaner drone: four rotors and a little claw.
static func _drone(p: Pen) -> void:
	p.line(Vector2(0.18, 0.3), Vector2(0.82, 0.3), 0.05, STEEL_DARK)
	for x: float in [0.18, 0.82]:
		p.line(Vector2(x - 0.14, 0.22), Vector2(x + 0.14, 0.22), 0.035, STEEL)
		p.line(Vector2(x, 0.3), Vector2(x, 0.22), 0.03, STEEL_DARK)
	p.box(Vector2(0.5, 0.42), Vector2(0.34, 0.2), YELLOW)
	p.circle(Vector2(0.5, 0.42), 0.06, Color("6be0c8"))
	p.line(Vector2(0.5, 0.52), Vector2(0.4, 0.74), 0.03, STEEL_DARK)
	p.line(Vector2(0.5, 0.52), Vector2(0.6, 0.74), 0.03, STEEL_DARK)
	p.box(Vector2(0.5, 0.86), Vector2(0.16, 0.12), RED)


## Sticky Hull: a hull dripping green goo.
static func _sticky(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.06, 0.3), Vector2(0.94, 0.3), Vector2(0.78, 0.62),
			Vector2(0.22, 0.62)]), Color("2f74b5"))
	p.poly(PackedVector2Array([Vector2(0.18, 0.5), Vector2(0.82, 0.5), Vector2(0.78, 0.62),
			Vector2(0.22, 0.62)]), GOO)
	for x: float in [0.3, 0.52, 0.7]:
		p.line(Vector2(x, 0.6), Vector2(x, 0.74 + x * 0.1), 0.05, GOO)
		p.circle(Vector2(x, 0.78 + x * 0.1), 0.045, GOO)
	p.box(Vector2(0.4, 0.2), Vector2(0.12, 0.16), Color("9fdcff"))


## Night Shift: a crescent moon and stars.
static func _moon(p: Pen) -> void:
	var pts := PackedVector2Array()
	for i: int in 17:
		var a: float = deg_to_rad(lerpf(60.0, 300.0, float(i) / 16.0))
		pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.38)
	for i: int in 17:
		var a: float = deg_to_rad(lerpf(290.0, 70.0, float(i) / 16.0))
		pts.append(Vector2(0.66, 0.5) + Vector2(cos(a), sin(a)) * 0.3)
	p.poly(pts, YELLOW)
	p.poly(_star_points(Vector2(0.8, 0.22), 4, 0.09, 0.03, 0.0), CREAM)
	p.poly(_star_points(Vector2(0.86, 0.66), 4, 0.06, 0.02, 0.0), CREAM)


## Streamer: a speech bubble.
static func _chat(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.1, 0.18), Vector2(0.9, 0.18), Vector2(0.9, 0.66),
			Vector2(0.46, 0.66), Vector2(0.24, 0.86), Vector2(0.28, 0.66), Vector2(0.1, 0.66)]), PURPLE)
	for i: int in 3:
		p.circle(Vector2(0.3 + float(i) * 0.2, 0.42), 0.055, CREAM)


static func _shield(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.5, 0.06), Vector2(0.86, 0.18), Vector2(0.82, 0.56),
			Vector2(0.5, 0.94), Vector2(0.18, 0.56), Vector2(0.14, 0.18)]), BLUE)
	p.poly(PackedVector2Array([Vector2(0.5, 0.16), Vector2(0.76, 0.25), Vector2(0.73, 0.54),
			Vector2(0.5, 0.82)]), Color("4f8fd6"))
	p.poly(_star_points(Vector2(0.5, 0.46), 5, 0.17, 0.07, -PI * 0.5), GOLD)


static func _heart(p: Pen) -> void:
	var pts := PackedVector2Array()
	for i: int in 32:
		var t: float = TAU * float(i) / 32.0
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(Vector2(0.5 + x * 0.025, 0.47 - y * 0.025))
	p.poly(pts, PINK)
	p.circle(Vector2(0.35, 0.33), 0.05, CREAM)


static func _star_icon(p: Pen) -> void:
	p.poly(_star_points(Vector2(0.5, 0.54), 5, 0.44, 0.19, -PI * 0.5), GOLD)
	p.poly(_star_points(Vector2(0.5, 0.54), 5, 0.22, 0.1, -PI * 0.5), YELLOW)


## The Lucky Duck: a golden rubber duck.
static func _duck(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.08, 0.6), Vector2(0.2, 0.52), Vector2(0.5, 0.56),
			Vector2(0.82, 0.5), Vector2(0.9, 0.62), Vector2(0.8, 0.84), Vector2(0.24, 0.86),
			Vector2(0.12, 0.76)]), GOLD)
	p.circle(Vector2(0.62, 0.34), 0.2, GOLD)
	p.poly(PackedVector2Array([Vector2(0.78, 0.36), Vector2(0.96, 0.4), Vector2(0.8, 0.48)]), ORANGE)
	p.circle(Vector2(0.66, 0.29), 0.04, INK)
	p.arc(Vector2(0.46, 0.68), 0.14, 200.0, 340.0, 0.03, GOLD_DARK)
	p.poly(_star_points(Vector2(0.24, 0.24), 4, 0.1, 0.03, 0.0), CREAM)


# =============================================================================
# Phase 5 icons
# =============================================================================

## Sweeper Booms: a boat nose with two orange float chains in a V.
## Depth Charges: a yellow barrel with hazard bands over a white splash.
static func _charges(p: Pen) -> void:
	p.circle(Vector2(0.5, 0.56), 0.44, WATER)
	for k: int in 7:
		var a: float = TAU * float(k) / 7.0
		p.circle(Vector2(0.5 + cos(a) * 0.3, 0.74 + sin(a) * 0.12), 0.1, CREAM)
	p.box(Vector2(0.5, 0.46), Vector2(0.36, 0.46), GOLD)
	p.box(Vector2(0.5, 0.34), Vector2(0.38, 0.06), Color("2b3340"))
	p.box(Vector2(0.5, 0.58), Vector2(0.38, 0.06), Color("2b3340"))
	p.box(Vector2(0.5, 0.2), Vector2(0.1, 0.08), RED)
	p.line(Vector2(0.5, 0.16), Vector2(0.62, 0.06), 0.03, ORANGE)


static func _booms(p: Pen) -> void:
	p.circle(Vector2(0.5, 0.55), 0.44, WATER)
	for s: float in [-1.0, 1.0]:
		for i: int in 5:
			var t: float = float(i) / 4.0
			var c := Vector2(0.5 + s * (0.1 + t * 0.34), 0.62 - t * 0.44)
			p.circle(c, 0.055, ORANGE)
	p.poly(PackedVector2Array([Vector2(0.5, 0.56), Vector2(0.62, 0.72), Vector2(0.62, 0.98),
			Vector2(0.38, 0.98), Vector2(0.38, 0.72)]), Color("2e6b4f"))
	p.box(Vector2(0.4, 0.28), Vector2(0.08, 0.1), RED)
	p.box(Vector2(0.58, 0.2), Vector2(0.1, 0.08), Color("9fdcff"))


## Channel Cutter: the gold leading edge of a lane of clear water.
static func _cutter(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.33, 0.12), Vector2(0.67, 0.12), Vector2(0.88, 0.9),
			Vector2(0.12, 0.9)]), TEAL)
	for side: float in [-1.0, 1.0]:
		p.line(Vector2(0.5 + side * 0.17, 0.12), Vector2(0.5 + side * 0.38, 0.9), 0.05, CREAM)
	p.poly(PackedVector2Array([Vector2(0.06, 0.46), Vector2(0.5, 0.06), Vector2(0.94, 0.46),
			Vector2(0.86, 0.59), Vector2(0.5, 0.33), Vector2(0.14, 0.59)]), GOLD)
	p.thin(Vector2(0.5, 0.49), Vector2(0.5, 0.78), CREAM)


## Two floats towing a net behind the stern.
static func _wake_net(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.12, 0.42), Vector2(0.88, 0.42), Vector2(0.72, 0.82),
			Vector2(0.5, 0.95), Vector2(0.28, 0.82)]), WATER)
	for side: float in [-1.0, 1.0]:
		p.thin(Vector2(0.5 + side * 0.24, 0.42), Vector2(0.5 - side * 0.12, 0.87), BLUE)
		p.thin(Vector2(0.5, 0.42), Vector2(0.5 + side * 0.25, 0.74), BLUE)
		p.line(Vector2(0.5, 0.12), Vector2(0.5 + side * 0.38, 0.42), 0.04, NET)
		p.circle(Vector2(0.5 + side * 0.38, 0.42), 0.09, ORANGE)
	p.box(Vector2(0.5, 0.13), Vector2(0.4, 0.14), TEAL)


## A second ping coming back to the receiver.
static func _echo(p: Pen) -> void:
	var c := Vector2(0.5, 0.5)
	p.circle(c, 0.1, GOLD)
	for angle: float in [0.0, 180.0]:
		p.arc(c, 0.25, angle - 56.0, angle + 56.0, 0.06, TEAL)
		p.arc(c, 0.43, angle - 56.0, angle + 56.0, 0.06, WATER)


## Orbital Laser: a beam from a little satellite down to a target ring.
static func _laser(p: Pen) -> void:
	p.line(Vector2(0.5, 0.2), Vector2(0.5, 0.82), 0.16, Color("7df9ff"))
	p.line(Vector2(0.5, 0.2), Vector2(0.5, 0.82), 0.07, Color("ffffff"))
	p.circle(Vector2(0.5, 0.86), 0.16, RED)
	p.circle(Vector2(0.5, 0.86), 0.1, CREAM)
	p.box(Vector2(0.5, 0.14), Vector2(0.2, 0.14), STEEL)
	p.box(Vector2(0.22, 0.14), Vector2(0.26, 0.08), BLUE)
	p.box(Vector2(0.78, 0.14), Vector2(0.26, 0.08), BLUE)


## A recycler machine in its colors, with a glowing window.
static func _recycler_icon(p: Pen, body: Color, glow: Color) -> void:
	p.poly(PackedVector2Array([Vector2(0.18, 0.16), Vector2(0.82, 0.16), Vector2(0.66, 0.42),
			Vector2(0.34, 0.42)]), STEEL_DARK)
	p.box(Vector2(0.5, 0.66), Vector2(0.6, 0.48), body)
	p.circle(Vector2(0.42, 0.66), 0.12, glow)
	p.circle(Vector2(0.42, 0.66), 0.05, CREAM)
	p.box(Vector2(0.7, 0.58), Vector2(0.08, 0.08), RED)
	p.line(Vector2(0.8, 0.84), Vector2(0.96, 0.92), 0.05, GOLD)


## The Black Hole Recycler: a dark ball in a glowing disc and brass rings.
static func _black_hole(p: Pen) -> void:
	p.poly(PackedVector2Array([Vector2(0.06, 0.56), Vector2(0.5, 0.38), Vector2(0.94, 0.5),
			Vector2(0.5, 0.7)]), Color("ffb35c"))
	p.poly(PackedVector2Array([Vector2(0.2, 0.55), Vector2(0.5, 0.45), Vector2(0.8, 0.52),
			Vector2(0.5, 0.63)]), Color("8a4dff"))
	p.circle(Vector2(0.5, 0.52), 0.17, Color("1a0f2e"))
	p.arc(Vector2(0.5, 0.52), 0.34, 0.0, 360.0, 0.03, GOLD)
	p.box(Vector2(0.5, 0.92), Vector2(0.34, 0.1), Color("3a2d4f"))


## A modern ship (Phase 5.5), side on: a raked bow on the left, the white
## deckhouse (`levels` high) and wheelhouse at the stern, `domes` greenhouse
## domes and `wings` rigid wing sails on the working deck.
static func _ship(p: Pen, hull: Color, band: Color, wings: int, levels: int, domes: int) -> void:
	var deck: float = 0.6
	var top: float = deck - 0.085 * float(levels)
	p.box(Vector2(0.81, (deck + top) * 0.5), Vector2(0.3, deck - top), CREAM)
	for lv: int in levels:
		p.box(Vector2(0.81, top + 0.085 * (float(lv) + 0.5)), Vector2(0.22, 0.03), Color("35557d"))
	p.box(Vector2(0.86, top - 0.045), Vector2(0.15, 0.09), CREAM)
	p.box(Vector2(0.86, top - 0.05), Vector2(0.11, 0.03), Color("35557d"))
	for d: int in domes:
		var cx: float = 0.3 + 0.22 * float(d)
		var dome := PackedVector2Array()
		for k: int in 9:
			var a: float = PI * float(k) / 8.0
			dome.append(Vector2(cx + cos(a) * 0.1, deck - sin(a) * 0.1))
		p.poly(dome, Color("9fe3e6"))
	for w: int in wings:
		var x: float = 0.14 + float(w) * (0.5 / maxf(float(wings), 1.0)) + (0.1 if domes > 0 else 0.14)
		p.line(Vector2(x, deck), Vector2(x, 0.06), 0.02, CREAM)
		p.poly(PackedVector2Array([Vector2(x - 0.035, 0.1), Vector2(x + 0.08, 0.1), Vector2(x + 0.07, 0.44),
				Vector2(x - 0.05, 0.44)]), SAIL)
		p.box(Vector2(x + 0.015, 0.2), Vector2(0.12, 0.035), band)
	p.poly(PackedVector2Array([Vector2(0.02, 0.54), Vector2(0.98, 0.6), Vector2(0.95, 0.86),
			Vector2(0.17, 0.86)]), hull)
	p.poly(PackedVector2Array([Vector2(0.02, 0.54), Vector2(0.98, 0.6), Vector2(0.98, 0.65),
			Vector2(0.05, 0.6)]), band)
	p.line(Vector2(0.0, 0.94), Vector2(1.0, 0.94), 0.04, WATER)


## Sonar Ping: rings spreading from a buoy.
static func _sonar(p: Pen) -> void:
	for i: int in 3:
		p.arc(Vector2(0.5, 0.62), 0.14 + float(i) * 0.13, 200.0, 340.0, 0.03, Color("7df9ff"))
	p.poly(PackedVector2Array([Vector2(0.4, 0.9), Vector2(0.6, 0.9), Vector2(0.56, 0.62),
			Vector2(0.44, 0.62)]), RED)
	p.box(Vector2(0.5, 0.76), Vector2(0.16, 0.06), CREAM)
	p.circle(Vector2(0.5, 0.58), 0.06, GOLD)
