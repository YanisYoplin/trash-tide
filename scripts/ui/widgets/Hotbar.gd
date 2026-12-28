class_name Hotbar
extends Control
## The tool hotbar (Phase 3), bottom middle of the screen: one wooden slot per
## tool slot on your boat, with the tool's picture and its current binding.
## The tool in your hands sits raised with a gold rim; a shadow sweeps round a
## slot while its tool recharges. Switching tools pops the new slot and shows
## the tool's name for a moment.

const SLOT: float = 74.0
const GAP: float = 12.0
const LIFT: float = 10.0
const INK := Color("2b1a0e")
const WOOD := Color("8e5a2e")
const WOOD_DARK := Color("6a3f1d")
const PARCHMENT := Color("f6e6bd")
const EMPTY := Color(0.96, 0.9, 0.74, 0.55)
const GOLD := Color("ffd23f")
const RECHARGE := Color(0.1, 0.06, 0.12, 0.45)
const NAME_SECONDS: float = 1.6
const PIE_STEPS: int = 24

## Reads how recharged the tool in your hands is (0..1). Set by the HUD.
var charge_source: Callable
var cutter_source: Callable
var _drawn_cutter: float = 1.0
var _slots: Array[ToolDef] = []
var _active: int = 0
var _pop: float = 0.0
var _name_label: Label
var _name_timer: float = 0.0
var _box := StyleBoxFlat.new()
var _key_font: Font
var _keys := PackedStringArray()
var _key_sizes := PackedInt32Array()
var _previous := ShortcutBadge.new()
var _next := ShortcutBadge.new()
var _side_room: float = 0.0
var _pie := PackedVector2Array()
var _drawn_charge: float = -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_corner_radius_all(14)
	_box.set_border_width_all(4)
	_box.border_width_bottom = 7
	_box.anti_aliasing = true
	_pie.resize(PIE_STEPS + 2)
	_key_font = UiTheme.display_font()
	_name_label = Label.new()
	_name_label.add_theme_font_override(&"font", UiTheme.display_font())
	_name_label.add_theme_font_size_override(&"font_size", 28)
	_name_label.add_theme_color_override(&"font_color", Color("fff4d8"))
	_name_label.add_theme_color_override(&"font_outline_color", INK)
	_name_label.add_theme_constant_override(&"outline_size", 10)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)
	add_child(_previous)
	add_child(_next)
	EventBus.hotbar_changed.connect(_reload)
	EventBus.tool_changed.connect(_on_tool_changed)
	EventBus.controls_changed.connect(_name_keys)


func _ready() -> void:
	_reload()


func _reload() -> void:
	var p: Progress = GameState.progress
	if p == null:
		return
	_slots = p.slots.duplicate()
	_active = p.active_slot
	if _keys.size() != _slots.size():
		_name_keys()
	else:
		_layout()


## Count both button badges as part of the bar so chat and cargo won't cover
## them. Allow the same room on each side to keep the tools centered.
func _layout() -> void:
	var stepping: bool = InputDefaults.using_pad and _slots.size() - _slots.count(null) > 1
	_previous.visible = stepping
	_next.visible = stepping
	_side_room = 0.0
	if stepping:
		_side_room = maxf(_previous.size.x, _next.size.x) + GAP
	var width: float = maxf(float(_slots.size()) * (SLOT + GAP) - GAP, 0.0) + 2.0 * _side_room
	custom_minimum_size = Vector2(width, SLOT + LIFT)
	if stepping:
		var y: float = (SLOT - ShortcutBadge.HEIGHT) * 0.5 + LIFT
		_previous.position = Vector2(_side_room - GAP - _previous.size.x, y)
		_next.position = Vector2(width - _side_room + GAP, y)
	_name_label.size = Vector2(maxf(width, 360.0), 40.0)
	_name_label.position = Vector2((width - _name_label.size.x) * 0.5, -46.0)
	queue_redraw()


## Measure when the bindings or slot count change, not on each recharge frame.
func _name_keys() -> void:
	_keys.resize(_slots.size())
	_key_sizes.resize(_slots.size())
	if InputDefaults.using_pad:
		_previous.set_action(&"previous_tool")
		_next.set_action(&"next_tool")
		_previous.reset_size()
		_next.reset_size()
		_layout()
		return
	for i: int in _slots.size():
		var key: String = InputDefaults.hint(PlayerControl.TOOL_ACTIONS[i])
		key = key.replace("Left click", "LMB").replace("Right click", "RMB").replace("Middle click", "MMB")
		key = key.replace("Mouse ", "M").replace("Backspace", "Backsp").replace("Keypad ", "KP ")
		key = key.replace("PageDown", "PgDn").replace("PageUp", "PgUp").replace("PrintScreen", "PrtSc")
		var font_size: int = 22
		while font_size > 13 and _key_font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > SLOT - 16.0:
			font_size -= 1
		_keys[i] = key
		_key_sizes[i] = font_size
	_layout()


func _on_tool_changed(tool: ToolDef, slot: int) -> void:
	_reload()
	_active = slot
	_pop = 1.0
	_name_label.text = tool.display_name
	_name_timer = NAME_SECONDS if Settings.popups == Settings.Popups.ALL else 0.0


func _process(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 3.0)
	_name_timer = maxf(_name_timer - delta, 0.0)
	_name_label.modulate.a = clampf(_name_timer / 0.4, 0.0, 1.0)
	# Redraw only while something moves.
	var charge: float = charge_source.call() if charge_source.is_valid() else 1.0
	var cutter: float = cutter_source.call() if cutter_source.is_valid() else 1.0
	if _pop > 0.0 or charge != _drawn_charge or cutter != _drawn_cutter:
		queue_redraw()


func _draw() -> void:
	var charge: float = charge_source.call() if charge_source.is_valid() else 1.0
	_drawn_charge = charge
	_drawn_cutter = cutter_source.call() if cutter_source.is_valid() else 1.0
	for i: int in _slots.size():
		var active: bool = i == _active
		var lift: float = (LIFT if active else 0.0) + (_pop * 6.0 if active else 0.0)
		var grow: float = 1.0 + (_pop * 0.12 if active else 0.0)
		var size_now: float = SLOT * grow
		var center := Vector2(_side_room + float(i) * (SLOT + GAP) + SLOT * 0.5, SLOT * 0.5 + LIFT - lift)
		var r := Rect2(center - Vector2(size_now, size_now) * 0.5, Vector2(size_now, size_now))
		var t: ToolDef = _slots[i]
		_box.bg_color = PARCHMENT if t != null else EMPTY
		_box.border_color = GOLD if active else WOOD
		_box.shadow_color = Color(0.05, 0.03, 0.1, 0.35)
		_box.shadow_size = 6 if active else 3
		draw_style_box(_box, r)
		if t != null:
			ShopIcons.paint(self, t.icon, r.grow(-size_now * 0.14))
			var fill: float = charge if active else (_drawn_cutter if t.kind == &"cutter" else 1.0)
			if fill < 0.98:
				# Recharge sweep: a shadow pie that shrinks as the tool gets ready.
				_pie[0] = center
				for k: int in PIE_STEPS + 1:
					var a: float = -PI * 0.5 + TAU * (1.0 - fill) * float(k) / float(PIE_STEPS)
					_pie[k + 1] = center + Vector2(cos(a), sin(a)) * size_now * 0.42
				draw_colored_polygon(_pie, RECHARGE)
		if not InputDefaults.using_pad:
			_draw_key(r.position + Vector2(8.0, 24.0), _keys[i], _key_sizes[i], active)


func _draw_key(at: Vector2, key: String, font_size: int, active: bool) -> void:
	draw_string_outline(_key_font, at, key, HORIZONTAL_ALIGNMENT_LEFT, SLOT - 16.0, font_size, 6, INK)
	draw_string(_key_font, at, key, HORIZONTAL_ALIGNMENT_LEFT, SLOT - 16.0, font_size,
			GOLD if active else Color("fff4d8"))
