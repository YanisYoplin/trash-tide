class_name StoryBox
extends StyleBox
## A storybook panel (spec 14.6): the usual parchment-in-a-wooden-frame box,
## plus a twisted rope running round the inside of the frame and shiny brass
## rivets in the corners. Everything is drawn in code (no image files).
##
## Use it like any style box:
##     panel.add_theme_stylebox_override(&"panel", StoryBox.make(bg, frame, 8, 22))

const ROPE_LIGHT := Color("e6c583")
const ROPE_DARK := Color("a47637")
const ROPE_INK := Color("4a2e14")
const BRASS := Color("f0bd45")
const BRASS_DARK := Color("98661a")
const BRASS_SHINE := Color("fff4cc")
const INK := Color("2b1a0e")
## Rope twists every this many pixels.
const TWIST_GAP: float = 7.0
## Points on each rounded corner of the rope.
const CORNER_STEPS: int = 7

## The frame, parchment and drop shadow underneath (a normal flat box).
var base: StyleBoxFlat
var frame_width: float = 6.0
var corner_radius: float = 16.0
var rope_width: float = 7.0
## Gap between the frame's inner edge and the rope (pixels).
var rope_gap: float = 3.0
var show_rope: bool = true
var rivet_radius: float = 5.5

# The rope's shape only changes when the panel's size does, so it is cached.
var _cached_rect := Rect2()
var _path := PackedVector2Array()
var _twists := PackedVector2Array()
var _rivets := PackedVector2Array()


## A storybook box: `bg` inside, a `frame` colored border `frame_w` wide.
static func make(bg: Color, frame: Color, frame_w: int = 6, radius: int = 16,
		rope: bool = true) -> StoryBox:
	var s := StoryBox.new()
	s.base = UiTheme.panel_box(bg, frame, frame_w, radius)
	s.frame_width = float(frame_w)
	s.corner_radius = float(radius)
	s.show_rope = rope
	var margin: float = s.base.content_margin_left
	if rope:
		margin = maxf(margin, s.frame_width + s.rope_gap + s.rope_width + 8.0)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if base == null:
		return
	base.draw(to_canvas_item, rect)
	if rect != _cached_rect:
		_rebuild(rect)
	if show_rope and _path.size() > 2:
		# Ink outline, then the rope, then its dark twists.
		RenderingServer.canvas_item_add_polyline(to_canvas_item, _path, [ROPE_INK], rope_width + 3.0, true)
		RenderingServer.canvas_item_add_polyline(to_canvas_item, _path, [ROPE_LIGHT], rope_width, true)
		if _twists.size() >= 2:
			RenderingServer.canvas_item_add_multiline(to_canvas_item, _twists, [ROPE_DARK], 2.0, true)
	for c: Vector2 in _rivets:
		RenderingServer.canvas_item_add_circle(to_canvas_item, c, rivet_radius + 1.5, INK, true)
		RenderingServer.canvas_item_add_circle(to_canvas_item, c, rivet_radius, BRASS_DARK, true)
		RenderingServer.canvas_item_add_circle(to_canvas_item, c + Vector2(-0.8, -0.9), rivet_radius * 0.78, BRASS, true)
		RenderingServer.canvas_item_add_circle(to_canvas_item, c + Vector2(-1.6, -1.7), rivet_radius * 0.3, BRASS_SHINE, true)


## Works out the rope's path, its twist marks and where the rivets go.
func _rebuild(rect: Rect2) -> void:
	_cached_rect = rect
	_path.clear()
	_twists.clear()
	_rivets.clear()
	var inset: float = frame_width + rope_gap + rope_width * 0.5
	var r: Rect2 = rect.grow(-inset)
	if r.size.x < 8.0 or r.size.y < 8.0:
		return
	var rad: float = clampf(corner_radius - inset * 0.6, 3.0, minf(r.size.x, r.size.y) * 0.5)
	# Corner centers clockwise from the top-left, and the angle each arc starts at.
	var centers: Array[Vector2] = [
		r.position + Vector2(rad, rad),
		Vector2(r.end.x - rad, r.position.y + rad),
		r.end - Vector2(rad, rad),
		Vector2(r.position.x + rad, r.end.y - rad),
	]
	for k: int in 4:
		var start: float = PI + float(k) * PI * 0.5
		for s: int in CORNER_STEPS + 1:
			var a: float = start + float(s) / float(CORNER_STEPS) * PI * 0.5
			_path.append(centers[k] + Vector2(cos(a), sin(a)) * rad)
	_path.append(_path[0])
	# Twists: short slanted strokes across the rope, evenly spaced along it.
	var carry: float = 0.0
	var hw: float = rope_width * 0.5
	for i: int in _path.size() - 1:
		var a: Vector2 = _path[i]
		var b: Vector2 = _path[i + 1]
		var seg: float = a.distance_to(b)
		if seg < 1e-3:
			continue
		var t: Vector2 = (b - a) / seg
		var n := Vector2(-t.y, t.x)
		var d: float = TWIST_GAP - carry
		while d <= seg:
			var p: Vector2 = a + t * d
			_twists.append(p + n * hw * 0.85 - t * hw * 0.6)
			_twists.append(p - n * hw * 0.85 + t * hw * 0.6)
			d += TWIST_GAP
		carry = seg - (d - TWIST_GAP)
	# Brass rivets in the frame's four corners.
	var f: float = frame_width * 0.5 + corner_radius * 0.3
	_rivets.append(rect.position + Vector2(f, f))
	_rivets.append(Vector2(rect.end.x - f, rect.position.y + f))
	_rivets.append(rect.end - Vector2(f, f))
	_rivets.append(Vector2(rect.position.x + f, rect.end.y - f))
