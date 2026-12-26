class_name SeaChart
extends Control
## The sea chart itself (spec section 11): compass-rose medallions joined by
## hand-drawn dotted routes, on top of the parchment shader. Drag to pan,
## scroll to zoom, click a glowing stop to buy it.
##
##   locked     faded ink (no route leads here yet)
##   blocked    faded ink + a padlock (needs a part of the game you don't have)
##   available  a glowing gold outline (brighter when you can afford it)
##   owned      full branch color; its route is inked in like a pen drawing it
##
## Everything is drawn in _draw() with plain shapes, in "chart units" mapped
## to the screen by pan and zoom.

signal hovered(node: SkillNodeDef)
signal buy_requested(node: SkillNodeDef)
## The view moved (the screen keeps the parchment in step).
signal view_changed()

const INK := Color("2b1a0e")
const GOLD := Color("ffc93c")
const GOLD_DARK := Color("c98a18")
const PAPER := Color("fbefd0")
const RED := Color("c2412c")
## Medallion sizes (chart units).
const RADIUS: Array[float] = [64.0, 32.0, 42.0, 54.0]
## Compass points around each kind of medallion.
const POINTS: Array[int] = [16, 4, 8, 16]
const DOT_SPACING: float = 15.0
const MIN_ZOOM: float = 0.45
const MAX_ZOOM: float = 1.7
const DRAG_START_PX: float = 6.0
## Keep the pad ring just beyond the medallion points and price.
const RING_SCALE: float = 1.6
const INK_DRAW_SECONDS: float = 0.8
const SPLASH_SECONDS: float = 0.9
const SPLASH_BLOTS: int = 14
const BOUNCE_SECONDS: float = 0.45
const LABEL_RADIUS: float = 600.0
## Extra distance for branch names left and right of the middle (chart units).
const LABEL_SIDE_ROOM: float = 85.0

var tree: SkillTreeDef
var pan := Vector2.ZERO
var zoom: float = 1.0
## Is the Captain allowed to buy (the screen checks Eco Points)?
var has_feature: Callable

## Native controller focus is independent of the mouse's last location.
var pad_stop: SkillNodeDef
# A virtual cursor sends local mouse events without moving the OS pointer.
var hover_position: Vector2
var _hover: SkillNodeDef
var _time: float = 0.0
var _dragging: bool = false
var _press_at := Vector2.ZERO
var _pressed: bool = false
# Route ink-in progress (node id -> 0..1) and purchase bounces (id -> seconds).
var _ink: Dictionary[StringName, float] = {}
var _bounce: Dictionary[StringName, float] = {}
var _shake: Dictionary[StringName, float] = {}
# Ink splashes: x, y (chart), age, branch.
var _splashes: Array[Vector4] = []
var _font: Font
var _body: Font
var _pill_box: StyleBoxFlat


func setup(skill_tree: SkillTreeDef, feature_check: Callable) -> void:
	tree = skill_tree
	has_feature = feature_check
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_font = UiTheme.display_font()
	_body = UiTheme.body_font(800)


## Centers the chart and zooms so the whole tree fits.
func fit(area: Rect2 = Rect2()) -> void:
	var r: float = tree.chart_radius if tree != null else 640.0
	var room: Rect2 = area if area.has_area() else Rect2(Vector2.ZERO, size)
	zoom = clampf(minf(room.size.x, room.size.y) / (r * 2.0 + 60.0), MIN_ZOOM, MAX_ZOOM)
	# The controller's inspection card stays open. Center the routes in
	# the space beside it, rather than hiding one branch behind the card.
	pan = (size * 0.5 - room.get_center()) / zoom
	view_changed.emit()
	queue_redraw()


func to_screen(c: Vector2) -> Vector2:
	return size * 0.5 + (c - pan) * zoom


func to_chart(s: Vector2) -> Vector2:
	return (s - size * 0.5) / zoom + pan


## The stop under a screen point (or null).
func node_at(s: Vector2) -> SkillNodeDef:
	if tree == null:
		return null
	var c: Vector2 = to_chart(s)
	for n: SkillNodeDef in tree.nodes:
		if c.distance_to(n.chart_position) <= RADIUS[int(n.kind)] * 1.1:
			return n
	return null


## Celebrates a purchase: ink splash, a bounce, and the route inks itself in.
func bought(n: SkillNodeDef) -> void:
	_ink[n.id] = 0.0
	_bounce[n.id] = 0.0
	_splashes.append(Vector4(n.chart_position.x, n.chart_position.y, 0.0, float(int(n.branch))))


## A "no" wiggle (not enough Eco Points, or locked).
func refuse(n: SkillNodeDef) -> void:
	_shake[n.id] = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	for k: StringName in _ink.keys():
		_ink[k] += delta / INK_DRAW_SECONDS
		if _ink[k] >= 1.0:
			_ink.erase(k)
	for k: StringName in _bounce.keys():
		_bounce[k] += delta
		if _bounce[k] >= BOUNCE_SECONDS:
			_bounce.erase(k)
	for k: StringName in _shake.keys():
		_shake[k] += delta
		if _shake[k] >= 0.3:
			_shake.erase(k)
	var i: int = _splashes.size() - 1
	while i >= 0:
		_splashes[i].z += delta
		if _splashes[i].z >= SPLASH_SECONDS:
			_splashes.remove_at(i)
		i -= 1
	queue_redraw()


# =============================================================================
# Input: pan, zoom, hover, click
# =============================================================================

## Choose the nearest stop in a 90-degree wedge. A straight line wins
## over a diagonal of the same length. Include locked stops for inspection.
func neighbor(start: SkillNodeDef, direction: Vector2) -> SkillNodeDef:
	var best: SkillNodeDef = start
	var best_score: float = INF
	for n: SkillNodeDef in tree.nodes:
		var offset: Vector2 = n.chart_position - start.chart_position
		var forward: float = offset.dot(direction)
		if forward <= 0.0 or absf(offset.cross(direction)) > forward:
			continue
		var score: float = offset.length_squared() / forward
		if score < best_score:
			best = n
			best_score = score
	return best


## The routes are numbered clockwise, starting at the top of the chart.
func next_branch(step: int) -> SkillNodeDef:
	var count: int = tree.branch_names.size() - 1
	if pad_stop == null or count <= 0:
		return pad_stop
	var branch: int = int(pad_stop.branch)
	if branch == 0:
		branch = count if step < 0 else 1
	else:
		branch = 1 + posmod(branch - 1 + step, count)
	for n: SkillNodeDef in tree.nodes:
		if int(n.branch) == branch and n.requires.has(&"captain"):
			return n
	return pad_stop


func focus_stop(n: SkillNodeDef, safe_area: Rect2 = Rect2()) -> void:
	pad_stop = n
	_hover = null
	_pressed = false
	_dragging = false
	queue_redraw()
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if n == null or not safe_area.has_area():
		return
	# Pan only when needed. Leave room at the top for the header, at the
	# bottom for hints, and on the right for the fixed inspection panel.
	var here: Vector2 = to_screen(n.chart_position)
	var margin: float = RADIUS[int(n.kind)] * zoom * RING_SCALE + 12.0
	var inset: Rect2 = safe_area.grow(-margin)
	var shift: Vector2 = here - here.clamp(inset.position, inset.end.max(inset.position))
	if not shift.is_zero_approx():
		pan_by(shift / zoom)


func _gui_input(event: InputEvent) -> void:
	if pad_stop != null:
		return # Stray mouse motion must not replace the selected stop.
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var k: float = 1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12
				zoom_at(mb.position, zoom * k)
			accept_event()
			return
		if mb.pressed:
			_pressed = true
			_dragging = false
			_press_at = mb.position
		else:
			if _pressed and not _dragging and mb.button_index == MOUSE_BUTTON_LEFT:
				var n: SkillNodeDef = node_at(mb.position)
				if n != null:
					buy_requested.emit(n)
			_pressed = false
			_dragging = false
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		hover_position = mm.position
		if _pressed and mm.button_mask != 0:
			if not _dragging and mm.position.distance_to(_press_at) > DRAG_START_PX:
				_dragging = true
			if _dragging:
				pan_by(-mm.relative / zoom)
		var n: SkillNodeDef = null if _dragging else node_at(mm.position)
		if n != _hover:
			_hover = n
			hovered.emit(n)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if n != null else (
				Control.CURSOR_DRAG if _dragging else Control.CURSOR_ARROW)
		accept_event()


## Zooms so the chart point under `screen_point` stays put.
func zoom_at(screen_point: Vector2, next: float) -> void:
	var before: Vector2 = to_chart(screen_point)
	zoom = clampf(next, MIN_ZOOM, MAX_ZOOM)
	pan += before - to_chart(screen_point)
	_clamp_pan()


func pan_by(chart_delta: Vector2) -> void:
	pan += chart_delta
	_clamp_pan()


func _clamp_pan() -> void:
	var r: float = tree.chart_radius if tree != null else 640.0
	if pan.length() > r:
		pan = pan.normalized() * r
	view_changed.emit()
	queue_redraw()


# =============================================================================
# Drawing
# =============================================================================

func _draw() -> void:
	if tree == null:
		return
	_draw_compass_rose()
	_draw_branch_labels()
	for n: SkillNodeDef in tree.nodes:
		for r: StringName in n.requires:
			var from: SkillNodeDef = tree.find(r)
			if from != null:
				_draw_route(from, n)
	for s: Vector4 in _splashes:
		_draw_splash(s, false)
	if pad_stop != null:
		# Keep the ring behind the price and distinct from the gold glow.
		var center: Vector2 = to_screen(pad_stop.chart_position)
		var radius: float = RADIUS[int(pad_stop.kind)] * zoom * RING_SCALE + 4.0
		draw_arc(center, radius, 0.0, TAU, 64, INK, 9.0, true)
		draw_arc(center, radius, 0.0, TAU, 64, UiTheme.TEAL, 5.0, true)
	for n: SkillNodeDef in tree.nodes:
		_draw_medallion(n)
	for s: Vector4 in _splashes:
		_draw_splash(s, true)


## A big, faint compass rose under the Captain.
func _draw_compass_rose() -> void:
	var c: Vector2 = to_screen(Vector2.ZERO)
	var faint := Color(INK, 0.16)
	for k: int in 2:
		draw_arc(c, (190.0 + 14.0 * float(k)) * zoom, 0.0, TAU, 96, faint, 2.0, true)
	for i: int in 32:
		var a: float = TAU * float(i) / 32.0 - PI * 0.5
		var long: bool = i % 4 == 0
		var r0: float = 190.0 * zoom
		var r1: float = (218.0 if long else 204.0) * zoom
		draw_line(c + Vector2(cos(a), sin(a)) * r0, c + Vector2(cos(a), sin(a)) * r1, faint, 2.0, true)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 - PI * 0.5
		var length: float = (175.0 if i % 2 == 0 else 120.0) * zoom
		var side: float = (20.0 if i % 2 == 0 else 14.0) * zoom
		var tip: Vector2 = c + Vector2(cos(a), sin(a)) * length
		var l: Vector2 = c + Vector2(cos(a - PI * 0.5), sin(a - PI * 0.5)) * side
		var r: Vector2 = c + Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * side
		draw_colored_polygon(PackedVector2Array([c, l, tip]), Color(INK, 0.1))
		draw_colored_polygon(PackedVector2Array([c, tip, r]), Color(INK, 0.05))
		draw_polyline(PackedVector2Array([l, tip, r]), faint, 1.5, true)
	var letters: PackedStringArray = ["N", "E", "S", "W"]
	var fs: int = int(30.0 * zoom)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 - PI * 0.5
		var at: Vector2 = c + Vector2(cos(a), sin(a)) * 245.0 * zoom
		var w: float = _font.get_string_size(letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, at + Vector2(-w * 0.5, fs * 0.35), letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, faint)


func _draw_branch_labels() -> void:
	var fs: int = int(34.0 * zoom)
	for b: int in range(1, tree.branch_names.size()):
		var dir := Vector2.ZERO
		for n: SkillNodeDef in tree.nodes:
			# The later oceans extend the sides of each branch. Keep the
			# title over its original center, clear of the extra stops.
			if int(n.branch) == b and n.requires_ocean == 1:
				dir += n.chart_position
		if dir == Vector2.ZERO:
			continue
		# Names at the sides sit further out, so the wide word clears the keystone.
		var way: Vector2 = dir.normalized()
		var at: Vector2 = to_screen(way * (LABEL_RADIUS + absf(way.x) * LABEL_SIDE_ROOM))
		var text: String = tree.branch_names[b].to_upper()
		var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var col: Color = tree.branch_colors[b]
		var pos: Vector2 = at + Vector2(-w * 0.5, fs * 0.35)
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(8.0 * zoom) + 2, Color(PAPER, 0.9))
		draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		# A little flourish under the name.
		var y: float = at.y + fs * 0.6
		draw_line(Vector2(at.x - w * 0.45, y), Vector2(at.x + w * 0.45, y), Color(col, 0.7), maxf(2.0 * zoom, 1.0), true)


## A dotted, slightly curved route from one stop to the next.
func _draw_route(from: SkillNodeDef, to: SkillNodeDef) -> void:
	var a: Vector2 = from.chart_position
	var b: Vector2 = to.chart_position
	var from_owned: bool = GameState.skills.is_owned(from.id)
	var to_state: SkillTree.State = GameState.skills.state(to, has_feature)
	var col: Color
	var dot: float
	var march: float = 0.0
	if from_owned and to_state == SkillTree.State.OWNED:
		col = tree.branch_color(to.branch)
		dot = 4.6
	elif from_owned and to_state == SkillTree.State.AVAILABLE:
		col = Color(INK, 0.6)
		dot = 3.6
		march = fposmod(_time * 0.9, 1.0)
	else:
		col = Color(INK, 0.2)
		dot = 3.0
	# Start and end at the rims, not the centers.
	var ra: float = RADIUS[int(from.kind)] + 6.0
	var rb: float = RADIUS[int(to.kind)] + 6.0
	var length: float = a.distance_to(b)
	if length <= ra + rb:
		return
	var side := Vector2(-(b - a).y, (b - a).x).normalized()
	var bend: float = length * 0.07 * (1.0 if (hash(to.id) & 1) == 0 else -1.0)
	var ctrl: Vector2 = (a + b) * 0.5 + side * bend
	var t0: float = ra / length
	var t1: float = 1.0 - rb / length
	var count: int = maxi(int((t1 - t0) * length / DOT_SPACING), 1)
	var shown: float = 1.0
	if _ink.has(to.id) and from_owned:
		shown = _ink[to.id]
	for i: int in count + 1:
		var f: float = (float(i) + march) / float(count)
		if f > 1.0:
			continue
		if f > shown:
			break
		var t: float = lerpf(t0, t1, f)
		var p: Vector2 = a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		draw_circle(to_screen(p), maxf(dot * zoom, 1.2), col, true, -1.0, true)
	if shown < 1.0:
		# The pen nib: a fat wet blot at the front of the line being drawn.
		var t2: float = lerpf(t0, t1, shown)
		var p2: Vector2 = a.lerp(ctrl, t2).lerp(ctrl.lerp(b, t2), t2)
		draw_circle(to_screen(p2), 7.0 * zoom, Color(col, 0.85), true, -1.0, true)


func _draw_medallion(n: SkillNodeDef) -> void:
	var st: SkillTree.State = GameState.skills.state(n, has_feature)
	var kind: int = int(n.kind)
	var r: float = RADIUS[kind] * zoom
	var c: Vector2 = to_screen(n.chart_position)
	if _bounce.has(n.id):
		var u: float = _bounce[n.id] / BOUNCE_SECONDS
		r *= 1.0 + sin(u * PI) * 0.35 * (1.0 - u)
	if _shake.has(n.id):
		c.x += sin(_shake[n.id] * 60.0) * 6.0 * (1.0 - _shake[n.id] / 0.3)
	if n == _hover:
		r *= 1.1
	var branch: Color = tree.branch_color(n.branch)
	var owned: bool = st == SkillTree.State.OWNED
	var available: bool = st == SkillTree.State.AVAILABLE
	var affordable: bool = available and GameState.eco_points >= n.cost
	var faded: bool = st == SkillTree.State.LOCKED or st == SkillTree.State.BLOCKED
	var ink: Color = Color(INK, 0.3) if faded else INK
	# The gold glow behind stops you can buy.
	if available:
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.4 + n.chart_position.x * 0.01)
		var strength: float = 1.0 if affordable else 0.45
		for k: int in 5:
			var gr: float = r + (6.0 + float(k) * 5.0 + pulse * 4.0) * zoom
			draw_circle(c, gr, Color(GOLD, (0.16 - float(k) * 0.028) * strength), true, -1.0, true)
	# Compass points around the medallion.
	var pts: int = POINTS[kind]
	var point_col: Color = branch if owned else (Color(GOLD_DARK, 0.9) if available else Color(INK, 0.15))
	for i: int in pts:
		var a: float = TAU * float(i) / float(pts) - PI * 0.5
		var long: bool = i % maxi(pts >> 2, 1) == 0
		var tip_r: float = r * (1.42 if long else 1.22)
		var w: float = r * (0.22 if long else 0.14)
		var tip: Vector2 = c + Vector2(cos(a), sin(a)) * tip_r
		var l: Vector2 = c + Vector2(cos(a - PI * 0.5), sin(a - PI * 0.5)) * w + Vector2(cos(a), sin(a)) * r * 0.8
		var rr: Vector2 = c + Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * w + Vector2(cos(a), sin(a)) * r * 0.8
		draw_colored_polygon(PackedVector2Array([l, tip, rr]), point_col)
		draw_polyline(PackedVector2Array([l, tip, rr]), ink, maxf(1.5 * zoom, 1.0), true)
	# The disc: rim, colored band, paper center.
	var rim: Color = GOLD if available else (Color("e3b04a") if owned else Color(INK, 0.12))
	draw_circle(c, r + 3.0 * zoom, ink, true, -1.0, true)
	draw_circle(c, r, rim, true, -1.0, true)
	draw_circle(c, r * 0.86, branch if owned else (Color(PAPER, 0.6) if faded else PAPER), true, -1.0, true)
	draw_circle(c, r * 0.7, PAPER if not faded else Color(PAPER, 0.75), true, -1.0, true)
	if n.kind == SkillNodeDef.Kind.KEYSTONE or n.kind == SkillNodeDef.Kind.ROOT:
		draw_arc(c, r * 0.93, 0.0, TAU, 48, ink, maxf(1.5 * zoom, 1.0), true)
	if n.kind == SkillNodeDef.Kind.ROOT:
		# The Captain's ring shows all five branch colors.
		for b: int in range(1, tree.branch_colors.size()):
			var a0: float = TAU * float(b - 1) / 5.0 - PI * 0.5 - PI / 5.0
			draw_arc(c, r * 0.78, a0, a0 + TAU / 5.0, 16, tree.branch_colors[b], r * 0.14, true)
	draw_arc(c, r * 0.7, 0.0, TAU, 40, ink, maxf(1.2 * zoom, 1.0), true)
	# The picture.
	var icon_r: float = r * 0.58
	var fade: float = 0.0 if owned or available else 0.85
	ShopIcons.paint(self, n.icon, Rect2(c - Vector2(icon_r, icon_r), Vector2(icon_r, icon_r) * 2.0), fade)
	if st == SkillTree.State.BLOCKED:
		var lr: float = r * 0.5
		ShopIcons.paint(self, &"lock", Rect2(c + Vector2(r * 0.35, r * 0.2), Vector2(lr, lr)))
	# The price tag (stops you don't own yet).
	if not owned and n.kind != SkillNodeDef.Kind.ROOT:
		_draw_price(n, c + Vector2(0.0, r * 1.0 + 10.0 * zoom), affordable, faded)


func _draw_price(n: SkillNodeDef, at: Vector2, affordable: bool, faded: bool) -> void:
	var fs: int = maxi(int(20.0 * zoom), 10)
	var text: String = str(n.cost)
	var w: float = _body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var leaf: float = fs * 1.05
	var box := Rect2(at - Vector2((w + leaf + 14.0 * zoom) * 0.5, fs * 0.65), Vector2(w + leaf + 14.0 * zoom, fs * 1.3))
	var bg: Color = Color("e9f6d9") if affordable else Color(PAPER, 0.85 if not faded else 0.5)
	draw_style_box(_pill(bg, Color(INK, 0.3 if faded else 0.8)), box)
	ShopIcons.paint(self, &"eco", Rect2(box.position + Vector2(5.0 * zoom, (box.size.y - leaf) * 0.5), Vector2(leaf, leaf)),
			0.8 if faded else 0.0)
	var col: Color = Color("2f7a2a") if affordable else (Color(INK, 0.35) if faded else RED)
	draw_string(_body, Vector2(box.position.x + leaf + 8.0 * zoom, at.y + fs * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _pill(bg: Color, border: Color) -> StyleBoxFlat:
	if _pill_box == null:
		_pill_box = StyleBoxFlat.new()
		_pill_box.set_corner_radius_all(999)
		_pill_box.anti_aliasing = true
	_pill_box.bg_color = bg
	_pill_box.border_color = border
	_pill_box.set_border_width_all(maxi(int(2.0 * zoom), 1))
	return _pill_box


## An ink splash: blots fly out from the stop and fade (spec: "ink-splash ripple").
func _draw_splash(s: Vector4, front: bool) -> void:
	var u: float = s.z / SPLASH_SECONDS
	var c: Vector2 = to_screen(Vector2(s.x, s.y))
	var col: Color = tree.branch_colors[int(s.w)] if int(s.w) < tree.branch_colors.size() else INK
	if not front:
		# Ripples on the paper behind the medallion.
		for k: int in 2:
			var ru: float = clampf(u * 1.3 - float(k) * 0.25, 0.0, 1.0)
			if ru <= 0.0:
				continue
			var rr: float = (60.0 + ru * 120.0) * zoom
			draw_arc(c, rr, 0.0, TAU, 64, Color(col, (1.0 - ru) * 0.7), (6.0 - ru * 4.0) * zoom, true)
		return
	for i: int in SPLASH_BLOTS:
		var h: int = hash(Vector3i(int(s.x), int(s.y), i))
		var a: float = float(h & 1023) / 1023.0 * TAU
		var speed: float = 0.6 + float((h >> 10) & 255) / 255.0 * 0.8
		var size_k: float = 0.5 + float((h >> 18) & 255) / 255.0
		var dist: float = (50.0 + 110.0 * speed * (1.0 - pow(1.0 - u, 3.0))) * zoom
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * dist
		var blot: float = 7.0 * size_k * (1.0 - u * 0.7) * zoom
		draw_circle(p, blot, Color(INK if i % 3 == 0 else col, 1.0 - u), true, -1.0, true)
