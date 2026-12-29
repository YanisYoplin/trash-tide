class_name ViewerNames
extends Control
## Keeps the names of viewers on screen while their event runs. The name
## normally floats over the thing they sent (a Label3D from ChatEvents). When
## that is out of sight (a tornado's name is 37 m up!) or behind a panel, this
## draws the name at the edge of the clear part of the screen instead, with an
## arrow that points at it. Followers and likes keep to their alert cards.

const INK := Color("2b1a0e")
## Space between two names, and from a panel (room for the arrow; HUD units).
const NAME_GAP := Vector2(10.0, 10.0) # between two names
const PANEL_GAP := Vector2(34.0, 10.0) # beside a panel (the arrow fits too), below it
## From the end of a name to the middle of its arrow.
const ARROW_GAP: float = 26.0
const OUTLINE: int = 12
## The Label3D's layer bits: seen by the camera, or not.
const SEEN: int = 1
const UNSEEN: int = 0

var def: StreamDef
var hud: HUD
var events: ChatEvents
## What names step aside for: big panels (alert cards, minimap, leaderboard,
## webcam), small boxes that matter less when there's no room for both, and
## where the % plaque ends and the hotbar starts. StreamHud fills these in
## every frame.
var walls: Array[Rect2] = []
var small_boxes: Array[Rect2] = []
var ceiling: float = 0.0
var lowest: float = 0.0

## The arrow, pointing right.
var _arrow := PackedVector2Array([Vector2(17, 0), Vector2(-9, -15), Vector2(-3, 0), Vector2(-9, 15)])
var _arrow_ink := PackedVector2Array([Vector2(25, 0), Vector2(-17, -25), Vector2(-9, 0), Vector2(-17, 25)])
var _tags: Array[Label3D] = []
## Where each waiting name is now, and which side it's on if it's behind you.
var _now: Dictionary[Label3D, Vector2] = {}
var _side: Dictionary[Label3D, float] = {}
## The names to draw this frame.
var _labels: Array[Label3D] = []
var _at := PackedVector2Array()
var _half := PackedVector2Array()
var _goal := PackedVector2Array()
## Everything in the way, with the space to leave: the names already placed,
## then the big panels, then the small boxes.
var _blocks: Array[Rect2] = []
var _font_size: int = 30


func _init() -> void:
	name = "ViewerNames"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Names waiting at the edge right now (tests and dev tools).
func waiting() -> int:
	return _labels.size()


## Where waiting name number `k` is drawn (its centre, HUD units).
func spot(k: int) -> Vector2:
	return _at[k]


## Every frame, from StreamHud.
func refresh(delta: float) -> void:
	events.name_tags(_tags)
	var had: bool = not _labels.is_empty()
	_labels.clear()
	_at.clear()
	_half.clear()
	_goal.clear()
	_blocks.clear()
	var cam: Camera3D = get_viewport().get_camera_3d()
	# No HUD (a cinematic) = no stand-ins: every name floats in the world.
	if cam == null or _tags.is_empty() or not is_visible_in_tree():
		for l: Label3D in _tags:
			l.layers = SEEN
		_now.clear()
		_side.clear()
		if had:
			queue_redraw()
		return
	_forget_old()
	var view: Vector2 = hud.hud_size()
	var area: Rect2 = NameSpots.clear_area(view, ceiling, lowest, def)
	for wall: Rect2 in walls:
		_blocks.append(_with_gap(wall, PANEL_GAP))
	for box: Rect2 in small_boxes:
		_blocks.append(_with_gap(box, PANEL_GAP))
	var font: Font = UiTheme.display_font()
	# Just as big as the floating name, so it doesn't change when it moves.
	_font_size = maxi(roundi(float(_tags[0].font_size) * _tags[0].pixel_size * view.y
			/ (2.0 * tan(deg_to_rad(cam.fov) * 0.5))), def.name_edge_text_min)
	var to_cam: Transform3D = cam.global_transform.affine_inverse()
	var to_hud: Transform2D = get_global_transform_with_canvas().affine_inverse()
	for l: Label3D in _tags:
		var half: Vector2 = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size) * 0.5
		var room: Rect2 = NameSpots.room_for(half, area)
		var local: Vector3 = to_cam * l.global_position
		var goal: Vector2
		if local.z < -0.1:
			# In front of you: over the thing itself, or as near as fits.
			goal = to_hud * cam.unproject_position(l.global_position)
			_side.erase(l)
			if room.grow(0.5).has_point(goal) and NameSpots.is_clear(goal, half, _blocks, _blocks.size()):
				l.layers = SEEN
				_now.erase(l)
				continue
		else:
			# Behind you: it waits on the side you should turn to.
			var side: float = NameSpots.turn_side(local, _side.get(l, 0.0))
			_side[l] = side
			goal = Vector2(area.get_center().x + side * view.x * 2.0, area.get_center().y)
		l.layers = UNSEEN
		_labels.append(l)
		_half.append(half)
		_goal.append(goal)
		_at.append(goal.clamp(room.position, room.end))
	for k: int in _labels.size():
		_at[k] = _find_place(k, NameSpots.room_for(_half[k], area))
		_blocks.insert(k, _with_gap(Rect2(_at[k] - _half[k], _half[k] * 2.0), NAME_GAP))
	for k: int in _labels.size():
		# Glide, so a name never jumps across the screen.
		var l: Label3D = _labels[k]
		var from: Vector2 = _now.get(l, _at[k])
		_at[k] = from.lerp(_at[k], 1.0 - exp(-def.name_edge_glide * delta))
		_now[l] = _at[k]
	if had or not _labels.is_empty():
		queue_redraw()


## The nearest clear place for name number `k`. No room for everything? Then
## over a small box, and only as a last resort over a panel, but never over
## another name.
func _find_place(k: int, room: Rect2) -> Vector2:
	var place: Vector2 = NameSpots.nearest_clear(_at[k], _half[k], _blocks, _blocks.size(), room)
	if not place.is_finite():
		place = NameSpots.nearest_clear(_at[k], _half[k], _blocks, k + walls.size(), room)
	if not place.is_finite():
		place = NameSpots.nearest_clear(_at[k], _half[k], _blocks, k, room)
	return place if place.is_finite() else _at[k]


static func _with_gap(box: Rect2, gap: Vector2) -> Rect2:
	return box.grow_individual(gap.x, gap.y, gap.x, gap.y)


## Drops the places of names whose event is over.
func _forget_old() -> void:
	if _now.is_empty() and _side.is_empty():
		return
	for l: Label3D in _now.keys():
		if not _tags.has(l):
			_now.erase(l)
	for l: Label3D in _side.keys():
		if not _tags.has(l):
			_side.erase(l)


func _draw() -> void:
	var font: Font = UiTheme.display_font()
	var bob: float = sin(Time.get_ticks_msec() * 0.009) * 4.0
	for k: int in _labels.size():
		var l: Label3D = _labels[k]
		var half: Vector2 = _half[k]
		var way: Vector2 = (_goal[k] - _at[k]).normalized()
		if way == Vector2.ZERO:
			way = Vector2.UP
		# The arrow sits beside the name, on the same line, so it never covers
		# another name: on the side it points to, or toward the middle of the
		# screen when it points straight up or down.
		var side: float = signf(way.x) if absf(way.x) > 0.25 else (1.0 if _at[k].x < hud.hud_size().x * 0.5 else -1.0)
		draw_set_transform(_at[k] + Vector2(side * (half.x + ARROW_GAP), 0.0) + way * bob, way.angle())
		draw_colored_polygon(_arrow_ink, INK)
		draw_colored_polygon(_arrow, l.modulate)
		draw_set_transform(Vector2.ZERO)
		var base := Vector2(_at[k].x - half.x,
				_at[k].y + (font.get_ascent(_font_size) - font.get_descent(_font_size)) * 0.5)
		draw_string_outline(font, base, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, OUTLINE, INK)
		draw_string(font, base, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, l.modulate)
