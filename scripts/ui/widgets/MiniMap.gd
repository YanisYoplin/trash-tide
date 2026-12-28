class_name MiniMap
extends Control
## A north-up compass around the boat. It unfolds into a square chart so
## even a single piece of trash in a far corner has a place on the map.
## The sea reads TrashRenderer's density texture. The compass, boat and
## navigation marks are inked on top, in the same coordinates as the sea.

const MAP_SHADER: Shader = preload("res://shaders/minimap.gdshader")
const INK := UiTheme.INK
const BRASS := StoryBox.BRASS
const SHINE := StoryBox.BRASS_SHINE
const VIEW := Color("5ef5ff")
const SEEK := Color("ff73db")
const BEACON := Color("ff4a3a")
const SONAR := Color("ffe14d")
const CARDINALS: Array[String] = ["N", "E", "S", "W"]
## How many meters across the small map shows.
const NEAR_METERS: float = 140.0
const MARGIN: float = 24.0
const FRAME: float = 10.0
## Room outside the playable square for the stripe and navigation marks.
const GUTTER: float = 40.0
const REDRAWS: float = 20.0

var field: TrashField
var boat: Boat
const Fleet = preload("res://scripts/entities/Fleet.gd")
const FleetLog = preload("res://scripts/systems/FleetLog.gd")
var fleet: Fleet
var sonar: Sonar
var late: LateGameDef
var big: bool = false

var _map: ColorRect
var _mat: ShaderMaterial
var _hud: HUD
var _chat: Control
var _center := Vector2.ZERO
var _pixels_per_meter: float = 1.0
var _beacons := PackedVector3Array()
var _timer: float = 0.0
var _clock: float = 0.0
var _seeking: bool = false
var _map_hint: String
# Reuse label positions while the six ships sail out of their launch formation.
var _fleet_labels := PackedVector2Array()

# Reuse these shapes. The drawing transform turns them to face each bearing.
var _arrow := PackedVector2Array([Vector2(0, -11), Vector2(8, 8), Vector2(0, 5), Vector2(-8, 8)])
var _outline := PackedVector2Array([Vector2(0, -16), Vector2(12, 12), Vector2(0, 7), Vector2(-12, 12)])
var _fan := PackedVector2Array([Vector2.ZERO, Vector2(-11, -18), Vector2(-6, -20),
		Vector2(0, -21), Vector2(6, -20), Vector2(11, -18)])
var _bearing := PackedVector2Array([Vector2(-6, 2), Vector2(0, -3), Vector2(6, 2)])


func setup(trash_field: TrashField, the_boat: Boat, the_sonar: Sonar, late_def: LateGameDef,
		density: Texture2D) -> void:
	field = trash_field
	boat = the_boat
	sonar = the_sonar
	late = late_def
	_hud = get_canvas_layer_node() as HUD
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = MAP_SHADER
	_mat.set_shader_parameter(&"density", density)
	_map = ColorRect.new()
	_map.name = "Sea"
	_map.material = _mat
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Children normally draw LAST. An opaque sea would hide the boat and buoys!
	_map.show_behind_parent = true
	add_child(_map)
	EventBus.controls_changed.connect(_name_keys)
	_resize()


func _name_keys() -> void:
	# Leave the south compass stud and the Trash Seeker legend clear.
	_map_hint = InputDefaults.words("{key:toggle_map}: small map")
	var room: float = size.x * 0.5 - 42.0
	var font: Font = UiTheme.display_font()
	if font.get_string_size(_map_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > room:
		_map_hint = InputDefaults.words("{key:toggle_map}: map")
	if font.get_string_size(_map_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > room:
		_map_hint = InputDefaults.hint(&"toggle_map")
	queue_redraw()


func toggle() -> void:
	big = not big
	# StreamHud builds the column after the mini-map, in the same HUD corner.
	_chat = get_node_or_null(^"../ChatColumn") as Control
	_resize()


## Stay in the HUD's own units. The corner already moves down for a webcam;
## leave space below the chart for the leaderboard and chat status pills too.
func _chart_side() -> float:
	if _hud == null:
		return late.minimap_big_size
	var view: Vector2 = _hud.hud_size()
	var room: float = view.y - MARGIN * 2.0
	var cam: Rect2 = _hud.webcam_rect()
	if cam.position.x > 0.0:
		room -= cam.size.y
	if _chat != null:
		room -= _chat.get_combined_minimum_size().y + 12.0
	# Keep clear of the centered progress plaque on narrow screens.
	room = minf(room, view.x * 0.5 - 260.0 - MARGIN)
	return clampf(floorf(room), late.minimap_size, late.minimap_big_size)


func _resize() -> void:
	var s: float = _chart_side() if big else late.minimap_size
	custom_minimum_size = Vector2(s, s)
	size = custom_minimum_size
	position = Vector2(-s - MARGIN, MARGIN)
	_map.position = Vector2.ONE * FRAME
	_map.size = size - _map.position * 2.0
	_mat.set_shader_parameter(&"expanded", big)
	_mat.set_shader_parameter(&"diameter", _map.size.x)
	_timer = 0.0
	_name_keys()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_map") and GameState.is_playing():
		toggle()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if field == null or not is_visible_in_tree():
		return
	_clock += delta
	_timer -= delta
	# Taking the tiller clears the route immediately, even between redraws.
	if _timer > 0.0 and _seeking == _target().is_finite():
		return
	if big and size.x != _chart_side():
		_resize()
	_timer = 1.0 / REDRAWS
	if sonar != null:
		sonar.beacons(_beacons)
	queue_redraw()


func _target() -> Vector2:
	var pilot: Autopilot = boat.autopilot
	if boat.at_helm or pilot == null or pilot.level != 2:
		return Vector2.INF
	return pilot.target


func _draw() -> void:
	if field == null:
		return
	var target: Vector2 = _target()
	_seeking = target.is_finite()
	# Use one scale for the density image AND every marker. Only the local
	# map is round; on the chart we can draw all four corners at true scale.
	var here := Vector2(boat.global_position.x, boat.global_position.z)
	var span: float = float(field.size) * field.cell_size
	_center = field.origin + Vector2.ONE * (0.5 * span) if big else here
	_pixels_per_meter = (_map.size.x - 2.0 * GUTTER) / span if big else _map.size.x / NEAR_METERS
	var uv: Vector2 = (_center - field.origin) / span
	_mat.set_shader_parameter(&"view", Vector3(uv.x, uv.y, 0.5 * _map.size.x / (_pixels_per_meter * span)))
	_draw_compass()
	_draw_fleet()
	var blink: bool = fmod(_clock, 0.8) < 0.55
	for b: Vector3 in _beacons:
		var mark: Vector2 = _to_map(Vector2(b.x, b.z))
		draw_circle(mark, 6.5 if blink else 5.0, INK)
		draw_circle(mark, 5.0 if blink else 3.5, SHINE)
		draw_circle(mark, 4.0 if blink else 2.5, BEACON)
	var at: Vector2 = _to_map(here)
	if _seeking:
		_draw_course(at, _to_map(target))
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		_draw_view(at, -LookMath.heading_of(cam.global_basis))
	_draw_bow(at, -boat.heading)
	if sonar != null:
		var piece: Vector2 = sonar.nearest_piece()
		if piece.is_finite():
			_draw_sonar(at, piece, cam)


## The same pennant colors as the Fleet page and the actual boats. Show
## courses and ship numbers on the large chart, just dots on the compass.
func _draw_fleet() -> void:
	if fleet == null or GameState.fleet.count() == 0:
		return
	var bow: Vector2 = _to_map(Vector2(boat.global_position.x, boat.global_position.z))
	_fleet_labels.resize(fleet.positions.size())
	for i: int in fleet.positions.size():
		_fleet_labels[i] = Vector2.INF
		if not fleet.active(i):
			continue
		var at: Vector2 = _to_map(fleet.positions[i])
		var flag: Color = FleetLog.RULES.colors[i]
		if not big:
			draw_circle(at, 5.5, INK)
			draw_circle(at, 3.5, flag)
			continue
		if fleet.targets[i].is_finite():
			var goal: Vector2 = _to_map(fleet.targets[i])
			if at.distance_squared_to(goal) > 225.0:
				draw_line(at, goal, INK, 3.0, true)
				draw_dashed_line(at, goal, flag, 1.5, 4.0)
				draw_circle(goal, 3.0, flag)
		var badge: Vector2 = _label_spot(i, at, bow)
		_fleet_labels[i] = badge
		if badge != at:
			draw_line(at, badge, INK, 2.0, true)
			draw_circle(at, 3.0, flag)
	# Paint the labels last, so a neighbouring ship's route cannot cover a number.
	for i: int in _fleet_labels.size():
		var badge: Vector2 = _fleet_labels[i]
		if badge.is_finite():
			draw_circle(badge, 11.0, INK)
			draw_circle(badge, 9.0, FleetLog.RULES.colors[i])
			draw_string(UiTheme.display_font(), badge + Vector2(-8, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 16, 15, INK)


## When ships bunch up, move just the number, not the end of the route.
func _label_spot(i: int, at: Vector2, bow: Vector2) -> Vector2:
	var bearing: float = (at - bow).angle()
	var bounds := Rect2(Vector2.ZERO, size).grow(-38.0)
	for attempt: int in 25:
		var spot: Vector2 = at
		if attempt > 0:
			var angle: float = bearing + (attempt - 1) % 12 * TAU / 12.0
			spot += Vector2.from_angle(angle) * (26.0 if attempt <= 12 else 42.0)
		if not bounds.has_point(spot) or spot.distance_squared_to(bow) < 37.0 * 37.0:
			continue
		var free: bool = true
		for j: int in i:
			if spot.distance_squared_to(_fleet_labels[j]) < 24.0 * 24.0:
				free = false
				break
		if free:
			return spot
	return at


## The gold ring marks the piece on the north-up chart. A matching arrow
## near the crosshair turns with the view, even when looking over the stern.
func _draw_sonar(at: Vector2, piece: Vector2, cam: Camera3D) -> void:
	var mark: Vector2 = _to_map(piece)
	if at.distance_to(mark) < 33.0:
		# Don't hide it under the boat, the view fan or the pink chevron.
		var bearing: Vector2 = at.direction_to(mark)
		draw_set_transform(at + bearing * 43.0, bearing.angle() + PI * 0.5)
		draw_polyline(_bearing, INK, 7.0, true)
		draw_polyline(_bearing, SONAR, 3.0, true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_arc(mark, 8.0, 0.0, TAU, 24, INK, 6.0, true)
		draw_arc(mark, 8.0, 0.0, TAU, 24, SONAR, 3.0, true)
	if cam == null or _hud == null or not GameState.is_playing():
		return
	var here := Vector2(boat.global_position.x, boat.global_position.z)
	if _hud.first_person:
		# A captain walking the length of a big deck may already be past it.
		here = Vector2(cam.global_position.x, cam.global_position.z)
	var dir: Vector2 = here.direction_to(piece).rotated(LookMath.heading_of(cam.global_basis))
	var middle: Vector2 = _hud.hud_size() * 0.5 - global_position
	draw_set_transform(middle + dir * 86.0, dir.angle() + PI * 0.5)
	draw_colored_polygon(_outline, INK)
	draw_colored_polygon(_arrow, SONAR)
	draw_set_transform(Vector2.ZERO)


## World X/Z -> HUD pixels. Pin distant buoys just inside the small compass.
func _to_map(world: Vector2) -> Vector2:
	var offset: Vector2 = (world - _center) * _pixels_per_meter
	if not big:
		offset = offset.limit_length(_map.size.x * 0.5 - 14.0)
	return size * 0.5 + offset


func _draw_bow(at: Vector2, angle: float, k: float = 1.0) -> void:
	draw_set_transform(at, angle, Vector2.ONE * k)
	draw_colored_polygon(_outline, INK)
	draw_colored_polygon(_arrow, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


## A cyan field of view, not another arrow. Its outer arc stays visible even
## when the camera looks straight over the bow.
func _draw_view(at: Vector2, angle: float, k: float = 1.0) -> void:
	draw_set_transform(at, angle, Vector2.ONE * k)
	draw_colored_polygon(_fan, Color(VIEW, 0.5))
	draw_arc(Vector2.ZERO, 21.0, -2.12, -1.02, 12, INK, 7.0, true)
	draw_arc(Vector2.ZERO, 21.0, -2.12, -1.02, 12, VIEW, 3.5, true)
	draw_set_transform(Vector2.ZERO)


func _draw_course(at: Vector2, goal: Vector2) -> void:
	# A diamond marks the actual target. If it's underneath the boat icon,
	# show a pink bearing chevron instead of inventing a more distant goal.
	if at.distance_to(goal) < 33.0:
		var dir: Vector2 = at.direction_to(goal)
		draw_set_transform(at + dir * 31.0, dir.angle() + PI * 0.5)
		draw_polyline(_bearing, INK, 7.0, true)
		draw_polyline(_bearing, SEEK, 3.0, true)
		draw_set_transform(Vector2.ZERO)
		return
	draw_line(at, goal, INK, 5.0, true)
	draw_dashed_line(at, goal, SEEK, 3.0, 5.0)
	_diamond(goal)


func _diamond(at: Vector2) -> void:
	draw_set_transform(at, PI * 0.25)
	draw_rect(Rect2(-6, -6, 12, 12), INK)
	draw_rect(Rect2(-4.5, -4.5, 9, 9), SEEK)
	draw_rect(Rect2(-2, -2, 4, 4), INK)
	draw_set_transform(Vector2.ZERO)


func _draw_compass() -> void:
	var c: Vector2 = size * 0.5
	var r: float = c.x - FRAME * 0.5
	if big:
		var rim := Rect2(Vector2.ZERO, size).grow(-FRAME * 0.5)
		draw_rect(rim, INK, false, FRAME + 2.0)
		draw_rect(rim, StoryBox.BRASS_DARK, false, 7.0)
		draw_rect(rim.grow(1.0), BRASS, false, 4.0)
		draw_rect(rim.grow(2.0), SHINE, false, 1.0)
	else:
		draw_arc(c, r, 0.0, TAU, 96, INK, FRAME + 2.0, true)
		draw_arc(c, r, 0.0, TAU, 96, StoryBox.BRASS_DARK, 7.0, true)
		draw_arc(c, r + 1.0, 0.0, TAU, 96, BRASS, 4.0, true)
		draw_arc(c, r + 2.0, PI, TAU, 48, SHINE, 1.5, true)
	for i: int in 4:
		var axis: Vector2 = Vector2.UP.rotated(float(i) * PI * 0.5)
		var stud: Vector2 = c + axis.rotated(PI * 0.25) * r * (sqrt(2.0) if big else 1.0)
		draw_circle(stud, 5.0, INK)
		draw_circle(stud, 3.5, BRASS)
		draw_circle(stud - Vector2.ONE, 1.5, SHINE)
		var badge: Vector2 = c + axis * r
		draw_circle(badge, 13.0, INK)
		draw_circle(badge, 11.0, BRASS if i == 0 else UiTheme.WOOD_DARK)
		draw_string(UiTheme.display_font(), badge + Vector2(-12, 6), CARDINALS[i],
				HORIZONTAL_ALIGNMENT_CENTER, 24, 17, INK if i == 0 else SHINE)
	if big and size.x >= 320.0:
		_draw_key()


## The labels live in the margin, never on top of a patch of trash.
func _draw_key() -> void:
	var font: Font = UiTheme.display_font()
	_draw_bow(Vector2(28, 26), 0.0, 0.65)
	draw_string(font, Vector2(44, 32), "Bow", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SHINE)
	_draw_view(Vector2(size.x - 86.0, 34), 0.0, 0.72)
	draw_string(font, Vector2(size.x - 70.0, 32), "View", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SHINE)
	draw_string(font, Vector2(24, size.y - 20.0), _map_hint, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5 - 42.0, 16, SHINE)
	if _seeking and not boat.at_helm:
		_diamond(Vector2(size.x - 132.0, size.y - 26.0))
		draw_string(font, size - Vector2(116, 20), "Trash Seeker", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SHINE)
