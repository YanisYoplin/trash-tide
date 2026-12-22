class_name WinSummary
extends CanvasLayer
## The captain's log at the end of the dance (spec section 18). World owns
## the pause and the voyage change. This screen only reports the result and
## sends back one choice, so it can never start the next ocean twice.

signal keep_sailing
signal new_ocean

const PAGE_WIDTH: float = 1120.0
const POP_SECONDS: float = 0.28 # Same bounce as the shop and Sea Chart.
const SEA := Color("10515d")
const GOLD := Color("ffda60")

var _dim: ColorRect
var _page: PanelContainer


func setup(world: World) -> void:
	name = "WinSummary"
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.view.release_mouse()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.09, 0.18, 0.6)
	_dim.theme = UiTheme.get_theme()
	add_child(_dim)
	_page = PanelContainer.new()
	_page.custom_minimum_size.x = PAGE_WIDTH
	_page.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD_DARK, 8, 26))
	_dim.add_child(_page)
	var logbook := VBoxContainer.new()
	logbook.add_theme_constant_override(&"separation", 14)
	_page.add_child(logbook)
	_header(logbook)
	_results(logbook)
	_chat(logbook, world.stream.stats, world.stream.def)
	_choices(logbook, world.field.size)
	AudioBus.play(&"page_turn")

	# Let the paper grow to fit a full leaderboard or shrink for a solo voyage.
	_dim.resized.connect(_place)
	_page.resized.connect(_place)
	_page.reset_size()
	_place(0.9)
	_dim.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_ignore_time_scale(true)
	tw.tween_property(_dim, "modulate:a", 1.0, POP_SECONDS * 0.7)
	tw.tween_method(_place, 0.9, 1.0, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The whole log stays on screen, including both choices, even at high UI
## scale. In Streamer Mode, leave the webcam side of the screen free.
func _place(pop: float = 1.0) -> void:
	var room := Rect2(Vector2.ZERO, _dim.size)
	var zoom: float = 1.0
	if Settings.streamer_mode:
		zoom = Settings.streamer_hud_scale
		var corner: int = Settings.webcam_corner
		if corner != Settings.WebcamCorner.NONE:
			var camera_width: float = room.size.x * Settings.webcam_width
			room.size.x -= camera_width
			if corner == Settings.WebcamCorner.TOP_LEFT or corner == Settings.WebcamCorner.BOTTOM_LEFT:
				room.position.x += camera_width
	var fit: Vector2 = room.size / _page.size
	zoom = minf(zoom, minf(fit.x, fit.y) * 0.94)
	_page.pivot_offset = _page.size * 0.5
	_page.position = (room.get_center() - _page.pivot_offset).round()
	_page.scale = Vector2.ONE * zoom * pop


func _header(book: VBoxContainer) -> void:
	var banner: HBoxContainer = _row(_inset(book, SEA, UiTheme.INK))
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(banner, &"star", 78)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override(&"separation", 0)
	banner.add_child(titles)
	var title: Label = _text(titles, "THE OCEAN IS CLEAN!", 56, UiTheme.CREAM)
	title.add_theme_color_override(&"font_outline_color", UiTheme.INK)
	title.add_theme_constant_override(&"outline_size", 10)
	var voyage: String = "Ocean %d   ·   100.0000%% clean   ·   %.2fx Recycler earnings" % [
		GameState.ocean_number, GameState.ocean_multiplier()]
	_text(titles, voyage, 23, GOLD, true)
	_icon(banner, &"star", 78)


func _results(book: VBoxContainer) -> void:
	# Purchases reduce the purse, not earnings. Subtract the lifetime totals
	# at departure so the next ocean's haul doesn't include this one's.
	var pieces: int = GameState.pieces_collected - GameState.ocean_start_pieces
	var earned: float = GameState.lifetime_coins - GameState.ocean_start_coins
	var voyage: HBoxContainer = _row(book)
	_stat(voyage, &"quick", "Cleanup time", _duration(GameState.ocean_time_seconds), _duration(GameState.play_time_seconds))
	_stat(voyage, &"net", "Pieces collected", Economy.group_digits(pieces), Economy.group_digits(GameState.pieces_collected))
	_stat(voyage, &"coins", "Coins earned", Economy.format_big(earned), Economy.format_big(GameState.lifetime_coins))
	var records: HBoxContainer = _row(book)
	var boat: BoatDef = GameState.progress.boat
	_stat(records, &"boat", "Boat tier %d" % boat.tier, boat.display_name)
	_stat(records, &"duck", "Golden ducks · lifetime", Economy.group_digits(GameState.golden_ducks))
	_stat(records, &"combo", "Best combo · lifetime", "x%.2f" % GameState.best_combo)


func _stat(parent: HBoxContainer, icon_id: StringName, caption: String, value: String, total: String = "") -> void:
	var card: HBoxContainer = _row(_inset(parent, UiTheme.CREAM, UiTheme.PARCHMENT_DARK))
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(card, icon_id, 60)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	card.add_child(col)
	_text(col, caption, 20, UiTheme.WOOD_DARK, true)
	_text(col, value, 34, SEA)
	# On the first clear, the voyage and lifetime numbers are identical.
	if not total.is_empty() and (GameState.ocean_number > 1 or GameState.play_time_seconds > GameState.ocean_time_seconds):
		_text(col, "Lifetime: " + total, 18, UiTheme.WOOD_DARK, true)


func _duration(seconds: float) -> String:
	var t: int = int(seconds)
	# Whole hours, minutes, seconds. Never wrap at 24 hours.
	@warning_ignore("integer_division")
	return "%d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60]


# --- Chat credits -------------------------------------------------------------

func _chat(book: VBoxContainer, stats: StreamStats, stream_def: StreamDef) -> void:
	var boards: HBoxContainer = _row(book)
	for side: StringName in [&"help", &"sabotage"]:
		var helping: bool = side == &"help"
		var accent: Color = stream_def.help_color if helping else stream_def.sabotage_color
		if Settings.colorblind_palette:
			accent = stream_def.help_color_colorblind if helping else stream_def.sabotage_color_colorblind
		var board := VBoxContainer.new()
		board.add_theme_constant_override(&"separation", 3)
		_inset(boards, UiTheme.PARCHMENT, accent.darkened(0.18)).add_child(board)
		var action: String = "Chat helped" if helping else "Chat dumped"
		var count: int = stats.helped if helping else stats.dumped
		_text(board, "%s: %s" % [action, Economy.group_digits(count)], 27, UiTheme.INK)
		var rows: Array = stats.top(side, stream_def.leaderboard_size)
		if not rows.is_empty():
			var heading: String = "Top helpers" if helping else "Top saboteurs"
			_text(board, heading + " this session", 19, UiTheme.WOOD_DARK, true)
			for i: int in rows.size():
				_viewer(board, stream_def, i + 1, rows[i])


## Keep the platform and piece count separate so a long name can't push
## either off the page. StreamManager has already cleaned each name.
func _viewer(board: VBoxContainer, stream_def: StreamDef, rank: int, entry: Array) -> void:
	var line: HBoxContainer = _row(board)
	var platform: String = String(entry[2])
	_text(line, "%d." % rank, 20, UiTheme.WOOD_DARK)
	var tag: Label = _text(line, stream_def.platform_name(platform), 16, Color.WHITE, true)
	var badge := StyleBoxFlat.new()
	badge.bg_color = stream_def.platform_color(platform).darkened(0.25)
	badge.set_corner_radius_all(6)
	tag.add_theme_stylebox_override(&"normal", badge)
	tag.custom_minimum_size.x = 96.0
	tag.clip_text = true
	tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var who: Label = _text(line, String(entry[0]), 19, UiTheme.INK, true)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.custom_minimum_size.x = 100.0
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(line, Economy.group_digits(int(entry[1])), 21, SEA)


# --- Decision -----------------------------------------------------------------

func _choices(book: VBoxContainer, side: int) -> void:
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override(&"separation", 1)
	book.add_child(copy)
	# The bonus keeps growing even once the ocean reaches its size limit.
	var destination: String = "a larger ocean" if side < GameState.OCEANS.max_side else "a fresh ocean"
	var preview: String = "New Ocean+: start %s at 0%% clean with permanent %.2fx Recycler earnings."
	_text(copy, preview % [destination, GameState.next_ocean_multiplier()], 25, SEA)
	_text(copy, "You keep your boat, gear, skills, coins, Eco Points and lifetime totals.", 22, UiTheme.INK, true)
	var actions: HBoxContainer = _row(book)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 34)
	var stay: Button = _button(actions, "Keep Sailing", false)
	var sail: Button = _button(actions, "New Ocean+", true)
	# Don't let Tab or the D-pad move focus onto a menu behind the log.
	for b: Button in [stay, sail]:
		var other: NodePath = b.get_path_to(sail if b == stay else stay)
		b.focus_next = other
		b.focus_previous = other
		b.focus_neighbor_left = other
		b.focus_neighbor_right = other
		b.focus_neighbor_top = other
		b.focus_neighbor_bottom = other
	stay.grab_focus()


func _button(parent: HBoxContainer, caption: String, fresh: bool) -> Button:
	var b := Button.new()
	b.name = "NewOcean" if fresh else "KeepSailing"
	b.text = caption
	b.custom_minimum_size = Vector2(340, 62)
	b.add_theme_font_size_override(&"font_size", 32)
	# UiTheme normally hides keyboard focus. Here the gold ring shows exactly
	# which destination Enter will choose.
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = StoryBox.BRASS_DARK
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(17)
	ring.set_expand_margin_all(6.0)
	b.add_theme_stylebox_override(&"focus", ring)
	parent.add_child(b)
	if fresh:
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var block := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			match state:
				&"normal": block.bg_color = Color("187f77")
				&"hover": block.bg_color = UiTheme.TEAL
				&"pressed": block.bg_color = SEA
			b.add_theme_stylebox_override(state, block)
	b.pressed.connect(_choose.bind(fresh))
	return b


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_choose(false)
	elif event.is_action_pressed(&"toggle_cheats") or event.is_action_pressed(&"toggle_stream_sim"):
		get_viewport().set_input_as_handled()


func _choose(fresh: bool) -> void:
	if not visible:
		return
	visible = false
	if fresh:
		new_ocean.emit()
	else:
		keep_sailing.emit()


# --- Shared paper, type and pictures ------------------------------------------

func _inset(parent: Container, paper: Color, edge: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := UiTheme.panel_box(paper, edge, 3, 16)
	box.shadow_size = 0
	box.set_content_margin_all(11.0)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return panel


func _row(parent: Container) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	parent.add_child(line)
	return line


func _text(parent: Container, words: String, pixels: int, ink: Color, body: bool = false) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", UiTheme.body_font(800) if body else UiTheme.display_font())
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", ink)
	parent.add_child(label)
	return label


func _icon(parent: Container, id: StringName, pixels: float) -> void:
	var picture := IconView.new()
	picture.icon = id
	picture.custom_minimum_size = Vector2.ONE * pixels
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(picture)
