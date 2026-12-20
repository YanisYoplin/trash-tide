class_name MiniMap
extends Control
## The round mini-map in the top-right corner (Phase 5, spec section 7's
## "mini-map heatmap"): where the trash is (yellow -> red where it's thickest),
## your boat (the arrow) and the Sonar's buoys (blinking red dots).
## Small, it shows the sea around you; press M and it grows to show the whole
## ocean. A brass ring with wooden studs frames it; north is up.
##
## The picture is a shader reading the trash density texture, so drawing it
## costs nothing on the CPU. The arrow and dots are drawn on top in _draw.

const MAP_SHADER: Shader = preload("res://shaders/minimap.gdshader")
const BRASS := Color("e9b949")
const BRASS_DARK := Color("9a6b1f")
const WOOD := Color("7d4e2b")
const INK := Color("2b1a0e")
const BOAT := Color("ffffff")
const BEACON := Color("ff4a3a")
## How many meters across the small map shows.
const NEAR_METERS: float = 140.0
## The ring's thickness (px, at the small size).
const FRAME: float = 9.0
## How often it redraws the arrow and buoys (per second).
const REDRAWS: float = 20.0

var field: TrashField
var boat: Boat
var sonar: Sonar
var late: LateGameDef
## True = the big whole-ocean view (M).
var big: bool = false

var _map: ColorRect
var _mat: ShaderMaterial
var _beacons := PackedVector3Array()
var _timer: float = 0.0
var _clock: float = 0.0


func setup(trash_field: TrashField, the_boat: Boat, the_sonar: Sonar, late_def: LateGameDef,
		density: Texture2D) -> void:
	field = trash_field
	boat = the_boat
	sonar = the_sonar
	late = late_def
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = MAP_SHADER
	_mat.set_shader_parameter(&"density", density)
	_map = ColorRect.new()
	_map.name = "Sea"
	_map.material = _mat
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map)
	_resize()


## Flips between the small and the whole-ocean map.
func toggle() -> void:
	big = not big
	_resize()


func _resize() -> void:
	var s: float = late.minimap_big_size if big else late.minimap_size
	custom_minimum_size = Vector2(s, s)
	size = Vector2(s, s)
	# Top-right corner (the parent spans the screen's right edge).
	position = Vector2(-s - 24.0, 24.0)
	var inner: float = s - FRAME * 2.0
	_map.position = Vector2(FRAME, FRAME)
	_map.size = Vector2(inner, inner)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_map") and GameState.is_playing():
		toggle()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if field == null or not is_visible_in_tree():
		return
	_clock += delta
	var span: float = float(field.size) * field.cell_size
	var half: float = 0.5 if big else NEAR_METERS * 0.5 / span
	var center := Vector2(0.5, 0.5)
	if not big:
		center = (Vector2(boat.global_position.x, boat.global_position.z) - field.origin) / span
	_mat.set_shader_parameter(&"view", Vector3(center.x, center.y, half))
	_timer -= delta
	if _timer <= 0.0:
		_timer = 1.0 / REDRAWS
		if sonar != null:
			sonar.beacons(_beacons)
		queue_redraw()


## World X/Z -> a point on the map (px), and whether it's inside the circle.
func _to_map(world: Vector2) -> Vector3:
	var span: float = float(field.size) * field.cell_size
	var half: float = 0.5 if big else NEAR_METERS * 0.5 / span
	var center := Vector2(0.5, 0.5)
	if not big:
		center = (Vector2(boat.global_position.x, boat.global_position.z) - field.origin) / span
	var uv: Vector2 = (world - field.origin) / span
	var p: Vector2 = (uv - center) / half # -1..1 across the map
	var r: float = size.x * 0.5 - FRAME
	return Vector3(size.x * 0.5 + p.x * r, size.y * 0.5 + p.y * r, 1.0 if p.length() <= 0.97 else 0.0)


func _draw() -> void:
	if field == null:
		return
	var c: Vector2 = size * 0.5
	var r: float = size.x * 0.5
	# Buoys: blinking red dots (pinned to the edge when they're off the map).
	var blink: bool = fmod(_clock, 0.8) < 0.55
	for b: Vector3 in _beacons:
		var m: Vector3 = _to_map(Vector2(b.x, b.z))
		var at := Vector2(m.x, m.y)
		if m.z < 0.5:
			at = c + (at - c).normalized() * (r - FRAME - 6.0)
		draw_circle(at, 6.0 if blink else 4.5, INK)
		draw_circle(at, 4.5 if blink else 3.0, BEACON)
	# The boat: a white arrow pointing where the bow points.
	var m2: Vector3 = _to_map(Vector2(boat.global_position.x, boat.global_position.z))
	var at2 := Vector2(m2.x, m2.y)
	var fwd := Vector2(-sin(boat.heading), -cos(boat.heading))
	var side := Vector2(-fwd.y, fwd.x)
	var k: float = 9.0 if not big else 11.0
	var arrow := PackedVector2Array([at2 + fwd * k, at2 - fwd * k * 0.7 + side * k * 0.65,
			at2 - fwd * k * 0.35, at2 - fwd * k * 0.7 - side * k * 0.65])
	var ink := PackedVector2Array()
	for p: Vector2 in arrow:
		ink.append(at2 + (p - at2) * 1.35)
	draw_colored_polygon(ink, INK)
	draw_colored_polygon(arrow, BOAT)
	# The frame: brass ring with a dark edge, wooden studs, and an N.
	draw_arc(c, r - FRAME * 0.5, 0.0, TAU, 64, BRASS, FRAME, true)
	draw_arc(c, r - 1.0, 0.0, TAU, 64, BRASS_DARK, 2.0, true)
	draw_arc(c, r - FRAME, 0.0, TAU, 64, BRASS_DARK, 2.0, true)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		draw_circle(c + Vector2(cos(a), sin(a)) * (r - FRAME * 0.5), FRAME * 0.32, WOOD)
	var n_at := Vector2(c.x, FRAME * 0.5)
	draw_circle(n_at, 11.0, INK)
	draw_circle(n_at, 9.0, BRASS)
	draw_string(UiTheme.display_font(), n_at + Vector2(-5.5, 6.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	if big:
		draw_string(UiTheme.display_font(), Vector2(c.x - 70.0, size.y - FRAME - 14.0), "M: small map",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
