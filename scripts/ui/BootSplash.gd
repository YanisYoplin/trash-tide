class_name BootSplash
extends CanvasLayer
## The boot splash (spec 19 + Phase 6 shader warm-up). A storybook sky with
## rolling waves, the TRASH TIDE logo popping in, and a rope bar filling with
## water while ShaderWarmup shows every material to the graphics card behind
## it. When both are done the splash fades away and the game starts (state
## BOOT -> PLAYING). A click or key skips the wait once warming is done.

signal done

## The splash stays at least this long, so the logo gets its moment.
const MIN_SECONDS: float = 2.4
const FADE_SECONDS: float = 0.45
const LOGO_POP_SECONDS: float = 0.9
const SKY_TOP := Color("2c68dc")
const SKY_BOTTOM := Color("bfe6ff")
const WAVE_BACK := Color("2f7fe0")
const WAVE_FRONT := Color("1f5fb8")
const FOAM := Color("ffffff")
const INK := Color("2b1a0e")
const CLOUD := Color("ffffff")
const CLOUD_SHADE := Color("c6d2f6")
const SUN := Color("fff6cf")
const WAVE_POINTS: int = 64
## Fun lines shown while it loads (they change every so often).
const LINES: PackedStringArray = [
	"Warming up the ocean...",
	"Untangling fishing nets...",
	"Counting a million bottles...",
	"Waking up the seagulls...",
	"Oiling the Recycler...",
	"Patching the sail (again)...",
]
const LINE_SECONDS: float = 0.8

var _root: Control
var _sky: Control
var _logo: TitleLogo
var _bar: RopeBar
var _line: Label
var _warmup: ShaderWarmup
var _time: float = 0.0
var _warm_done: bool = false
var _leaving: bool = false
var _wave := PackedVector2Array()
var _foam := PackedVector2Array()


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_sky = Control.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_STOP
	_sky.draw.connect(_draw_sky)
	_sky.gui_input.connect(_on_sky_input)
	_root.add_child(_sky)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 18)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)
	_logo = TitleLogo.new()
	_logo.pop = 0.0
	col.add_child(_logo)
	_bar = RopeBar.new()
	_bar.custom_minimum_size = Vector2(420, 26)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_bar)
	_line = Label.new()
	_line.text = LINES[0]
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_theme_font_override(&"font", UiTheme.display_font())
	_line.add_theme_font_size_override(&"font_size", 26)
	_line.add_theme_color_override(&"font_color", Color("fff4d8"))
	_line.add_theme_color_override(&"font_outline_color", INK)
	_line.add_theme_constant_override(&"outline_size", 8)
	col.add_child(_line)
	var version := Label.new()
	version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "0.0.1"))
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -120.0
	version.offset_top = -40.0
	version.offset_right = -16.0
	version.offset_bottom = -12.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.add_theme_color_override(&"font_color", Color("fff4d8"))
	version.add_theme_color_override(&"font_outline_color", INK)
	version.add_theme_constant_override(&"outline_size", 6)
	_root.add_child(version)
	_wave.resize(WAVE_POINTS + 3)
	_foam.resize(WAVE_POINTS + 1)
	var tw := create_tween()
	tw.tween_property(_logo, "pop", 1.0, LOGO_POP_SECONDS)


## Starts warming the world's materials (call once the world is built).
func start_warmup(world: Node, camera: Camera3D) -> void:
	_warmup = ShaderWarmup.new()
	_warmup.name = "ShaderWarmup"
	_warmup.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(_warmup)
	_warmup.finished.connect(_on_warm_done)
	_warmup.start(world, camera)


func _on_warm_done() -> void:
	_warm_done = true
	if _warmup != null:
		print("[Warmup] %d materials shown to the graphics card in %.2f s" % [_warmup.job_count(), _time])
		_warmup.queue_free()
		_warmup = null


func _process(delta: float) -> void:
	_time += delta
	_sky.queue_redraw()
	var target: float = _warmup.progress if _warmup != null else (1.0 if _warm_done else 0.0)
	# The bar never runs ahead of the clock, so short loads still fill smoothly.
	target = minf(target, _time / MIN_SECONDS)
	_bar.fraction = move_toward(_bar.fraction, target, delta * 1.5)
	_line.text = LINES[int(_time / LINE_SECONDS) % LINES.size()]
	if _warm_done and not _leaving and _time >= MIN_SECONDS and _bar.fraction >= 0.999:
		_leave()


## Keys: the splash is the last thing added, so it hears them first. It keeps
## them all (so Esc can't open the pause menu behind it), except F11 for
## fullscreen. Once everything is warm, any key skips the rest of the wait.
func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"toggle_fullscreen"):
		return
	get_viewport().set_input_as_handled()
	if _warm_done:
		_leave()


## Clicks land on the sky (it covers the screen), so they're handled here.
func _on_sky_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		_sky.accept_event()
		if _warm_done and not _leaving:
			_leave()


func _leave() -> void:
	_leaving = true
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_root, "modulate:a", 0.0, FADE_SECONDS)
	tw.tween_property(_logo, "scale", Vector2(1.15, 1.15), FADE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_logo.pivot_offset = _logo.size * 0.5
	tw.chain().tween_callback(_finish)


func _finish() -> void:
	done.emit()
	queue_free()


func _draw_sky() -> void:
	var s: Vector2 = _sky.size
	# Sky gradient.
	_sky.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0.0), s, Vector2(0.0, s.y)]),
			PackedColorArray([SKY_TOP, SKY_TOP, SKY_BOTTOM, SKY_BOTTOM]))
	# Sun with a toon halo.
	var sun := Vector2(s.x * 0.8, s.y * 0.22)
	_sky.draw_circle(sun, s.y * 0.16, Color(1.0, 0.97, 0.85, 0.25))
	_sky.draw_circle(sun, s.y * 0.1, Color(1.0, 0.97, 0.85, 0.45))
	_sky.draw_circle(sun, s.y * 0.06, SUN)
	# Puffy clouds drifting by.
	for k: int in 4:
		var cx: float = fposmod(float(k) * s.x * 0.31 + _time * (14.0 + float(k) * 5.0), s.x + 400.0) - 200.0
		var cy: float = s.y * (0.12 + 0.11 * float(k % 3))
		_cloud(Vector2(cx, cy), 46.0 + 14.0 * float(k % 2))
	# Two rows of rolling waves along the bottom.
	_wave_row(s, s.y * 0.86, 26.0, 1.0, WAVE_BACK)
	_wave_row(s, s.y * 0.92, 32.0, -1.4, WAVE_FRONT)


## A flat-bottomed toon cloud: ink edge, lavender belly, white top.
func _cloud(c: Vector2, r: float) -> void:
	var puffs: Array[Vector3] = [Vector3(-1.2, 0.25, 0.7), Vector3(-0.4, -0.15, 1.0),
			Vector3(0.6, 0.0, 0.85), Vector3(1.4, 0.3, 0.6)]
	var bottom := Rect2(c.x - r * 1.5, c.y, r * 3.25, r * 0.65)
	for p: Vector3 in puffs:
		_sky.draw_circle(c + Vector2(p.x, p.y) * r, r * p.z + 4.0, INK)
	_sky.draw_rect(bottom.grow(4.0), INK)
	for p: Vector3 in puffs:
		_sky.draw_circle(c + Vector2(p.x, p.y) * r, r * p.z, CLOUD_SHADE)
	_sky.draw_rect(bottom, CLOUD_SHADE)
	for p: Vector3 in puffs:
		_sky.draw_circle(c + Vector2(p.x, p.y - 0.12) * r, r * p.z * 0.94, CLOUD)


func _wave_row(s: Vector2, y: float, amp: float, speed: float, color: Color) -> void:
	for k: int in WAVE_POINTS + 1:
		var u: float = float(k) / float(WAVE_POINTS)
		var py: float = y + sin(u * TAU * 3.0 + _time * speed * 1.6) * amp * 0.5 + sin(u * TAU * 5.0 - _time * speed) * amp * 0.25
		_wave[k] = Vector2(u * s.x, py)
		_foam[k] = _wave[k]
	_wave[WAVE_POINTS + 1] = Vector2(s.x, s.y)
	_wave[WAVE_POINTS + 2] = Vector2(0.0, s.y)
	_sky.draw_colored_polygon(_wave, color)
	_sky.draw_polyline(_foam, INK, 9.0, true)
	_sky.draw_polyline(_foam, FOAM, 5.0, true)
