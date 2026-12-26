class_name SkillTreeScreen
extends CanvasLayer
## The sea-chart skill tree (spec section 11). Press K (K or Esc closes).
##
## A full-screen old parchment map. Five branches of stops spread out from
## the Captain in the middle: Collector, Recycler, Navigator, Automation and
## Streamer. Spend Eco Points (from % milestones and golden ducks) on stops
## next to ones you own. Hover a stop to see exactly what it does. The
## Captain's Mastery page lets you spend extra points on repeatable ranks.
##
## The world keeps running behind it (like the shop): you just can't grab
## or steer while the chart is open.

const POP_SECONDS: float = 0.28
const TOOLTIP_WIDTH: float = 400.0
const TOOLTIP_OFFSET := Vector2(28.0, 24.0)
const KIND_NAMES: PackedStringArray = ["START", "SMALL STOP", "NOTABLE", "KEYSTONE"]
const OWNED_GREEN := Color("2f7a2a")
const NOTE_RED := Color("b5432a")
const EFFECT_COLOR := Color("1f6f66")
## How fast the arrow keys / WASD pan the chart (chart units per second).
const KEY_PAN_SPEED: float = 700.0

var tree: SkillTreeDef
var perks: PerksDef

var _root: Control
var _paper: ColorRect
var _paper_mat: ShaderMaterial
var _chart: SeaChart
var _mastery: MasteryPage
var _page_button: Button
var _pad_active: bool = false
var _selected: SkillNodeDef
var _rank_grid: GridContainer
var _rank_buttons: Array[Button] = []
var _rank_index: int = 0
var _rank_ring: Panel
var _eco_label: Label
var _eco_pill: PanelContainer
var _owned_label: Label
var _tooltip: PanelContainer
var _tip_title: Label
var _tip_kind: Label
var _tip_effect: Label
var _tip_about: Label
var _tip_foot: Label
var _tip_node: SkillNodeDef
var _open: bool = false
var _foot: Label
var _first_open: bool = true
var _perk_numbers: Dictionary = {}


func setup(skill_tree: SkillTreeDef, perks_def: PerksDef) -> void:
	tree = skill_tree if skill_tree != null else SkillTreeDef.new()
	perks = perks_def if perks_def != null else PerksDef.new()
	name = "SkillTreeScreen"
	layer = 41
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_perk_numbers()
	_build()
	_root.visible = false
	EventBus.eco_points_changed.connect(_on_eco_points_changed)
	EventBus.controls_changed.connect(_on_controls_changed)


func _on_controls_changed() -> void:
	if _pad_active and not InputDefaults.using_pad:
		pad_cursor(true)
	else:
		_name_keys()


func _name_keys() -> void:
	if InputDefaults.using_pad:
		var confirm: String = PadGlyphs.button_text(JOY_BUTTON_A)
		var page: String = PadGlyphs.button_text(JOY_BUTTON_Y)
		var cursor: String = PadGlyphs.button_text(JOY_BUTTON_RIGHT_STICK)
		if not _pad_active:
			_foot.text = "Left stick to point  ·  %s click" % confirm
			if not _mastery.visible:
				_foot.text += " or hold to drag  ·  right stick to zoom"
			_foot.text += "  ·  %s return to selection" % cursor
		elif _mastery.visible:
			_foot.text = "D-pad / stick to select  ·  %s rank up  ·  %s back to map  ·  %s cursor" % [confirm, page, cursor]
		else:
			_foot.text = "D-pad / stick to select  ·  %s / %s branch  ·  %s buy  ·  %s zoom  ·  %s Mastery  ·  %s cursor" % [
					PadGlyphs.button_text(JOY_BUTTON_LEFT_SHOULDER), PadGlyphs.button_text(JOY_BUTTON_RIGHT_SHOULDER),
					confirm, PadGlyphs.button_text(JOY_BUTTON_X), page, cursor]
		_foot.text += "  ·  %s close." % PadGlyphs.button_text(JOY_BUTTON_B)
	else:
		var help: String = "Drag to move the map  ·  scroll to zoom  ·  click a glowing stop to buy"
		if _mastery.visible:
			help = "Back to map for skill routes  ·  Earn Eco Points from milestones and golden ducks"
		_foot.text = InputDefaults.words(help + "  ·  {key:open_skills} or {key:pause} to close.")
	if _open and _tip_node != null:
		_show_tooltip(_tip_node)


func is_open() -> bool:
	return _open


func open() -> void:
	GameState.tips_seen[&"sea_chart"] = true
	if _open:
		return
	_open = true
	add_to_group(&"pad_chart")
	_pad_active = InputDefaults.using_pad
	_show_page(false)
	GameState.set_state(GameState.State.SKILL_TREE)
	EventBus.skill_tree_toggled.emit(true)
	_root.visible = true
	if _first_open:
		_first_open = false
		_fit_chart.call_deferred()
	_root.modulate.a = 0.0
	_chart.pivot_offset = _chart.size * 0.5
	_chart.scale = Vector2(0.92, 0.92)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_root, "modulate:a", 1.0, POP_SECONDS * 0.7)
	tw.tween_property(_chart, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	remove_from_group(&"pad_chart")
	_pad_active = false
	_chart.focus_stop(null)
	_rank_ring.visible = false
	_hide_tooltip()
	_root.visible = false
	if GameState.state == GameState.State.SKILL_TREE:
		GameState.set_state(GameState.State.PLAYING)
	EventBus.skill_tree_toggled.emit(false)


# Gameplay bindings (including D-pad Up) never double as menu actions.
# Keep the keyboard toggle and the router's normal pause/back path.
func _input(event: InputEvent) -> void:
	if not _open:
		return
	var toggle: bool = event.device != -7 and not (event is InputEventJoypadButton) \
			and event.is_action_pressed(&"open_skills")
	if toggle or event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _open or not event.is_action_pressed(&"open_skills"):
		return
	if GameState.is_playing() and not get_tree().paused:
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _open or _mastery.visible:
		return
	# The sailing keys pan the chart too.
	if not InputDefaults.using_pad:
		var keys := Input.get_vector(&"sail_left", &"sail_right", &"sail_forward", &"sail_back")
		if keys != Vector2.ZERO:
			_chart.pan_by(keys * KEY_PAN_SPEED * delta / _chart.zoom)
	if _tooltip.visible:
		_place_tooltip()


# =============================================================================
# Controller: select real chart stops and Mastery cards, not mouse coordinates.
# =============================================================================

func pad_focus() -> void:
	if not _open:
		return
	if not _pad_active:
		_pad_active = true
		_name_keys()
	if _mastery.visible:
		_focus_rank(_rank_index)
	else:
		if _selected == null:
			_selected = tree.find(&"captain")
		_focus_stop(_selected)


## Switch modes without sending the player across the map to find their stop.
func pad_cursor_origin() -> Vector2:
	if _mastery.visible:
		return _rank_ring.get_global_rect().get_center()
	return _chart.get_global_transform() * _chart.to_screen(_selected.chart_position)


func pad_cursor(on: bool) -> void:
	if not _open:
		return
	if not on:
		pad_focus()
		return
	_pad_active = false
	_chart.focus_stop(null)
	_rank_ring.hide()
	_hide_tooltip()
	_name_keys()


func pad_navigate(button: int) -> bool:
	if not _open:
		return false
	if not _pad_active:
		pad_focus()
	match button:
		JOY_BUTTON_Y:
			_on_page_pressed()
		JOY_BUTTON_A:
			if _mastery.visible:
				if not _rank_buttons.is_empty() and not _rank_buttons[_rank_index].disabled:
					_rank_buttons[_rank_index].pressed.emit()
			elif _selected != null:
				_chart.buy_requested.emit(_selected)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if not _mastery.visible:
				_focus_stop(_chart.next_branch(-1 if button == JOY_BUTTON_LEFT_SHOULDER else 1))
		JOY_BUTTON_X:
			if not _mastery.visible and _selected != null:
				# Cycle through closer views, then restore the full chart.
				if _chart.zoom >= SeaChart.MAX_ZOOM:
					_fit_chart()
				else:
					_chart.zoom_at(_chart.to_screen(_selected.chart_position), _chart.zoom * 1.5)
					_focus_stop(_selected)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var dx: int = int(button == JOY_BUTTON_DPAD_RIGHT) - int(button == JOY_BUTTON_DPAD_LEFT)
			var dy: int = int(button == JOY_BUTTON_DPAD_DOWN) - int(button == JOY_BUTTON_DPAD_UP)
			if _mastery.visible:
				var column: int = _rank_index % _rank_grid.columns + dx
				if column >= 0 and column < _rank_grid.columns:
					_focus_rank(_rank_index + dx + dy * _rank_grid.columns)
			elif _selected != null:
				_focus_stop(_chart.neighbor(_selected, Vector2(dx, dy)))
		_:
			return false # Back, pause and the cursor toggle belong to GamepadInput.
	return true


func _map_room() -> Rect2:
	return Rect2(0.0, 120.0, _root.size.x - TOOLTIP_WIDTH - 48.0, _root.size.y - 180.0)


func _fit_chart() -> void:
	# Leave the outer Collector route clear of the Mastery button on first open.
	var room := Rect2(0.0, 92.0, _root.size.x, _root.size.y - 144.0)
	_chart.fit(_map_room() if _pad_active else room)
	_on_chart_resized()


func _on_chart_resized() -> void:
	if _pad_active and _chart.visible:
		_focus_stop(_selected)


func _focus_stop(n: SkillNodeDef) -> void:
	if n == null:
		return
	if n != _selected:
		AudioBus.play(&"ui_hover")
	_selected = n
	_chart.focus_stop(n, _map_room())
	_show_tooltip(n)


func _focus_rank(index: int) -> void:
	if index < 0 or index >= _rank_buttons.size():
		return
	# Disabled buttons can't hold ordinary keyboard focus. The ring still
	# lets the player inspect a locked card or one they can't afford.
	var buy: Button = _rank_buttons[index]
	if index != _rank_index:
		AudioBus.play(&"ui_hover")
	_rank_index = index
	if _rank_ring.get_parent() != buy:
		_rank_ring.reparent(buy, false)
		_rank_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rank_ring.show()


# =============================================================================
# Buying and tooltips
# =============================================================================

func _show_page(mastery: bool) -> void:
	_hide_tooltip()
	_chart.visible = not mastery
	_mastery.visible = mastery
	_chart.focus_stop(null)
	_rank_ring.hide()
	_name_keys()
	_refresh()
	if _pad_active:
		pad_focus()


func _on_page_pressed() -> void:
	_show_page(not _mastery.visible)
	AudioBus.play(&"page_turn")


func _on_rank_requested(id: StringName) -> void:
	if GameState.buy_mastery(id):
		AudioBus.play(&"ink_splat")
		_mastery.celebrate(id)
		_bump(_eco_pill)


func _on_buy_requested(n: SkillNodeDef) -> void:
	_selected = n # Return from free cursor mode on the last stop clicked.
	if GameState.buy_skill(n):
		_chart.bought(n)
		_bump(_eco_pill)
		_refresh()
		_show_tooltip(n)
	else:
		_chart.refuse(n)
		if GameState.skills.state(n, GameState.has_feature) == SkillTree.State.AVAILABLE:
			_bump(_eco_pill) # not enough Eco Points: the counter wiggles
		_show_tooltip(n)


func _on_hovered(n: SkillNodeDef) -> void:
	if n == null:
		_hide_tooltip()
	else:
		_show_tooltip(n)


func _show_tooltip(n: SkillNodeDef) -> void:
	_tip_node = n
	var col: Color = tree.branch_color(n.branch)
	_tip_title.text = n.display_name
	_tip_title.add_theme_color_override(&"font_color", col)
	var branch: String = tree.branch_name(n.branch)
	_tip_kind.text = KIND_NAMES[int(n.kind)] + ("" if n.kind == SkillNodeDef.Kind.ROOT else "  ·  " + branch.to_upper())
	if n.requires_ocean > 1:
		_tip_kind.text = "OCEAN %d  ·  %s" % [n.requires_ocean, branch.to_upper()]
	_tip_kind.add_theme_color_override(&"font_color", col.darkened(0.15))
	_tip_effect.text = effect_text(n)
	_tip_effect.visible = _tip_effect.text != ""
	_tip_about.text = n.description
	var st: SkillTree.State = GameState.skills.state(n, GameState.has_feature)
	var reason: String = GameState.skills.lock_reason(n, GameState.eco_points, GameState.has_feature)
	if st == SkillTree.State.OWNED:
		_tip_foot.text = "OWNED" if n.kind != SkillNodeDef.Kind.ROOT else "Every route starts here."
		_tip_foot.add_theme_color_override(&"font_color", OWNED_GREEN)
	elif reason != "":
		_tip_foot.text = "Cost: %d Eco Point%s  ·  %s" % [n.cost, "" if n.cost == 1 else "s", reason]
		_tip_foot.add_theme_color_override(&"font_color", NOTE_RED)
	else:
		_tip_foot.text = "Cost: %d Eco Point%s  ·  %s to buy!" % [n.cost, "" if n.cost == 1 else "s",
				PadGlyphs.button_text(JOY_BUTTON_A) if InputDefaults.using_pad else "Click"]
		_tip_foot.add_theme_color_override(&"font_color", OWNED_GREEN)
	_tooltip.visible = true
	_tooltip.reset_size()
	_place_tooltip()


func _hide_tooltip() -> void:
	_tip_node = null
	_tooltip.visible = false


func _place_tooltip() -> void:
	var view: Vector2 = _root.size
	var s: Vector2 = _tooltip.size
	if _pad_active:
		_tooltip.position = Vector2(view.x - s.x - TOOLTIP_OFFSET.x, (view.y - s.y) * 0.5)
		return
	var pointer: Vector2 = _chart.get_transform() * _chart.hover_position if InputDefaults.using_pad else _root.get_local_mouse_position()
	var at: Vector2 = pointer + TOOLTIP_OFFSET
	if at.x + s.x > view.x - 12.0:
		at.x = at.x - s.x - TOOLTIP_OFFSET.x * 2.0
	if at.y + s.y > view.y - 12.0:
		at.y = view.y - 12.0 - s.y
	_tooltip.position = at


## The stop's effect in plain words with exact numbers: "%s" is its own
## number, {name} is a number from data/perks.tres.
func effect_text(n: SkillNodeDef) -> String:
	if n.stat == &"offline_rate":
		return "Earn %s of estimated automatic income for up to %s hours offline. Coins only; the ocean stays as you left it." % [
				n.value_text(), SkillNodeDef.number_text(OfflineIncome.RULES.max_hours)]
	return InputDefaults.words(n.effect_line()).format(_perk_numbers)


func _collect_perk_numbers() -> void:
	_perk_numbers.clear()
	for prop: Dictionary in perks.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var v: Variant = perks.get(prop["name"])
		if v is float or v is int:
			_perk_numbers[prop["name"]] = SkillNodeDef.number_text(float(v))


func _on_eco_points_changed(_total: int, _delta: int) -> void:
	if _open:
		_refresh()


func _refresh() -> void:
	_eco_label.text = str(GameState.eco_points)
	var total: int = 0
	for n: SkillNodeDef in tree.nodes:
		if n.kind != SkillNodeDef.Kind.ROOT:
			total += 1
	var stops: int = GameState.skills.owned_count()
	_owned_label.text = "%d / %d stops charted" % [stops, total]
	if _mastery.visible:
		_page_button.text = "Back to map"
		_mastery.refresh(GameState.mastery, GameState.skills, GameState.eco_points)
	elif GameState.mastery.unlocked(GameState.skills):
		_page_button.text = "Captain's Mastery  ·  Rank %d" % GameState.mastery.total_rank()
	else:
		_page_button.text = "Captain's Mastery  ·  %d / %d stops" % [stops, CaptainMastery.RULES.stops_needed]
	if _tip_node != null:
		_show_tooltip(_tip_node)


func _bump(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(1.18, 1.18)
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_view_changed() -> void:
	_paper_mat.set_shader_parameter(&"pan", _chart.pan)
	_paper_mat.set_shader_parameter(&"zoom", _chart.zoom)


func _on_resized() -> void:
	_paper_mat.set_shader_parameter(&"rect_size", _root.size)
	_paper_mat.set_shader_parameter(&"chart_center", _root.size * 0.5)


# =============================================================================
# Building the screen
# =============================================================================

func _build() -> void:
	_root = Control.new()
	_root.name = "SkillTreeRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_paper = ColorRect.new()
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = preload("res://shaders/ui/parchment.gdshader")
	_paper.material = _paper_mat
	_root.add_child(_paper)
	_root.resized.connect(_on_resized)
	_chart = SeaChart.new()
	_chart.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_chart)
	_chart.setup(tree, GameState.has_feature)
	_chart.hovered.connect(_on_hovered)
	_chart.buy_requested.connect(_on_buy_requested)
	_chart.view_changed.connect(_on_view_changed)
	_chart.resized.connect(_on_chart_resized)
	_mastery = MasteryPage.new()
	_mastery.visible = false
	_mastery.rank_requested.connect(_on_rank_requested)
	_root.add_child(_mastery)
	_rank_grid = _mastery.find_children("*", "GridContainer", true, false)[0] as GridContainer
	for node: Node in _rank_grid.find_children("*", "Button", true, false):
		_rank_buttons.append(node as Button)
	_rank_ring = Panel.new()
	_rank_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = UiTheme.TEAL
	ring.set_border_width_all(5)
	ring.set_corner_radius_all(17)
	ring.set_expand_margin_all(6.0)
	_rank_ring.add_theme_stylebox_override(&"panel", ring)
	_rank_ring.hide()
	_root.add_child(_rank_ring)

	# Header: title on a ribbon, Eco Points, how many stops, close.
	var head := HBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 40.0
	head.offset_right = -40.0
	head.offset_top = 26.0
	head.add_theme_constant_override(&"separation", 18)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override(&"separation", -6)
	head.add_child(titles)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "SEA CHART"
	titles.add_child(title)
	var sub := Label.new()
	sub.text = "Spend Eco Points to chart new routes."
	sub.add_theme_font_override(&"font", UiTheme.body_font(800))
	sub.add_theme_font_size_override(&"font_size", 20)
	sub.add_theme_color_override(&"font_color", UiTheme.INK)
	titles.add_child(sub)
	_page_button = Button.new()
	_page_button.name = "MasteryToggle"
	_page_button.custom_minimum_size = Vector2(330, 56)
	_page_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_button.pressed.connect(_on_page_pressed)
	head.add_child(_page_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(spacer)
	_owned_label = Label.new()
	_owned_label.add_theme_font_override(&"font", UiTheme.body_font(800))
	_owned_label.add_theme_font_size_override(&"font_size", 22)
	_owned_label.add_theme_color_override(&"font_color", UiTheme.INK)
	_owned_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_owned_label)
	_eco_pill = PanelContainer.new()
	var pill := UiTheme.panel_box(Color("eef8df"), Color("2f7a2a"), 4, 18)
	pill.content_margin_top = 6.0
	pill.content_margin_bottom = 6.0
	pill.shadow_size = 0
	_eco_pill.add_theme_stylebox_override(&"panel", pill)
	_eco_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_eco_pill)
	var eco_row := HBoxContainer.new()
	eco_row.add_theme_constant_override(&"separation", 8)
	_eco_pill.add_child(eco_row)
	var leaf := IconView.new()
	leaf.icon = &"eco"
	leaf.custom_minimum_size = Vector2(40, 40)
	eco_row.add_child(leaf)
	_eco_label = Label.new()
	_eco_label.add_theme_font_override(&"font", UiTheme.display_font())
	_eco_label.add_theme_font_size_override(&"font_size", 34)
	_eco_label.add_theme_color_override(&"font_color", Color("8fe06a"))
	_eco_label.add_theme_color_override(&"font_outline_color", UiTheme.INK)
	_eco_label.add_theme_constant_override(&"outline_size", 9)
	_eco_label.custom_minimum_size = Vector2(60, 0)
	eco_row.add_child(_eco_label)
	var close_button := Button.new()
	close_button.text = "X"
	close_button.custom_minimum_size = Vector2(56, 52)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	head.add_child(close_button)

	var foot := Label.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -46.0
	foot.offset_bottom = -16.0
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot = foot
	foot.add_theme_font_override(&"font", UiTheme.body_font(800))
	foot.add_theme_font_size_override(&"font_size", 19)
	foot.add_theme_color_override(&"font_color", UiTheme.CREAM)
	foot.add_theme_color_override(&"font_outline_color", UiTheme.INK)
	foot.add_theme_constant_override(&"outline_size", 7)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(foot)
	# Reserve the actual header and footer, including their font sizes and
	# the gaps around the controls. The map itself can still fill the page.
	head.item_rect_changed.connect(_fit_mastery.bind(head))
	foot.item_rect_changed.connect(_fit_mastery.bind(head))
	_fit_mastery(head)
	_build_tooltip()


func _fit_mastery(head: HBoxContainer) -> void:
	_mastery.offset_top = head.get_rect().end.y + 16.0
	_mastery.offset_bottom = _foot.offset_top - 16.0
	_mastery.offset_left = head.offset_left
	_mastery.offset_right = head.offset_right


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.panel_box(Color("fff6dc"), UiTheme.WOOD_DARK, 5, 14)
	sb.set_content_margin_all(16.0)
	sb.shadow_size = 10
	_tooltip.add_theme_stylebox_override(&"panel", sb)
	_tooltip.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0)
	_root.add_child(_tooltip)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(col)
	_tip_title = _tip_label(col, UiTheme.display_font(), 30, UiTheme.INK)
	_tip_title.add_theme_color_override(&"font_outline_color", Color("fff6dc"))
	_tip_kind = _tip_label(col, UiTheme.body_font(900), 15, UiTheme.INK)
	_tip_effect = _tip_label(col, UiTheme.body_font(800), 21, EFFECT_COLOR)
	_tip_about = _tip_label(col, UiTheme.body_font(600), 18, Color(UiTheme.INK, 0.75))
	_tip_foot = _tip_label(col, UiTheme.body_font(900), 18, OWNED_GREEN)
	_tooltip.visible = false


func _tip_label(parent: Control, font: Font, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TOOLTIP_WIDTH - 32.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
