extends VBoxContainer
## One shared workbench for the whole fleet. Changing the selected ship is
## always free. Only a price button can commission a hull or buy one level.

signal purchased(button: Button)

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const RULES = FleetLog.RULES
const Part = FleetLog.Part
const TEAL := Color("17665d")
const RUST := Color("a33b22")
const PART_NAMES: PackedStringArray = ["Commission", "Speed", "Capacity", "Range", "Special"]

# ShopScreen uses these same buttons as rows for the controller highlight.
var ships: Array[Button] = []
var orders: Array[Button] = []
var fittings: Array[Button] = []
var commission: Button
var selected: int = 0
var _flags: Array[IconView] = []
var _statuses: Array[Label] = []
var _details: Array[Label] = []
var _title: Label
var _role: Label
var _lifetime: Label
var _launch: HBoxContainer
var _gate: Label
var _commands: VBoxContainer
var _tip: Label
var _levels: Array[Label] = []
var _effects: Array[Label] = []


func _init() -> void:
	name = "FleetRoster"
	visibility_changed.connect(_on_visibility_changed)
	add_theme_constant_override(&"separation", 14)
	# Leave space for the shop's focus ring inside the scroll clip.
	var inset := MarginContainer.new()
	for side: String in ["left", "top", "right"]:
		inset.add_theme_constant_override("margin_" + side, 8)
	add_child(inset)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	inset.add_child(row)
	var group := ButtonGroup.new()
	for i: int in RULES.names.size():
		_add_ship(row, group, i)

	var body: VBoxContainer = _panel(self, UiTheme.CREAM, 16)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override(&"separation", 16)
	body.add_child(heading)
	_title = _label(heading, "", 30, UiTheme.WOOD_DARK, true)
	_role = _label(heading, "", 18, UiTheme.INK)
	_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lifetime = _label(heading, "", 19, TEAL)

	_launch = HBoxContainer.new()
	_launch.add_theme_constant_override(&"separation", 16)
	body.add_child(_launch)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch.add_child(info)
	_gate = _label(info, "", 20, RUST)
	var help := _label(info, "Bring retired ships back alongside Horizon. They send their catches to your Recycler.", 17, UiTheme.INK)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	commission = _price_button(_launch, Part.HULL)
	commission.custom_minimum_size.x = 260.0

	_commands = VBoxContainer.new()
	_commands.add_theme_constant_override(&"separation", 8)
	body.add_child(_commands)
	_tip = _label(_commands, "", 18, TEAL)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	_commands.add_child(buttons)
	var choices := ButtonGroup.new()
	for j: int in RULES.order_names.size():
		var order := _choice(buttons, choices)
		order.text = RULES.order_names[j]
		order.tooltip_text = RULES.order_tips[j]
		order.pressed.connect(_give_order.bind(j))
		orders.append(order)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override(&"separation", 12)
	body.add_child(stats)
	for part: int in range(Part.ENGINE, Part.SPECIAL + 1):
		var tile: VBoxContainer = _panel(stats, UiTheme.PARCHMENT, 11)
		if part == Part.SPECIAL:
			tile.get_parent_control().size_flags_stretch_ratio = 1.4
		var level := _label(tile, "", 20, UiTheme.WOOD_DARK, true)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_levels.append(level)
		var effect := _label(tile, "", 17, TEAL)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_effects.append(effect)
		fittings.append(_price_button(tile, part))


func _add_ship(row: HBoxContainer, group: ButtonGroup, i: int) -> void:
	var ship := _choice(row, group)
	ship.accessibility_name = RULES.names[i]
	ship.custom_minimum_size = Vector2(150, 86)
	ship.pressed.connect(select_ship.bind(i))
	ships.append(ship)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	ship.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override(&"separation", 7)
	stack.add_child(top)
	# Match the numbered dots on the big map, not just their colors.
	var flag := _label(top, str(i + 1), 17, UiTheme.INK, true)
	var dot := UiTheme.panel_box(RULES.colors[i], UiTheme.INK, 2, 14)
	dot.shadow_size = 0
	dot.set_content_margin_all(2.0)
	flag.add_theme_stylebox_override(&"normal", dot)
	flag.custom_minimum_size = Vector2(26, 26)
	flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(top, RULES.names[i], 19, UiTheme.INK, true)
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override(&"separation", 8)
	stack.add_child(bottom)
	var icon := IconView.new()
	icon.icon = RULES.icons[i]
	icon.custom_minimum_size = Vector2(36, 36)
	bottom.add_child(icon)
	_flags.append(icon)
	_statuses.append(_label(bottom, "", 16, UiTheme.WOOD_DARK))
	var detail := _label(stack, "", 16, UiTheme.INK)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.hide()
	_details.append(detail)


## In a taller window, give the ship portraits room and compare the whole
## fleet at a glance. The same numbers stay in the workbench at large zoom.
func fit(page: Vector2) -> void:
	var roomy: bool = page.y >= 550.0
	var large: bool = roomy and page.x >= 1500.0
	var portrait: float = 72.0 if large else (52.0 if roomy else 36.0)
	for label: Label in [_role, _lifetime, _tip]:
		label.add_theme_font_size_override(&"font_size", 22 if large else 18)
	for order: Button in orders:
		order.add_theme_font_size_override(&"font_size", 22 if large else 18)
		order.custom_minimum_size.y = 54.0 if large else 42.0
	for b: Button in fittings:
		b.add_theme_font_size_override(&"font_size", 24 if large else 20)
		b.custom_minimum_size.y = 56.0 if large else 46.0
	for level: Label in _levels:
		level.add_theme_font_size_override(&"font_size", 24 if large else 20)
	for i: int in ships.size():
		ships[i].custom_minimum_size.y = 158.0 if roomy else 86.0
		_flags[i].custom_minimum_size = Vector2(portrait, portrait)
		_statuses[i].add_theme_font_size_override(&"font_size", 18 if large else 16)
		_details[i].add_theme_font_size_override(&"font_size", 19 if large else 16)
		_details[i].visible = roomy
	for effect: Label in _effects:
		effect.add_theme_font_size_override(&"font_size", 21 if large else 17)
		effect.custom_minimum_size.y = 48.0 if roomy else 0.0
		effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func _label(parent: Control, text: String, pixels: int, ink: Color, display: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UiTheme.display_font() if display else UiTheme.body_font(800))
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", ink)
	parent.add_child(label)
	return label


static func _panel(parent: Control, paper: Color, inset: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UiTheme.panel_box(paper, UiTheme.WOOD, 3, 14)
	box.set_content_margin_all(float(inset))
	box.shadow_size = 0
	panel.add_theme_stylebox_override(&"panel", box)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", inset - 3)
	panel.add_child(body)
	return body


static func _choice(parent: Control, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 42.0
	b.toggle_mode = true
	b.button_group = group
	b.add_theme_font_size_override(&"font_size", 18)
	b.add_theme_constant_override(&"outline_size", 0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var chosen: bool = state.ends_with("pressed")
		var bg: Color = Color("ffd23f") if chosen else (Color.WHITE if state == "hover" else UiTheme.PARCHMENT)
		var box := UiTheme.panel_box(bg, TEAL if chosen else UiTheme.WOOD, 4 if chosen else 2, 12)
		box.set_content_margin_all(6.0)
		box.shadow_size = 0
		b.add_theme_stylebox_override(state, box)
	for key: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(key, UiTheme.INK)
	parent.add_child(b)
	return b


func _price_button(parent: Control, part: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 46.0
	b.add_theme_font_size_override(&"font_size", 20)
	b.add_theme_color_override(&"font_disabled_color", UiTheme.PARCHMENT_DARK)
	b.pressed.connect(_buy.bind(part, b))
	parent.add_child(b)
	return b


## Match the shop badges: count each affordable button once, even when
## another tab is open and the ship's sea trial finishes in the background.
func affordable_count() -> int:
	var fleet: FleetLog = GameState.fleet
	var tier: int = GameState.progress.boat_tier()
	if tier < RULES.min_tier:
		return 0
	var count: int = 0
	for i: int in ships.size():
		if GameState.ocean_number < RULES.oceans[i]:
			continue
		for part: int in FleetLog.Part.size():
			if fleet.lock_reason(i, part, GameState.ocean_number, tier).is_empty() \
					and GameState.coins >= fleet.price(i, part, GameState.pace):
				count += 1
	return count


func _on_visibility_changed() -> void:
	for icon: IconView in _flags:
		icon.set_process(is_visible_in_tree())


func select_ship(i: int) -> void:
	selected = i
	refresh()


func _give_order(j: int) -> void:
	GameState.order_fleet(selected, j)
	refresh()


func _buy(part: int, button: Button) -> void:
	if GameState.buy_fleet(selected, part):
		purchased.emit(button) # The shop plays its coin burst and refreshes the wallet.
	else:
		AudioBus.play(&"cant_afford")
		refresh()


func refresh() -> void:
	var fleet: FleetLog = GameState.fleet
	var tier: int = GameState.progress.boat_tier()
	for i: int in ships.size():
		var reason: String = fleet.lock_reason(i, Part.HULL, GameState.ocean_number, tier)
		var locked: bool = not fleet.owned(i) and not reason.is_empty()
		var available: bool = not locked and not fleet.owned(i) and GameState.coins >= fleet.price(i, Part.HULL, GameState.pace)
		_flags[i].bob = 2.0 if available else 0.0
		if _flags[i].locked != locked:
			_flags[i].locked = locked
			_flags[i].fade = 0.55 if locked else 0.0
		if fleet.owned(i):
			_statuses[i].text = RULES.order_names[fleet.orders[i]]
			_details[i].text = "%s caught" % Economy.format_big(fleet.catches[i])
		else:
			_statuses[i].text = reason if locked else ("Ready" if available else "Save up")
			_details[i].text = "%s coins" % Economy.format_big(fleet.price(i, Part.HULL, GameState.pace))
	ships[selected].button_pressed = true
	var owned: bool = fleet.owned(selected)
	_title.text = RULES.names[selected]
	_role.text = RULES.roles[selected]
	_lifetime.text = "%s lifetime catches" % Economy.group_digits(fleet.catches[selected])
	_lifetime.visible = owned
	_launch.visible = not owned
	_commands.visible = owned
	if owned:
		var j: int = fleet.orders[selected]
		orders[j].button_pressed = true
		_tip.text = "Orders: %s  ·  %s  ·  Change for free at any time." % [RULES.order_names[j], RULES.order_tips[j]]
	else:
		_quote(commission, Part.HULL)
		var gate: String = fleet.lock_reason(selected, Part.HULL, GameState.ocean_number, tier)
		if not gate.is_empty():
			_gate.text = "Requires Horizon and Ocean %d or later  ·  Now on Ocean %d" % [RULES.oceans[selected], GameState.ocean_number]
		else:
			_gate.text = "Save up to commission this ship" if commission.disabled else "Ready to commission"
		_gate.add_theme_color_override(&"font_color", RUST if commission.disabled else TEAL)
	for b: Button in fittings:
		b.visible = owned
	_stat(Part.ENGINE, fleet.speed(selected), RULES.speeds[selected] * RULES.speed_step, "m/s")
	_stat(Part.GEAR, fleet.rate(selected), RULES.rates[selected] * RULES.rate_step, "pieces/s")
	_stat(Part.REACH, fleet.radius(selected), RULES.radii[selected] * RULES.radius_step, "m radius")
	var goal: int = RULES.sea_trials[selected]
	_effects[-1].text = RULES.specials[selected]
	if not owned:
		_levels[-1].text = "Special  ·  %s catches" % Economy.group_digits(goal)
	else:
		_quote(fittings[-1], Part.SPECIAL)
		if fleet.catches[selected] < goal:
			_levels[-1].text = "Sea trial  ·  %s / %s" % [Economy.group_digits(fleet.catches[selected]), Economy.group_digits(goal)]
		elif fleet.special(selected):
			_levels[-1].text = "Special  ·  Installed"
		else:
			_levels[-1].text = "Sea trial complete!"


func _stat(part: int, current: float, step: float, units: String) -> void:
	var index: int = part - Part.ENGINE
	var title: String = PART_NAMES[part]
	var values: String = SkillNodeDef.number_text(current)
	if GameState.fleet.owned(selected):
		var level: int = GameState.fleet.rank(selected, part)
		title += "  ·  %d / %d" % [level, RULES.max_rank]
		if level < RULES.max_rank:
			values += "  ->  " + SkillNodeDef.number_text(current + step)
		_quote(fittings[index], part)
	_levels[index].text = title
	_effects[index].text = values + " " + units


func _quote(b: Button, part: int) -> void:
	var fleet: FleetLog = GameState.fleet
	var reason: String = fleet.lock_reason(selected, part, GameState.ocean_number, GameState.progress.boat_tier())
	var price: float = fleet.price(selected, part, GameState.pace)
	b.disabled = not reason.is_empty() or GameState.coins < price
	if reason == "Maxed":
		b.text = "Active" if part == Part.SPECIAL else "Max level"
		b.tooltip_text = PART_NAMES[part] + "  ·  " + b.text
		b.accessibility_name = b.tooltip_text
		return
	var verb: String = "Commission" if part == Part.HULL else ("Unlock" if part == Part.SPECIAL else "Upgrade")
	if not reason.is_empty():
		verb = "Locked"
	elif b.disabled:
		verb = "Cost"
		reason = "Not enough coins"
	b.text = "%s  ·  %s" % [verb, Economy.format_big(price)]
	var action: String = "Commission " + RULES.names[selected] if part == Part.HULL else verb + " " + PART_NAMES[part].to_lower()
	# Compact prices fit the cards. Give the exact cost on hover or controller focus.
	var exact: String = Economy.group_digits(roundi(price))
	b.accessibility_name = "%s, %s coins" % [PART_NAMES[part], exact]
	b.tooltip_text = "%s  ·  %s coins" % [reason, exact] if b.disabled else "%s for %s coins" % [action, exact]


func pad_hint(target: Control, confirm: String) -> String:
	if ships.has(target as Button):
		var detail: String = "Down for orders" if _commands.visible else "Down to commission"
		if _launch.visible and commission.disabled:
			detail = commission.tooltip_text
		return RULES.names[selected] + "  ·  " + detail
	var b := target as Button
	if orders.has(b):
		return ("Current: " if b.button_pressed else confirm + " ") + b.text + "  ·  " + b.tooltip_text
	return b.tooltip_text if b.disabled else confirm + " " + b.tooltip_text
