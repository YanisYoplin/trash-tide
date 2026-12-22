class_name Curtain
extends CanvasLayer
## A scene change, Trash Tide style: the tide comes in and covers the screen,
## the game does something slow behind it (building a fresh ocean), then the
## tide goes out again. SaveSystem owns it, so it survives the world being
## rebuilt.

const RISE_SECONDS: float = 0.45
const FALL_SECONDS: float = 0.6
const DEEP := Color("1f5fb8")
const MID := Color("2f7fe0")
const FOAM := Color("ffffff")
const POINTS: int = 48

## 0 = no water on screen, 1 = all water.
var _level: float = 0.0
var _goal: float = 0.0
var _time: float = 0.0
var _then := Callable()
var _hold_frames: int = 0
var _sea: Control
var _label: Label


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "Curtain"
	_sea = Control.new()
	_sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sea.draw.connect(_draw_sea)
	add_child(_sea)
	_label = UiTheme.big_label("", 44, UiTheme.CREAM, 12)
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_show(false)


func _show(on: bool) -> void:
	visible = on
	set_process(on)
	_sea.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func is_up() -> bool:
	return visible


## The tide comes in with a message; `then` runs once it covers everything.
func cover(text: String, then: Callable) -> void:
	_label.text = text
	_then = then
	_goal = 1.0
	_show(true)


## The tide goes out (after a couple of frames, so the first, slow frame of
## a new world stays hidden).
func lift() -> void:
	_hold_frames = 4
	_goal = 0.0


func _process(delta: float) -> void:
	var real: float = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	_time += real
	if _goal < 0.5 and _hold_frames > 0:
		_hold_frames -= 1
	else:
		_level = move_toward(_level, _goal, real / (RISE_SECONDS if _goal > 0.5 else FALL_SECONDS))
	_label.modulate.a = clampf((_level - 0.6) / 0.4, 0.0, 1.0)
	_sea.queue_redraw()
	if _level >= 1.0 and _then.is_valid():
		# One more frame with the water fully up before the slow work starts.
		var job: Callable = _then
		_then = Callable()
		await get_tree().process_frame
		await get_tree().process_frame
		job.call()
	elif _level <= 0.0 and _goal <= 0.0:
		_show(false)


func _draw_sea() -> void:
	var s: Vector2 = _sea.size
	var e: float = _level * _level * (3.0 - 2.0 * _level)
	var top: float = lerpf(s.y + 90.0, -110.0, e)
	_wave(s, top, 26.0, 1.9, FOAM)
	_wave(s, top + 16.0, 26.0, 1.9, MID)
	_wave(s, top + 80.0, 20.0, -2.6, DEEP)


func _wave(s: Vector2, y: float, amp: float, speed: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i: int in POINTS + 1:
		var x: float = s.x * float(i) / float(POINTS)
		pts.append(Vector2(x, y + sin(x * 0.011 + _time * speed) * amp + sin(x * 0.027 - _time * speed * 1.4) * amp * 0.35))
	if y > s.y + 60.0:
		return
	pts.append(Vector2(s.x, maxf(s.y, y + 100.0) + 10.0))
	pts.append(Vector2(0.0, maxf(s.y, y + 100.0) + 10.0))
	_sea.draw_colored_polygon(pts, color)
