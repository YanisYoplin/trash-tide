class_name WinScreen
extends CanvasLayer
## The stats screen after the win dance (spec section 18): how long you took,
## what you picked up, your best combo, and what chat did. The numbers pop in
## one after another and count up. From here you can roll the credits, keep
## sailing, or start New Ocean+.

signal credits_wanted
signal keep_sailing
signal new_ocean_wanted

const FIRST_ROW_AT: float = 0.55
const ROW_EVERY: float = 0.2
const COUNT_SECONDS: float = 0.7
const POP_SECONDS: float = 0.3
const NUMBER := Color("1f6f66")


class Row:
	var root: Control
	var value: Label
	var number: float = 0.0
	## Turns the number (while it counts up) into text.
	var words := Callable()
	var shown: bool = false


var world: World
var _root: Control
var _title: Label
var _rows: Array[Row] = []
var _open: bool = false
var _t: float = 0.0


func setup(the_world: World) -> void:
	world = the_world
	name = "WinScreen"
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	_t = 0.0
	_build()
	visible = true
	set_process(true)
	AudioBus.play(&"banner_slam")


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	set_process(false)
	_root.queue_free()
	_rows.clear()


# Esc = keep sailing (but not while a question or the credits are on top).
func _input(event: InputEvent) -> void:
	if not _open or not event.is_action_pressed(&"pause"):
		return
	if get_tree().get_first_node_in_group(&"story_dialog") != null:
		return
	var credits := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	if credits != null and credits.is_open():
		return
	get_viewport().set_input_as_handled()
	keep_sailing.emit()


func _process(delta: float) -> void:
	_t += delta
	# The title slams in, like the milestone banners.
	var s: float
	if _t < 0.18:
		s = lerpf(2.6, 1.0, pow(_t / 0.18, 2.0))
	else:
		s = 1.0 + 0.12 * exp(-(_t - 0.18) * 6.0) * cos((_t - 0.18) * 20.0) + 0.012 * sin(_t * 1.8)
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2(s, s)
	for i: int in _rows.size():
		var r: Row = _rows[i]
		var t: float = _t - FIRST_ROW_AT - float(i) * ROW_EVERY
		if t < 0.0:
			continue
		if not r.shown:
			r.shown = true
			AudioBus.play(&"plip", float(mini(i, 12)))
		var u: float = clampf(t / POP_SECONDS, 0.0, 1.0)
		r.root.modulate.a = u
		r.root.pivot_offset = r.root.size * 0.5
		r.root.scale = Vector2.ONE * (1.0 + 0.25 * sin(u * PI) * (1.0 - u))
		var c: float = clampf(t / COUNT_SECONDS, 0.0, 1.0)
		r.value.text = r.words.call(r.number * (1.0 - pow(1.0 - c, 3.0)))


# =============================================================================
# Building it
# =============================================================================

func _build() -> void:
	_rows.clear()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 26.0
	col.offset_bottom = -30.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 14)
	_root.add_child(col)
	_title = UiTheme.big_label("THE OCEAN IS CLEAN!" if GameState.percent_cleaned >= 100.0 else "WHAT A CLEAN-UP!",
			92, Color("ffd23f"), 24)
	col.add_child(_title)
	var sides := HBoxContainer.new()
	sides.alignment = BoxContainer.ALIGNMENT_CENTER
	sides.add_theme_constant_override(&"separation", 22)
	col.add_child(sides)
	var log_book: VBoxContainer = _panel(sides, "CAPTAIN'S LOG" if GameState.ocean_number <= 1
			else "CAPTAIN'S LOG  ·  OCEAN %d" % GameState.ocean_number, 640.0)
	_fill_log(log_book)
	var stats: StreamStats = world.stream.stats
	if stats.helped > 0 or stats.dumped > 0:
		_fill_chat(_panel(sides, "YOUR CHAT", 480.0), stats)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 18)
	col.add_child(buttons)
	_button(buttons, "Roll the credits", credits_wanted.emit)
	_button(buttons, "Keep sailing", keep_sailing.emit)
	if GameState.won:
		_button(buttons, "New Ocean+", new_ocean_wanted.emit)


func _panel(parent: Control, heading: String, width: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0.0)
	p.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD, 7, 18))
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 5)
	p.add_child(col)
	var head := Label.new()
	head.theme_type_variation = &"HeaderLabel"
	head.add_theme_font_size_override(&"font_size", 32)
	head.text = heading
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	return col


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(250, 62)
	b.add_theme_font_size_override(&"font_size", 26)
	b.pressed.connect(func() -> void: action.call())
	parent.add_child(b)


func _fill_log(col: VBoxContainer) -> void:
	var g := GameState
	var big: Callable = func(v: float) -> String: return Economy.group_digits(int(v))
	_row(col, &"moon", "Time at sea", g.play_time_seconds, long_time)
	_row(col, &"net", "Pieces collected", float(g.pieces_collected), big)
	_row(col, &"coins", "Coins earned", g.lifetime_coins, func(v: float) -> String: return Economy.format_big(floorf(v)))
	_row(col, &"duck", "Golden ducks", float(g.golden_ducks), big)
	_row(col, &"combo", "Best combo", g.combo.best, func(v: float) -> String: return "x%.1f" % maxf(v, 1.0))
	_row(col, &"eco", "Eco Points earned", float(g.lifetime_eco_points), big)
	var boat: BoatDef = g.progress.boat
	_row(col, &"boat", "Your boat", float(boat.tier),
			func(v: float) -> String: return "%s (size %d)" % [boat.display_name, roundi(v)])
	if g.oceans_cleaned > 1:
		_row(col, &"star", "Oceans cleaned", float(g.oceans_cleaned), big)


func _fill_chat(col: VBoxContainer, stats: StreamStats) -> void:
	var big: Callable = func(v: float) -> String: return Economy.group_digits(int(v))
	_row(col, &"heart", "Chat cleaned", float(stats.helped), big)
	_row(col, &"chat", "Chat dumped", float(stats.dumped), big)
	for k: int in 2:
		var top: Array = stats.top(&"help" if k == 0 else &"sabotage", 3)
		if top.is_empty():
			continue
		var head := Label.new()
		head.theme_type_variation = &"HeaderLabel"
		head.text = "Top helpers" if k == 0 else "Top trash dumpers"
		col.add_child(head)
		for e: Array in top:
			_row(col, &"star" if k == 0 else &"sticky", _short(String(e[0])), float(int(e[1])), big)


static func _short(viewer: String) -> String:
	return viewer if viewer.length() <= 18 else viewer.left(17) + "..."


func _row(col: VBoxContainer, icon: StringName, label: String, number: float, words: Callable) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	line.modulate.a = 0.0
	col.add_child(line)
	var pic := IconView.new()
	pic.icon = icon
	pic.custom_minimum_size = Vector2(44, 44)
	line.add_child(pic)
	var what := Label.new()
	what.text = label
	what.add_theme_font_size_override(&"font_size", 24)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(what)
	var value := Label.new()
	value.add_theme_font_override(&"font", UiTheme.display_font())
	value.add_theme_font_size_override(&"font_size", 30)
	value.add_theme_color_override(&"font_color", NUMBER)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	var r := Row.new()
	r.root = line
	r.value = value
	r.number = number
	r.words = words
	_rows.append(r)


## "3 h 41 min 5 s".
static func long_time(seconds: float) -> String:
	var s: int = int(seconds)
	@warning_ignore("integer_division")
	var hours: int = s / 3600
	@warning_ignore("integer_division")
	var minutes: int = (s / 60) % 60
	if hours > 0:
		return "%d h %d min" % [hours, minutes]
	return "%d min %d s" % [minutes, s % 60]
