class_name PriceMenu
extends CanvasLayer
## Where the streamer sets what each chat event costs. Every platform has its
## own page in its own currency: Bits on Twitch, coins on TikTok, dollars on
## YouTube, KICKs on Kick, Stars on Facebook. It starts with the game's prices.
##
## It pops up by itself the first time a chat is switched on in Settings >
## Stream. After that, open it from the button there or from the F2 panel.
## Every change saves at once and counts for the very next gift.
## The bottom row is for what viewers do for free: how much trash a new follower
## and each like bring (Settings.follow_pieces / like_pieces, all platforms).
## The rules (what a gift buys) live in ChatPrices.

signal closed

const DEF: StreamDef = preload("res://data/stream_events.tres")
const POP_SECONDS: float = 0.28
const WIDTH: float = 1450.0
## Room between the words and the rope around the edge.
const PADDING: int = 22
const BOX_WIDTH: float = 120.0
const UNIT_WIDTH: float = 62.0
const MARGIN: float = 32.0
const GOLD := Color("ffd23f")
const WARNING := Color("b8390e")
## The switches in Settings > Stream that bring in viewers.
const SWITCHES: Array[StringName] = [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]


## One price: an event, or what a sub counts as (event = null).
## Or a number of pieces kept in Settings (`setting`), with its on/off `switch`.
class Row:
	var key: String = ""
	var event: StreamEventDef
	var box: LineEdit
	var small: Label
	var unit: Label
	var setting: StringName = &""
	var switch: StringName = &""
	var check: CheckButton
	var most: int = ChatPrices.HIGHEST


var prices := ChatPrices.new(DEF)
var _platforms := PackedStringArray()
var _platform: String = ""
var _first_time: bool = false
var _is_open: bool = false
## We paused the game ourselves (opened from F2, not from the pause menu).
var _paused_by_us: bool = false
var _state_before: GameState.State = GameState.State.PLAYING
var _rows: Array[Row] = []
var _pop: float = 1.0

var _root: Control
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _tabs: HBoxContainer
var _headers: Dictionary[StringName, Label] = {}
var _reset: Button
var _done: Button


func _ready() -> void:
	name = "PriceMenu"
	layer = 95 # over the F2 panel, under the yes/no boxes
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"price_menu")
	_build()
	_root.visible = false


func is_open() -> bool:
	return _is_open


## The platforms of every chat that is switched on (empty = none are).
func in_use() -> PackedStringArray:
	var out := PackedStringArray()
	for switch: StringName in SWITCHES:
		if Settings.get(switch):
			for id: String in prices.platforms_of(switch, Settings.custom_platform):
				if not out.has(id):
					out.append(id)
	return out


## `platforms` = the pages to show (none = every platform). `first_time` =
## the chat was only just switched on, so say hello. `start` = the first page.
func open(platforms := PackedStringArray(), first_time: bool = false, start: String = "") -> void:
	if _is_open:
		return
	_is_open = true
	_first_time = first_time
	_platform = "" # the boxes still hold last time's page: don't save those
	prices.load_saved(Settings.event_prices)
	_platforms = platforms.duplicate()
	if _platforms.is_empty():
		for id: String in DEF.platform_ids:
			if id != "sim":
				_platforms.append(id)
		_platforms.append(ChatPrices.OTHER)
	_build_tabs()
	_show_page(start if _platforms.has(start) else _platforms[0])
	# The pause menu may be open underneath: don't let Enter press its buttons.
	get_viewport().gui_release_focus()
	_paused_by_us = not get_tree().paused
	if _paused_by_us:
		_state_before = GameState.state
		get_tree().paused = true
		GameState.set_state(GameState.State.PAUSED)
	_root.visible = true
	_root.modulate.a = 0.0
	AudioBus.play(&"ui_open")
	var tw := create_tween().set_parallel(true).set_ignore_time_scale(true)
	tw.tween_method(_set_pop, 0.86, 1.0, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_root, "modulate:a", 1.0, POP_SECONDS * 0.6)


func close() -> void:
	if not _is_open:
		return
	_commit_all()
	_is_open = false
	_root.visible = false
	if _paused_by_us:
		get_tree().paused = false
		GameState.set_state(_state_before)
	closed.emit()


# Esc (or B on a controller) goes back. The menu underneath mustn't see it.
func _input(event: InputEvent) -> void:
	if _is_open and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


# =============================================================================
# One platform's page
# =============================================================================

func _show_page(platform: String) -> void:
	_commit_all()
	_platform = platform
	for b: Node in _tabs.get_children():
		(b as Button).set_pressed_no_signal(b.get_meta(&"platform") == platform)
	var where: String = _platform_name(platform)
	var unit: String = DEF.currency(platform)
	var money: String = "dollars" if DEF.uses_money(platform) else unit
	_title.text = "SET YOUR PRICES" if _first_time else "EVENT PRICES"
	if _first_time:
		_subtitle.text = "Your chat is on! These are the game's prices for %s, in %s. Change any you like, or keep them all." % [where, money]
	else:
		_subtitle.text = "What viewers on %s pay for each event, in %s." % [where, money]
	for row: Row in _rows:
		# "$" goes in front of the number everywhere else, but the box is tidier without.
		if row.setting == &"":
			row.unit.text = "USD" if DEF.uses_money(platform) else unit
	_headers[&"help"].add_theme_color_override(&"font_color", _kind_color(&"help"))
	_headers[&"sabotage"].add_theme_color_override(&"font_color", _kind_color(&"sabotage"))
	_refresh()


## The other bridge's viewers go by the name typed for it, if there is one.
func _platform_name(id: String) -> String:
	if id != ChatPrices.OTHER:
		return DEF.platform_name(id)
	var typed: String = Settings.custom_platform.strip_edges()
	return DEF.platform_name(typed) if Settings.custom_on and not typed.is_empty() else "Other chats"


func _kind_color(kind: StringName) -> Color:
	var c: Color
	if Settings.colorblind_palette:
		c = DEF.help_color_colorblind if kind == &"help" else DEF.sabotage_color_colorblind
	else:
		c = DEF.help_color if kind == &"help" else DEF.sabotage_color
	return c.darkened(0.3) # readable on parchment


## Prices, hints and buttons for the page on screen.
func _refresh() -> void:
	for row: Row in _rows:
		var amount: int = _price(row)
		row.box.text = _box_text(row)
		row.small.remove_theme_color_override(&"font_color")
		if row.setting != &"":
			var on: bool = Settings.get(row.switch)
			row.check.set_pressed_no_signal(on)
			row.box.modulate.a = 1.0 if on else 0.45
			row.small.text = _free_hint(row.switch) if on else "Balloon drops off."
			continue
		if row.event == null:
			row.small.text = _sub_hint(amount)
			continue
		var event: StreamEventDef = row.event
		# Show the streamer's settings for a single act, before skills or merges.
		var power: float = Settings.event_power
		if event.kind == &"sabotage":
			power *= Settings.dump_power
		var pieces: int = maxi(roundi(event.pieces * power), 1)
		row.small.text = ("Cleans up to %s pieces." if event.kind == &"help" else "Dumps up to %s pieces.") % Economy.group_digits(pieces)
		var bigger: StreamEventDef = prices.hidden_by(_platform, event)
		if bigger != null:
			row.small.text = "Never happens: same price as %s." % bigger.display_name
			row.small.add_theme_color_override(&"font_color", WARNING)
		elif amount == ChatPrices.LOWEST:
			row.small.text += " Any gift buys it."
	_reset.disabled = not prices.is_changed(_platform)
	_done.text = "Keep these prices" if _first_time and _reset.disabled and _platforms.size() == 1 else "Done"


func _sub_hint(amount: int) -> String:
	var names := PackedStringArray()
	for kind: StringName in [&"help", &"sabotage"]:
		var event: StreamEventDef = prices.pick(kind, {_platform: amount})
		if event != null:
			names.append(event.display_name)
	return "Not enough for any event." if names.is_empty() else "Buys %s." % " or ".join(names)


## Follows and likes don't reach the game from everywhere.
func _free_hint(switch: StringName) -> String:
	if switch == &"follow_trash":
		return "Needs Streamer.bot or Social Stream." if _platform == "twitch" else "A pile with their name, once each."
	match _platform:
		"twitch":
			return "Twitch has no likes."
		"tiktok":
			return "Added up and dropped together."
	return "Works if your chat app passes them on."


func _box_text(row: Row) -> String:
	return Economy.group_digits(_price(row)) if row.setting != &"" else prices.box_text(_platform, _price(row))


func _price(row: Row) -> int:
	if row.setting != &"":
		return int(Settings.get(row.setting))
	return prices.sub_value(_platform) if row.event == null else prices.price(_platform, row.event)


# =============================================================================
# Changing a price
# =============================================================================

## Reads one box. Not a number? The old price comes back.
func _commit(row: Row) -> void:
	if _platform.is_empty() or row.box.text == _box_text(row):
		return
	var amount: int = prices.read_box(_platform if row.setting == &"" else ChatPrices.OTHER, row.box.text)
	if amount > 0:
		_set_price(row, amount)
	_save()


func _set_price(row: Row, amount: int) -> void:
	if row.setting == &"":
		prices.set_price(_platform, row.key, amount)
	else:
		Settings.set_value(&"stream", row.setting, clampi(amount, 1, row.most))


func _on_switch(on: bool, switch: StringName) -> void:
	_commit_all()
	Settings.set_value(&"stream", switch, on)
	_refresh()


func _commit_all() -> void:
	for row: Row in _rows:
		_commit(row)


func _on_step(row: Row, up: bool) -> void:
	_commit(row)
	_set_price(row, ChatPrices.step(_price(row), up))
	_save()


func _on_reset() -> void:
	prices.reset(_platform)
	_save()


func _save() -> void:
	var now: Dictionary = prices.to_save()
	if now != Settings.event_prices:
		Settings.set_value(&"stream", &"event_prices", now)
	_refresh()


# =============================================================================
# Building the menu
# =============================================================================

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.2, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(WIDTH, 0.0)
	_panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD, 7, 18))
	_panel.resized.connect(_fit)
	_panel.minimum_size_changed.connect(_fit)
	_root.add_child(_panel)
	get_viewport().size_changed.connect(_fit)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override(&"margin_left", PADDING)
	pad.add_theme_constant_override(&"margin_right", PADDING)
	_panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	pad.add_child(col)
	_title = _label("", &"TitleLabel")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_subtitle = _label("", &"Label")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_subtitle)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override(&"separation", 8)
	col.add_child(_tabs)

	# Help on the left, sabotage on the right.
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 40)
	col.add_child(sides)
	for kind: StringName in [&"help", &"sabotage"]:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override(&"separation", 10)
		sides.add_child(side)
		var head: Label = _label("+  Chat helps" if kind == &"help" else "!  Chat sabotages", &"HeaderLabel")
		_headers[kind] = head
		side.add_child(head)
		for event: StreamEventDef in DEF.events_of(kind):
			side.add_child(_make_row(String(event.id), event.display_name, event))
	col.add_child(_separator())
	col.add_child(_make_row(ChatPrices.SUB, "Each sub, membership or gifted sub counts as", null))
	col.add_child(_separator())
	col.add_child(_label("Free for viewers  ·  the same on every platform", &"HeaderLabel"))
	var free := HBoxContainer.new()
	free.add_theme_constant_override(&"separation", 40)
	col.add_child(free)
	free.add_child(_make_free_row("Each new follower drops", &"follow_trash", &"follow_pieces", Settings.MOST_FOLLOW_PIECES))
	free.add_child(_make_free_row("Each like drops", &"like_trash", &"like_pieces", Settings.MOST_LIKE_PIECES))
	col.add_child(_separator())

	var note: Label = _label("A gift buys the priciest event it can pay for. Smaller gifts get a shout-out and count toward active team goals. "
			+ "Free chat commands don't use these prices.", &"SmallLabel")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 18)
	col.add_child(buttons)
	_reset = _button("Back to the game's prices", _on_reset)
	buttons.add_child(_reset)
	_done = _button("Done", close)
	_done.custom_minimum_size.x = 240.0
	buttons.add_child(_done)


func _build_tabs() -> void:
	for old: Node in _tabs.get_children():
		_tabs.remove_child(old)
		old.queue_free()
	# One platform needs no tabs: the line above already names it.
	_tabs.visible = _platforms.size() > 1
	var group := ButtonGroup.new()
	for id: String in _platforms:
		var b: Button = _button(_platform_name(id), _show_page.bind(id))
		b.set_meta(&"platform", id)
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var sb := UiTheme.panel_box(GOLD, UiTheme.INK, 3, 12)
			sb.shadow_size = 0
			sb.set_content_margin_all(8.0)
			b.add_theme_stylebox_override(state, sb)
		b.add_theme_color_override(&"font_pressed_color", UiTheme.INK)
		b.add_theme_color_override(&"font_hover_pressed_color", UiTheme.INK)
		b.add_theme_color_override(&"font_outline_color", Color.TRANSPARENT)
		_tabs.add_child(b)


## Name and hint on the left; - [price] + and the currency on the right.
func _make_row(key: String, text: String, event: StreamEventDef) -> Control:
	var row := Row.new()
	row.key = key
	row.event = event
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 6)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", -2)
	line.add_child(words)
	words.add_child(_label(text, &"Label"))
	row.small = _label("", &"SmallLabel")
	words.add_child(row.small)
	line.add_child(_step_button("-", _on_step.bind(row, false)))
	row.box = LineEdit.new()
	row.box.custom_minimum_size = Vector2(BOX_WIDTH, 0.0)
	row.box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.box.max_length = 12
	row.box.select_all_on_focus = true
	row.box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_box(row.box)
	row.box.text_submitted.connect(func(_text: String) -> void: _commit(row))
	row.box.focus_exited.connect(func() -> void: _commit(row))
	line.add_child(row.box)
	line.add_child(_step_button("+", _on_step.bind(row, true)))
	row.unit = _label("", &"Label")
	row.unit.custom_minimum_size = Vector2(UNIT_WIDTH, 0.0)
	row.unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(row.unit)
	_rows.append(row)
	return line


## A row for something free: an on/off box in front, and pieces to drop.
func _make_free_row(text: String, switch: StringName, setting: StringName, most: int) -> Control:
	var line: Control = _make_row(String(setting), text, null)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: Row = _rows[-1]
	row.setting = setting
	row.switch = switch
	row.most = most
	row.unit.text = "pieces"
	row.check = CheckButton.new()
	row.check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.check.toggled.connect(_on_switch.bind(switch))
	line.add_child(row.check)
	line.move_child(row.check, 0)
	return line


## A cream box with dark numbers, like a price tag.
func _style_box(box: LineEdit) -> void:
	for state: StringName in [&"normal", &"focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.CREAM
		sb.border_color = UiTheme.TEAL if state == &"focus" else UiTheme.WOOD
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(6.0)
		box.add_theme_stylebox_override(state, sb)
	box.add_theme_color_override(&"font_color", UiTheme.INK)
	box.add_theme_color_override(&"caret_color", UiTheme.INK)
	box.add_theme_color_override(&"selection_color", Color(GOLD, 0.7))
	box.add_theme_color_override(&"font_selected_color", UiTheme.INK)
	box.add_theme_font_size_override(&"font_size", 22)


func _label(text: String, look: StringName) -> Label:
	var l := Label.new()
	l.text = text
	if look != &"Label":
		l.theme_type_variation = look
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


## A line thick enough to survive a small window.
func _separator() -> HSeparator:
	var line := StyleBoxLine.new()
	line.color = Color(UiTheme.WOOD, 0.5)
	line.thickness = 2
	var s := HSeparator.new()
	s.add_theme_stylebox_override(&"separator", line)
	return s


func _step_button(text: String, action: Callable) -> Button:
	var b: Button = _button(text, action)
	b.custom_minimum_size = Vector2(46.0, 0.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _set_pop(value: float) -> void:
	_pop = value
	_fit()


## In the middle of the screen, shrunk if it wouldn't fit (big UI scale).
func _fit() -> void:
	if _panel == null or not is_inside_tree():
		return
	var room: Vector2 = get_viewport().get_visible_rect().size
	var least: Vector2 = _panel.get_combined_minimum_size()
	if _panel.size != least:
		_panel.size = least
	var free: Vector2 = room - Vector2.ONE * MARGIN
	var s: float = minf(1.0, minf(free.x / maxf(least.x, 1.0), free.y / maxf(least.y, 1.0))) * _pop
	_panel.scale = Vector2.ONE * s
	_panel.position = (room - least * s) * 0.5
