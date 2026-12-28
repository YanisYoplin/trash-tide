class_name ShopScreen
extends CanvasLayer
## The shop (spec section 10). Press Tab (Esc or Tab again to close).
##
## Six tabs, plus Ocean+ and Fleet after the first clear. Every upgrade is a
## chunky parchment card: picture, name, level, what it does next
## ("Hold 3 -> 5 pcs"), and a price button. Pick how many levels a click
## buys at the top: x1, x10 or MAX (as many as you can afford).
##   * cards you can afford bob gently and their button breathes
##   * cards you can't afford yet are dimmed (the price shows what to save for)
##   * locked cards are greyed out and say why ("Needs a bigger boat")
##   * buying: coins fly from your purse to the card, and the card bounces
## Tools you own get "Slot" buttons to put them on your hotbar.
## "Hide finished" (bottom right) leaves out cards with nothing left to buy.
##
## The world keeps running behind the shop (the Recycler keeps crunching, so
## your coins can tick up while you browse); you just can't grab or steer.

const FleetRoster = preload("res://scripts/ui/FleetRoster.gd")
const FLEET_TAB: int = 7
const TAB_NAMES: PackedStringArray = ["Tools", "Hold", "Recycler", "Boat", "Automation", "Crew", "Ocean+", "Fleet"]
const BUY_AMOUNTS: Array[int] = [1, 10, Progress.BUY_MAX]
const BUY_LABELS: PackedStringArray = ["x1", "x10", "MAX"]
const CARD_SIZE := Vector2(372, 250)
## The little numbered hotbar buttons on an owned tool's card.
const EQUIP_BUTTON_SIZE := Vector2(38, 38)
const CARD_GAP: int = 16
const POP_SECONDS: float = 0.22
const REFRESH_EVERY: float = 0.2
const BURST_COINS: int = 7
const BURST_SECONDS: float = 0.45
const LOCKED_TINT := Color(0.8, 0.77, 0.72)
const POOR_TINT := Color(0.93, 0.9, 0.85)
const NOTE_RED := Color("b5432a")
const EFFECT_COLOR := Color("1f7a70")
const PRICE_POOR := Color("f2b6a0")
const SELECTED_GOLD := Color("ffd23f")


## One card on screen.
class Card:
	var upgrade: UpgradeDef
	var tool: CleanupTool
	var root: PanelContainer
	var icon: IconView
	var title: Label
	var level: Label
	var effect: Label
	var about: Label
	var evolution: Label
	var note: Label
	var buy: Button
	var price: Label
	var equip_row: HFlowContainer
	var affordable: bool = false


## Each visible card contributes its price, its hotbar buttons, or a read-only
## status. Build rows only when moving, so they follow wrapped grids and hires.
class PadRow:
	var targets: Array[Control] = []
	var columns: Array[int] = []

	func add(target: Control, column: int) -> void:
		targets.append(target)
		columns.append(column)

	## Go straight up/down by card, even when its neighbour has eight slots.
	func at_column(column: int) -> Control:
		var i: int = columns.find(mini(column, columns[-1]))
		return targets[maxi(i, 0)]


var _pad_target: Control
var _pad_ring: Panel
var _pad_column: int = 0
var _pad_free: bool = false
var _pad_switch_frame: int = -1
var _shop: ShopDef
var _late: LateGameDef
var _root: Control
var _dim: ColorRect
var _panel: PanelContainer
var _tab_buttons: Array[Button] = []
var _amount_buttons: Array[Button] = []
var _scroll: ScrollContainer
var _grid: GridContainer
var _coins_pill: PanelContainer
var _coins_label: Label
var _cards: Array[Card] = []
var _tab: int = 0
var _want: int = 1
var _open: bool = false
var _foot: Label
var _finished_button: Button
var _all_done: Label
var _refresh_timer: float = 0.0
var _time: float = 0.0
var _rates: LiveRates
var _live_label: Label
var _roster: CrewRoster
var _fleet: FleetRoster
var _fleet_summary: Label
var _buy_label: Label
var crew: DeckCrew


func setup(shop: ShopDef, late: LateGameDef, rates: LiveRates = null) -> void:
	_rates = rates
	_shop = shop
	_late = late
	name = "ShopScreen"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_build_pad_ring()
	_root.visible = false
	EventBus.hotbar_changed.connect(_on_hotbar_changed)
	EventBus.controls_changed.connect(_on_controls_changed)


func _on_controls_changed() -> void:
	if _open:
		if not InputDefaults.using_pad:
			_pad_free = false
			_hide_pad_ring()
		elif not _pad_free and not _pad_ring.visible:
			# If confirm itself wakes the controller, show what it would buy
			# before letting the next press spend coins.
			_pad_switch_frame = Engine.get_process_frames()
	_name_keys()


func _name_keys() -> void:
	_update_footer()
	for c: Card in _cards:
		c.about.text = _description(c.upgrade)


func _description(u: UpgradeDef) -> String:
	var text: String = InputDefaults.words(u.description)
	if u.id == &"echo_salvage":
		var share: float = _late.sonar_unlock_share + GameState.progress.stat(&"early_sonar", 0.0)
		text = text.replace("{clean}", "%d%%" % roundi(100.0 * (1.0 - share)))
	return text


func _update_footer() -> void:
	if InputDefaults.using_pad:
		var cursor: String = PadGlyphs.button_text(JOY_BUTTON_RIGHT_STICK)
		var back: String = PadGlyphs.button_text(JOY_BUTTON_B)
		var aim: String = "Left stick to point  ·  %s click  ·  Right stick to scroll" % PadGlyphs.button_text(JOY_BUTTON_A) \
				if _pad_free else "D-pad / stick to move  ·  %s" % _pad_hint()
		if _tab == FLEET_TAB:
			_foot.text = "%s  ·  %s / %s tabs  ·  %s %s  ·  %s close." % [aim,
					PadGlyphs.button_text(JOY_BUTTON_LEFT_SHOULDER), PadGlyphs.button_text(JOY_BUTTON_RIGHT_SHOULDER),
					cursor, "selection" if _pad_free else "cursor", back]
			return
		_foot.text = "%s  ·  %s amount  ·  %s / %s tabs  ·  %s %s finished  ·  %s %s  ·  %s close." % [
				aim, PadGlyphs.button_text(JOY_BUTTON_X), PadGlyphs.button_text(JOY_BUTTON_LEFT_SHOULDER),
				PadGlyphs.button_text(JOY_BUTTON_RIGHT_SHOULDER), PadGlyphs.button_text(JOY_BUTTON_Y),
				"show" if Settings.hide_finished else "hide", cursor, "selection" if _pad_free else "cursor", back]
		return
	var tip: String = "Pick a slot number to equip a tool  ·  Automatic gear needs no slot."
	if _tab == UpgradeDef.Category.CREW:
		tip = "Switch tools for free  ·  Counts and averages restart with each tool, ship or session."
	elif _tab == UpgradeDef.Category.OCEAN_PLUS:
		tip = "Keep tools and refits forever  ·  A charter lasts one ocean."
	elif _tab == FLEET_TAB:
		tip = "Ships and upgrades carry over  ·  Buy one level at a time  ·  At sea, {key:toggle_map} shows each ship's number."
	_foot.text = InputDefaults.words("{key:open_shop} or {key:pause} to close  ·  " + tip)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	add_to_group(&"pad_shop")
	_name_keys()
	GameState.set_state(GameState.State.SHOP)
	EventBus.shop_toggled.emit(true)
	_root.visible = true
	_rebuild()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	_dim.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dim, "modulate:a", 1.0, POP_SECONDS * 0.8)


func close() -> void:
	if not _open:
		return
	_open = false
	remove_from_group(&"pad_shop")
	_pad_free = false
	_hide_pad_ring()
	_root.visible = false
	if GameState.state == GameState.State.SHOP:
		GameState.set_state(GameState.State.PLAYING)
	EventBus.shop_toggled.emit(false)


## Opens on a tab (0 = Tools ... 5 = Crew, 6 = Ocean+, 7 = Fleet). Used by dev screenshots.
func show_tab(i: int) -> void:
	_tab = clampi(i, 0, _tab_buttons.size() - 1)
	if _open:
		_rebuild()


# While open, Tab and Esc close the shop before anything else sees them
# (so Esc doesn't also open the pause menu).
func _input(event: InputEvent) -> void:
	if not _open or get_tree().paused or GameState.state != GameState.State.SHOP:
		return
	# The router owns controller buttons in menus, even if a gameplay
	# binding puts Open shop on the same button as Buy or Hide finished.
	if event is InputEventJoypadButton or event.device == -7:
		return
	if event.is_action_pressed(&"open_shop") or event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _open or not event.is_action_pressed(&"open_shop"):
		return
	if GameState.is_playing() and not get_tree().paused:
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _open:
		return
	_time += delta
	_refresh_timer -= delta
	# Heavy bulk payouts can arrive every frame. Reprice the grid on a clock,
	# not per coin; the purchase itself always checks the current wallet.
	if _refresh_timer <= 0.0:
		_refresh_timer = REFRESH_EVERY
		_refresh_all()
	# Affordable buttons "breathe".
	var breathe: float = 1.0 + 0.03 * sin(_time * 4.2)
	for c: Card in _cards:
		c.buy.pivot_offset = c.buy.size * 0.5
		c.buy.scale = Vector2(breathe, breathe) if c.affordable else Vector2.ONE


# =============================================================================
# Controller. GamepadInput owns Back, stick repeats and the optional free cursor.
# =============================================================================

func _build_pad_ring() -> void:
	# One outline follows the selected control, including its bounce and scroll
	# clipping. It doesn't change the sizes or mouse hit boxes of the buttons.
	var border := StyleBoxFlat.new()
	border.draw_center = false
	border.border_color = SELECTED_GOLD
	border.shadow_color = UiTheme.INK
	border.shadow_size = 3
	border.set_border_width_all(4)
	border.set_corner_radius_all(14)
	border.set_expand_margin_all(5.0)
	_pad_ring = Panel.new()
	_pad_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad_ring.focus_mode = Control.FOCUS_CLICK
	_pad_ring.add_theme_stylebox_override(&"panel", border)
	_pad_ring.hide()
	_root.add_child(_pad_ring)
	# Recheck after the grid has actually reflowed (filter, resize, upgrades).
	_grid.sort_children.connect(_pad_reveal, CONNECT_DEFERRED)
	_roster._grid.sort_children.connect(_pad_reveal, CONNECT_DEFERRED)
	if _fleet != null:
		_fleet.sort_children.connect(_pad_reveal, CONNECT_DEFERRED)


func _hide_pad_ring() -> void:
	_pad_ring.hide()
	if _pad_target != null and _pad_target.has_focus():
		_pad_target.release_focus()


func pad_cursor(on: bool) -> void:
	if not _open:
		return
	if on:
		_pad_free = true
		_hide_pad_ring()
		_update_footer()
	else:
		pad_focus()


func pad_focus() -> void:
	if not _open:
		return
	_pad_free = false
	var current: Control = get_viewport().gui_get_focus_owner()
	var rows: Array[PadRow] = _pad_rows()
	# Fleet has no quantity picker. Return to the ship we were inspecting.
	var fallback: Control = _fleet.ships[_fleet.selected] if _tab == FLEET_TAB else rows[2].targets[0]
	for row: PadRow in rows:
		if row.targets.has(current):
			_pad_select(current)
			return
		if row.targets.has(_pad_target):
			fallback = _pad_target
	_pad_select(fallback)


func pad_navigate(button: int) -> bool:
	if not _open or get_tree().paused or GameState.state != GameState.State.SHOP:
		return false
	if _tab == FLEET_TAB and (button == JOY_BUTTON_X or button == JOY_BUTTON_Y):
		return false # No bulk buys or finished-card filter on the workbench.
	# In cursor mode only the pointer can select or buy an item. The header
	# shortcuts still use the very same buttons as directional navigation.
	if _pad_free:
		if button not in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			return false
	elif not _pad_ring.visible:
		pad_focus()
	match button:
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			var dx: int = int(button == JOY_BUTTON_DPAD_RIGHT) - int(button == JOY_BUTTON_DPAD_LEFT)
			var dy: int = int(button == JOY_BUTTON_DPAD_DOWN) - int(button == JOY_BUTTON_DPAD_UP)
			_pad_move(dx, dy)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var by: int = 1 if button == JOY_BUTTON_RIGHT_SHOULDER else -1
			_tab_buttons[posmod(_tab + by, _tab_buttons.size())].pressed.emit()
		JOY_BUTTON_X:
			var next: int = (BUY_AMOUNTS.find(_want) + 1) % BUY_AMOUNTS.size()
			_amount_buttons[next].button_pressed = true
			_amount_buttons[next].pressed.emit()
			if _amount_buttons.has(_pad_target as Button):
				if _pad_free:
					_pad_target = _amount_buttons[next] # Remember it for the switch back, without moving the cursor.
				else:
					_pad_select(_amount_buttons[next])
		JOY_BUTTON_Y:
			_finished_button.pressed.emit()
		JOY_BUTTON_A:
			if _pad_switch_frame == Engine.get_process_frames():
				return true
			var action := _pad_target as Button
			if action == null or action.disabled:
				AudioBus.play(&"cant_afford")
			elif not action.button_pressed:
				if action.toggle_mode:
					action.button_pressed = true
				action.pressed.emit()
				if _open:
					_update_footer()
		_:
			return false
	return true


func _pad_card_target(c: Card) -> Control:
	if c.equip_row.visible:
		var at: int = GameState.progress.slot_of(c.upgrade.grants_tool.id)
		return c.equip_row.get_child(maxi(at, 0) + 1) as Button
	if c.buy.visible:
		return c.buy
	return c.note


func _pad_rows() -> Array[PadRow]:
	var tabs := PadRow.new()
	for b: Button in _tab_buttons:
		tabs.add(b, 0)
	if _tab == FLEET_TAB:
		var fleet_rows: Array[PadRow] = [tabs, PadRow.new(), PadRow.new()]
		for ship: Button in _fleet.ships:
			fleet_rows[1].add(ship, 0)
		if _fleet.commission.is_visible_in_tree():
			fleet_rows[2].add(_fleet.commission, 0)
		else:
			for order: Button in _fleet.orders:
				fleet_rows[2].add(order, 0)
			fleet_rows.append(PadRow.new())
			for item: Button in _fleet.fittings:
				fleet_rows[3].add(item, 0)
		return fleet_rows
	var amounts := PadRow.new()
	for b: Button in _amount_buttons:
		amounts.add(b, 0)
	var rows: Array[PadRow] = [amounts, tabs]
	var shown: int = 0
	for c: Card in _cards:
		if not c.root.visible:
			continue
		var col: int = shown % _grid.columns
		if col == 0:
			rows.append(PadRow.new())
		shown += 1
		if c.equip_row.visible:
			# Slot numbers stay in order even where they wrap onto a new line.
			for i: int in GameState.progress.slots.size():
				rows[-1].add(c.equip_row.get_child(i + 1) as Button, col)
		else:
			rows[-1].add(_pad_card_target(c), col)
	if _roster.visible:
		# CrewRoster already owns the permission checks and tool assignments.
		for i: int in _roster._racks.size():
			var col: int = i % _roster._grid.columns
			if col == 0:
				rows.append(PadRow.new())
			var rack: HBoxContainer = _roster._racks[i]
			if rack.visible:
				for option: Node in rack.get_children():
					rows[-1].add(option as Button, col)
			else:
				rows[-1].add(_roster._stations[i], col)
	var bottom := PadRow.new()
	bottom.add(_finished_button, 0)
	rows.append(bottom)
	return rows


func _pad_move(dx: int, dy: int) -> void:
	var rows: Array[PadRow] = _pad_rows()
	for y: int in rows.size():
		var row: PadRow = rows[y]
		var x: int = row.targets.find(_pad_target)
		if x < 0:
			continue
		var target: Control
		if y > 1 and _pad_target != _finished_button:
			_pad_column = row.columns[x]
		if dx != 0:
			target = row.targets[clampi(x + dx, 0, row.targets.size() - 1)]
		elif y + dy < 0 or y + dy >= rows.size():
			return
		elif _tab == FLEET_TAB:
			# Go back to the highlighted ship or its current orders, not the
			# first column. Moving across orders only previews their effect.
			target = rows[y + dy].targets[0]
			for option: Control in rows[y + dy].targets:
				if (option as Button).button_pressed:
					target = option
					break
		elif y + dy == 0:
			target = _amount_buttons[BUY_AMOUNTS.find(_want)]
		elif y + dy == 1:
			target = _tab_buttons[_tab]
		else:
			target = rows[y + dy].at_column(_pad_column)
		if target != _pad_target:
			_pad_select(target)
			AudioBus.play(&"ui_hover")
		return


func _pad_select(target: Control) -> void:
	if _tab == FLEET_TAB and _fleet.ships.has(target as Button):
		_fleet.select_ship(_fleet.ships.find(target as Button))
	_pad_target = target
	if _pad_ring.get_parent() != target:
		_pad_ring.reparent(target, false)
		_pad_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad_ring.show()
	# Disabled prices and read-only labels can still be inspected. The ring
	# holds focus there so the free cursor starts on the right card too.
	var action := target as Button
	if action == null or action.disabled:
		_pad_ring.grab_focus()
	else:
		action.grab_focus()
	_update_footer()
	_pad_reveal()


func _pad_reveal() -> void:
	if not _pad_ring.visible or not _scroll.is_ancestor_of(_pad_target):
		return
	# Measure in the scrolling page's own coordinates: global rectangles also
	# include the opening zoom, UI scaling and card bounce. Keep the entire
	# card visible, or just the action when the card is taller than the page.
	var page: float = _scroll.size.y
	var item: Control = _pad_target
	var top: float = 0.0
	var height: float = item.size.y
	while item.get_parent() != _scroll:
		if item is PanelContainer and item.size.y <= page:
			top = 0.0
			height = item.size.y
		top += item.position.y
		item = item.get_parent() as Control
	var scroll_y: int = _scroll.scroll_vertical
	if top < scroll_y:
		_scroll.scroll_vertical = floori(top)
	elif top + height > scroll_y + page:
		_scroll.scroll_vertical = ceili(top + height - page)


func _pad_hint() -> String:
	var confirm: String = PadGlyphs.button_text(JOY_BUTTON_A)
	if _pad_target == null or _pad_target == _finished_button:
		return confirm + " select"
	var button := _pad_target as Button
	if _amount_buttons.has(button) or _tab_buttons.has(button):
		return confirm + " select " + button.text
	if _tab == FLEET_TAB:
		return _fleet.pad_hint(_pad_target, confirm)
	if _roster.is_ancestor_of(_pad_target):
		var gear := _pad_target as Button
		if gear == null:
			return (_pad_target as Label).text.get_slice("\n", 0)
		if gear.disabled:
			return gear.tooltip_text
		return ("Using " if gear.button_pressed else confirm + " assign ") + gear.tooltip_text
	for c: Card in _cards:
		if c.root.is_ancestor_of(_pad_target):
			if c.equip_row.visible:
				var slot := _pad_target as Button
				return slot.tooltip_text if slot.disabled else confirm + " equip in slot " + slot.text
			if c.affordable:
				return confirm + " buy " + c.upgrade.display_name
			return c.note.text if not c.note.text.is_empty() else "Not enough coins"
	return confirm + " select"


# =============================================================================
# Cards
# =============================================================================

func _rebuild() -> void:
	# Take the shared ring off the old page before freeing its buttons.
	_hide_pad_ring()
	_pad_target = null
	_pad_column = 0
	if _pad_ring.get_parent() != _root:
		_pad_ring.reparent(_root, false)
	for c: Card in _cards:
		c.root.hide()
		c.root.queue_free()
	_cards.clear()
	# Keep card order stable for the controller. Lead with this ocean's gear
	# and charter choices, then older gear and a preview of the next ocean.
	var page: Array[UpgradeDef] = []
	var older: Array[UpgradeDef] = []
	var preview: Array[UpgradeDef] = []
	for u: UpgradeDef in _shop.upgrades:
		if int(u.category) != _tab:
			continue
		if _tab != UpgradeDef.Category.OCEAN_PLUS:
			page.append(u)
		elif u.requires_ocean == GameState.ocean_number or (u.charter and u.requires_ocean < GameState.ocean_number):
			page.append(u)
		elif u.requires_ocean < GameState.ocean_number:
			older.append(u)
		elif u.requires_ocean == GameState.ocean_number + 1:
			preview.append(u)
	# Hands have no purchase card. A ninth active tool can displace them
	# even on the largest ship, so offer the same free slot picker here.
	if _tab == UpgradeDef.Category.TOOLS and _shop.starting_tool != null and GameState.progress.owned_tools.size() > 1:
		var hands := UpgradeDef.new()
		hands.id = _shop.starting_tool.id
		hands.grants_tool = _shop.starting_tool
		hands.display_name = hands.grants_tool.display_name
		hands.description = hands.grants_tool.description
		hands.icon = hands.grants_tool.icon
		hands.max_level = 1
		page.append(hands)
	page.append_array(older)
	page.append_array(preview)
	for u: UpgradeDef in page:
		var c: Card = _make_card(u)
		_grid.add_child(c.root)
		_cards.append(c)
	for i: int in _tab_buttons.size():
		_tab_buttons[i].button_pressed = i == _tab
	var fleet_page: bool = _tab == FLEET_TAB
	if _fleet != null:
		_fleet.visible = fleet_page
	_fleet_summary.visible = fleet_page
	_grid.visible = not fleet_page
	_finished_button.visible = not fleet_page
	_buy_label.visible = not fleet_page
	for i: int in _amount_buttons.size():
		_amount_buttons[i].visible = not fleet_page
		_amount_buttons[i].button_pressed = BUY_AMOUNTS[i] == _want
	_update_footer()
	_roster.visible = _tab == UpgradeDef.Category.CREW
	if _roster.visible:
		_roster.refresh(GameState.progress)
	_scroll.scroll_vertical = 0
	_fit_columns()
	_apply_filter()
	_refresh_all()
	if InputDefaults.using_pad and not _pad_free:
		pad_focus()


## Shows or hides the finished cards. Only runs when a tab opens or the button
## is pressed, so a card you just maxed out stays put until you look away.
func _apply_filter() -> void:
	var shown: int = 0
	for c: Card in _cards:
		c.root.visible = not (Settings.hide_finished and GameState.progress.is_finished(c.upgrade))
		if c.root.visible:
			shown += 1
	_all_done.visible = shown == 0 and _tab != FLEET_TAB
	_name_finished_button()


func _name_finished_button() -> void:
	var count: int = 0
	for c: Card in _cards:
		if GameState.progress.is_finished(c.upgrade):
			count += 1
	_finished_button.text = ("Show finished" if Settings.hide_finished else "Hide finished") \
			+ (" (%d)" % count if count > 0 else "")


func _on_finished_button() -> void:
	Settings.set_value(&"gameplay", &"hide_finished", not Settings.hide_finished)
	_scroll.scroll_vertical = 0
	_apply_filter()
	if _pad_ring.visible:
		pad_focus()
	elif _pad_free:
		_update_footer()


func _refresh_all() -> void:
	_coins_label.text = Economy.format_big(GameState.coins)
	if _tab == FLEET_TAB:
		_fleet.refresh()
		var catches: int = 0
		for n: int in GameState.fleet.catches:
			catches += n
		_fleet_summary.text = "Fleet Command  ·  %d / %d ships\n%s lifetime catches" % [
				GameState.fleet.count(), _fleet.ships.size(), Economy.group_digits(catches)]
	if _roster.visible and crew != null:
		for i: int in crew.count():
			_roster.set_tally(i, crew.station_catches(i), crew.station_seconds(i))
	if _rates != null:
		_live_label.text = "LIVE  ·  %s coins/s\n%s pieces/s" % [LiveRates.display(_rates.coins_per_second),
				LiveRates.display(_rates.pieces_per_second)]
	for c: Card in _cards:
		_refresh_card(c)
	_name_finished_button()
	_refresh_tab_badges()
	if _pad_ring.visible:
		# Buying a tool replaces the price button with its hotbar row. Follow
		# the very same card, so repeated presses can never buy a neighbour.
		if _tab == FLEET_TAB and not _pad_target.is_visible_in_tree():
			# After launch, a second confirm should never buy another item.
			_pad_select(_fleet.orders[GameState.fleet.orders[_fleet.selected]] if GameState.fleet.owned(_fleet.selected)
					else _fleet.ships[_fleet.selected])
		elif not _pad_target.is_visible_in_tree():
			for c: Card in _cards:
				if c.root.is_ancestor_of(_pad_target):
					_pad_select(_pad_card_target(c))
					break
		_update_footer()


func _refresh_card(c: Card) -> void:
	var p: Progress = GameState.progress
	var u: UpgradeDef = c.upgrade
	var lv: int = p.level(u.id)
	var maxed: bool = p.is_maxed(u) or (u.grants_tool != null and u.grants_tool == _shop.starting_tool)
	var reason: String = p.lock_reason(u, GameState.shop_percent() if u.charter else GameState.percent_cleaned)
	var plan: Vector2 = p.plan(u, _want, GameState.coins, GameState.pace)
	var gets: int = maxi(int(plan.x), 1)
	c.affordable = not maxed and reason.is_empty() and plan.x > 0.0
	# Level line.
	if u.is_one_time():
		c.level.text = "OWNED" if maxed else ("New tool" if u.grants_tool != null
				else ("New boat" if u.grants_boat != null else "One-time"))
	else:
		c.level.text = "Level %d / %d" % [lv, u.max_level]
	if u.charter:
		c.level.text = ("ACTIVE" if lv > 0 else "ONE OCEAN") + "  ·  %d / %d" % [lv, u.max_level]
	elif u.requires_ocean > 1:
		c.level.text = "Ocean %d  ·  %s" % [u.requires_ocean, c.level.text]
	if u.id == &"hire_crew":
		c.level.text = "%d / %d stations filled" % [lv, p.boat.crew_stations.size()] if not p.boat.crew_stations.is_empty() else "No stations on this ship."
		c.about.text = u.description
		if lv < CrewDef.SPECIALTIES.size() and reason.is_empty():
			var next_tool: ToolDef = CrewDef.equipment(p, lv)
			c.about.text = "Next hire: %s. %s" % [next_tool.display_name, u.description]
	c.evolution.text = GearEvolution.hint(u.id, p)
	c.evolution.visible = not c.evolution.text.is_empty()
	# What it does.
	if u.id == &"hire_crew" and not reason.is_empty():
		c.effect.text = "Harbor Sentinel: 2  ·  Horizon: 4"
	elif u.grants_tool != null:
		if c.tool == null:
			c.tool = CleanupTool.create(u.grants_tool, p)
		c.effect.text = _tool_line(c.tool)
	elif u.grants_boat != null:
		c.effect.text = _boat_line(u.grants_boat)
	elif u.stat == Progress.HOLD_CAPACITY:
		var now: int = GameState.hold_capacity
		var extra: int = int(u.value_at(mini(lv + gets, u.max_level)) - u.value_at(lv))
		c.effect.text = "Hold: %d (max)" % now if maxed else "Hold: %d -> %d pcs" % [now, now + extra]
	elif u.stat == Progress.HOPPER_BONUS:
		# Show real belt limits, including the installed model and Sea Chart.
		var bonus: float = p.stat(Progress.HOPPER_BONUS, 0.0)
		var now: int = p.recycler.queue_capacity + int(bonus)
		var extra: float = u.value_at(mini(lv + gets, u.max_level)) - u.value_at(lv)
		var after: int = p.recycler.queue_capacity + int(bonus + extra)
		c.effect.text = "Belt limit: %d (max)" % now if maxed else "Belt limit: %d -> %d pcs" % [now, after]
	elif u.id == &"early_sonar":
		var now: int = roundi(100.0 * (1.0 - _late.sonar_unlock_share - u.value_at(lv)))
		var after: int = roundi(100.0 * (1.0 - _late.sonar_unlock_share - u.value_at(mini(lv + gets, u.max_level))))
		c.effect.text = "Sonar at %d%% (max)" % now if maxed else "Sonar: %d%% -> %d%%" % [now, after]
	elif u.stat == &"echo_salvage":
		var factor: float = p.stat(u.stat, 0.0) / u.value_at(lv) if u.value_at(lv) > 0.0 else 1.0
		var now: int = roundi(u.value_at(lv) * factor)
		var after: int = roundi(u.value_at(mini(lv + gets, u.max_level)) * factor)
		c.effect.text = "%d per ping (max)" % now if maxed else "Per ping: %d -> %d" % [now, after]
		if u.multiplies_stat and now == 0:
			c.effect.text = "Up to %s per ping" % u.format_value(u.value_at(u.max_level))

	elif u.is_one_time():
		c.effect.text = "On" if maxed else "Off -> On"
	elif maxed:
		c.effect.text = "%s %s (max)" % [u.stat_label, u.format_value(u.value_at(lv))]
	else:
		c.effect.text = "%s %s -> %s" % [u.stat_label, u.format_value(u.value_at(lv)),
				u.format_value(u.value_at(mini(lv + gets, u.max_level)))]
	# Price / state.
	var owned_tool: bool = u.grants_tool != null and not u.grants_tool.passive and p.owns_tool(u.grants_tool.id)
	c.equip_row.visible = owned_tool
	if owned_tool:
		_refresh_equip(c, u.grants_tool)
	c.buy.visible = not maxed
	if maxed:
		c.note.text = "" if owned_tool else ("YOUR BOAT" if u.grants_boat != null and p.boat == u.grants_boat
				else ("OWNED" if u.is_one_time() else "MAXED OUT"))
		if u.charter:
			c.note.text = "ACTIVE"
		c.note.add_theme_color_override(&"font_color", EFFECT_COLOR)
	elif not reason.is_empty():
		c.note.text = reason
		c.note.add_theme_color_override(&"font_color", NOTE_RED)
		c.buy.disabled = true
		c.price.text = Economy.format_big(p.next_price(u, lv, GameState.pace))
		c.price.add_theme_color_override(&"font_color", PRICE_POOR)
	else:
		c.note.text = ("x%d" % int(plan.x)) if plan.x > 1.0 else ""
		c.note.add_theme_color_override(&"font_color", EFFECT_COLOR)
		c.buy.disabled = not c.affordable
		c.price.text = Economy.format_big(plan.y)
		c.price.add_theme_color_override(&"font_color", UiTheme.CREAM if c.affordable else PRICE_POOR)
	# Looks.
	var locked: bool = not reason.is_empty() and not maxed
	c.root.self_modulate = LOCKED_TINT if locked else (POOR_TINT if not c.affordable and not maxed else Color.WHITE)
	c.icon.fade = 0.7 if locked else 0.0
	c.icon.locked = locked
	c.icon.bob = 3.0 if c.affordable else 0.0


func _refresh_equip(c: Card, tool: ToolDef) -> void:
	var slots: int = GameState.progress.slots.size()
	var at: int = GameState.progress.slot_of(tool.id)
	while c.equip_row.get_child_count() < slots + 1:
		var b := Button.new()
		b.add_theme_font_size_override(&"font_size", 18)
		b.custom_minimum_size = EQUIP_BUTTON_SIZE
		b.toggle_mode = true
		var i: int = c.equip_row.get_child_count() - 1
		b.pressed.connect(_on_equip.bind(tool, i))
		c.equip_row.add_child(b)
	for i: int in c.equip_row.get_child_count() - 1:
		var b: Button = c.equip_row.get_child(i + 1) as Button
		b.visible = i < slots
		b.text = str(i + 1)
		b.set_pressed_no_signal(i == at)
		b.disabled = i == at
		b.tooltip_text = ("On hotbar slot %d." % (i + 1)) if i == at else ("Put it in hotbar slot %d." % (i + 1))


func _refresh_tab_badges() -> void:
	var p: Progress = GameState.progress
	var counts := PackedInt32Array()
	counts.resize(TAB_NAMES.size())
	if _fleet != null:
		counts[FLEET_TAB] = _fleet.affordable_count()
	for u: UpgradeDef in _shop.upgrades:
		if p.is_maxed(u) or not p.is_unlocked(u, GameState.shop_percent() if u.charter else GameState.percent_cleaned):
			continue
		if p.plan(u, 1, GameState.coins, GameState.pace).x > 0.0:
			counts[int(u.category)] += 1
	for i: int in _tab_buttons.size():
		_tab_buttons[i].text = TAB_NAMES[i] + (" (%d)" % counts[i] if counts[i] > 0 else "")


## Use the same numbers as the working tool, including Sea Chart bonuses.
func _tool_line(tool: CleanupTool) -> String:
	match tool.def.kind:
		&"cutter":
			return "Up to %.0f m / %.1f m wide / %.1f s" % [tool.reach(), tool.area_radius() * 2.0, tool.cooldown()]
		&"wake_net":
			var rate: float = tool.def.pieces_per_action * GameState.progress.stat(&"wake_rate", 1.0)
			return "Both nets: up to %.0f pieces/s" % rate
		&"booms":
			return "Sailing: up to %.0f pieces/s" % (_late.boom_rate * tool.size_multiplier())
		&"drones":
			return "Automatic / up to %d pieces per drone" % tool.max_pieces()
		&"charges":
			return "Automatic / up to %d pieces per blast" % tool.max_pieces()
	if tool.is_continuous():
		return "Hold: up to %.0f pieces/s in a %.1f m cone" % [tool.suction_rate(), tool.area_radius()]
	if tool.is_area():
		return "Up to %d pieces / %.1f m circle%s" % [tool.max_pieces(), tool.area_radius() * 2.0,
				" / metal only" if tool.def.metal_only else ""]
	return "1 piece / reach %.1f m" % tool.reach()


func _boat_line(b: BoatDef) -> String:
	var storage: int = GameState.progress.hull_storage(b)
	var crew_text: String = "%d crew / " % b.crew_stations.size() if not b.crew_stations.is_empty() else ""
	return "%s%d slots / %.1f m/s / hold +%d" % [crew_text, b.tool_slots, b.max_speed, storage]


# =============================================================================
# Buying
# =============================================================================

func _on_fleet_purchase(button: Button) -> void:
	_coin_burst(button)
	_refresh_all()
	if _pad_ring.visible and _pad_target == button and button.disabled:
		_pad_select(button) # Keep the highlight when the final level disables the price.


func _on_buy(c: Card) -> void:
	var u: UpgradeDef = c.upgrade
	if u.charter:
		# You can't swap mid-voyage. Make the price and expiry explicit.
		var quote: Vector2 = GameState.progress.plan(u, _want, GameState.coins, GameState.pace)
		var levels: int = int(quote.x)
		if levels <= 0:
			return
		var lv: int = GameState.progress.level(u.id)
		var verb: String = "Sign" if lv == 0 else "Upgrade"
		var box := StoryDialog.ask(self, "%s the %s?" % [verb, u.display_name],
				"Level %d: %s %s for %s coins.\n%.2f%% clean. You can't switch charters until New Ocean+, when all charter levels expire." % [
				lv + levels, u.stat_label, u.format_value(u.value_at(lv + levels)), Economy.format_big(quote.y),
				GameState.percent_cleaned], verb, "Not yet", u.icon)
		# Never re-quote MAX after the live shop earns more during the dialog.
		box.answered.connect(func(yes: bool) -> void:
			if yes and _open and not get_tree().paused and GameState.state == GameState.State.SHOP \
					and _cards.has(c) and GameState.progress.level(u.id) == lv:
				_purchase(c, levels))
		return
	_purchase(c, _want)


func _purchase(c: Card, amount: int) -> void:
	var u: UpgradeDef = c.upgrade
	var before: String = c.evolution.text
	var bought: int = GameState.buy(u, amount)
	if bought <= 0:
		_shake(c.root)
		return
	if not before.is_empty():
		var next_hint: String = GearEvolution.hint(u.id, GameState.progress)
		if next_hint != before:
			EventBus.toast_requested.emit("Gear evolved! " + next_hint, &"good")
	if _roster.visible:
		_roster.refresh(GameState.progress)
	_coin_burst(c.buy)
	c.root.pivot_offset = c.root.size * 0.5
	c.root.scale = Vector2(1.1, 1.1)
	create_tween().tween_property(c.root, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_all()
	if u.grants_boat != null:
		# The NEW BOAT! show takes over the screen.
		close()


func _on_equip(tool: ToolDef, slot: int) -> void:
	GameState.equip_tool(tool, slot)
	_refresh_all()


func _on_hotbar_changed() -> void:
	if _open:
		_refresh_all()


## Coins fly from your purse to the card you paid with.
func _coin_burst(target: Control) -> void:
	var from: Vector2 = _coins_pill.get_global_rect().get_center()
	var to: Vector2 = target.get_global_rect().get_center()
	for i: int in BURST_COINS:
		var coin := CoinIcon.new()
		coin.custom_minimum_size = Vector2(30, 30)
		coin.size = Vector2(30, 30)
		_root.add_child(coin)
		coin.global_position = from - coin.size * 0.5
		var bend := Vector2(randf_range(-90.0, 90.0), randf_range(-110.0, -30.0))
		var delay: float = float(i) * 0.035
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_method(_fly_coin.bind(coin, from, to, bend), 0.0, 1.0, BURST_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(coin.queue_free)


func _fly_coin(u: float, coin: CoinIcon, from: Vector2, to: Vector2, bend: Vector2) -> void:
	var mid: Vector2 = (from + to) * 0.5 + bend
	var p: Vector2 = from.lerp(mid, u).lerp(mid.lerp(to, u), u)
	coin.global_position = p - coin.size * 0.5
	coin.scale = Vector2.ONE * (1.0 - u * 0.4)


func _shake(c: Control) -> void:
	var home: Vector2 = c.position
	var tw := create_tween()
	for k: int in 4:
		tw.tween_property(c, "position", home + Vector2(7.0 if k % 2 == 0 else -7.0, 0.0), 0.04)
	tw.tween_property(c, "position", home, 0.04)


# =============================================================================
# Building the screen
# =============================================================================

func _build() -> void:
	_root = Control.new()
	_root.name = "ShopRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.08, 0.16, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(margin)
	_root.resized.connect(_fit_margins.bind(margin))
	_fit_margins(margin)
	_panel = PanelContainer.new()
	# Phase 6: parchment in a wooden frame with a rope border and brass rivets.
	_panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD_DARK, 8, 22))
	margin.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	_panel.add_child(col)

	# Header: title, buy amount, coins, close.
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 18)
	col.add_child(head)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "SHOP"
	head.add_child(title)
	_live_label = Label.new()
	_live_label.theme_type_variation = &"SmallLabel"
	_live_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_live_label.add_theme_color_override(&"font_color", EFFECT_COLOR)
	_live_label.clip_text = true
	head.add_child(_live_label)
	_fleet_summary = Label.new()
	_fleet_summary.theme_type_variation = &"HeaderLabel"
	_fleet_summary.add_theme_font_size_override(&"font_size", 22)
	_fleet_summary.hide()
	head.add_child(_fleet_summary)
	_buy_label = Label.new()
	_buy_label.theme_type_variation = &"HeaderLabel"
	_buy_label.text = "Buy"
	_buy_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_buy_label)
	var amounts := ButtonGroup.new()
	for i: int in BUY_AMOUNTS.size():
		var b := Button.new()
		b.text = BUY_LABELS[i]
		b.toggle_mode = true
		b.button_group = amounts
		b.custom_minimum_size = Vector2(76, 52)
		_selected_look(b)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_on_amount.bind(BUY_AMOUNTS[i]))
		head.add_child(b)
		_amount_buttons.append(b)
	_coins_pill = PanelContainer.new()
	var pill := UiTheme.panel_box(Color("fff4d8"), UiTheme.WOOD, 4, 18)
	pill.content_margin_top = 6.0
	pill.content_margin_bottom = 6.0
	pill.shadow_size = 0
	_coins_pill.add_theme_stylebox_override(&"panel", pill)
	_coins_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_coins_pill)
	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override(&"separation", 8)
	_coins_pill.add_child(coin_row)
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(36, 36)
	coin_row.add_child(coin)
	_coins_label = Label.new()
	_coins_label.add_theme_font_override(&"font", UiTheme.display_font())
	_coins_label.add_theme_font_size_override(&"font_size", 32)
	_coins_label.add_theme_color_override(&"font_color", Color("ffd23f"))
	_coins_label.add_theme_color_override(&"font_outline_color", UiTheme.INK)
	_coins_label.add_theme_constant_override(&"outline_size", 9)
	_coins_label.custom_minimum_size = Vector2(110, 0)
	coin_row.add_child(_coins_label)
	var close_button := Button.new()
	close_button.text = "X"
	close_button.custom_minimum_size = Vector2(56, 52)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	head.add_child(close_button)

	# Tabs.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	col.add_child(tabs)
	var group := ButtonGroup.new()
	# A new world builds a fresh shop on Continue and New Ocean+. Keep
	# the original six tabs (and bumper wrap to Crew) on the first ocean.
	for i: int in TAB_NAMES.size():
		if i >= UpgradeDef.Category.OCEAN_PLUS and GameState.ocean_number == 1:
			break
		var b := Button.new()
		b.text = TAB_NAMES[i]
		# Leave room for all eight tabs and price badges at 150% UI scale.
		if GameState.ocean_number > 1:
			b.add_theme_font_size_override(&"font_size", 20)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(100 if GameState.ocean_number > 1 else 120, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_selected_look(b)
		b.pressed.connect(_on_tab.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)

	# Cards.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override(&"separation", 28)
	_scroll.add_child(content)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override(&"h_separation", CARD_GAP)
	_grid.add_theme_constant_override(&"v_separation", CARD_GAP)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_grid)
	_all_done = Label.new()
	_all_done.theme_type_variation = &"HeaderLabel"
	_all_done.text = "All done here! You bought everything on this page."
	_all_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_all_done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_all_done.visible = false
	content.add_child(_all_done)
	_roster = CrewRoster.new()
	_roster.visible = false
	content.add_child(_roster)
	if GameState.ocean_number > 1:
		_fleet = FleetRoster.new()
		_fleet.hide()
		_fleet.purchased.connect(_on_fleet_purchase)
		content.add_child(_fleet)
	_scroll.resized.connect(_fit_columns)

	var foot := Label.new()
	foot.theme_type_variation = &"SmallLabel"
	_foot = foot
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # room for the button at big text sizes
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 18)
	col.add_child(bottom)
	bottom.add_child(foot)
	_finished_button = Button.new()
	_finished_button.custom_minimum_size = Vector2(230, 46)
	_finished_button.pressed.connect(_on_finished_button)
	bottom.add_child(_finished_button)


## The chosen tab / buy amount: a bright gold block instead of brown wood.
func _selected_look(b: Button) -> void:
	for state: StringName in [&"pressed", &"hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = SELECTED_GOLD
		sb.border_color = UiTheme.INK
		sb.set_border_width_all(3)
		sb.border_width_bottom = 6
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 18.0
		sb.content_margin_right = 18.0
		sb.content_margin_top = 10.0
		sb.content_margin_bottom = 6.0
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override(&"font_pressed_color", UiTheme.INK)
	b.add_theme_color_override(&"font_hover_pressed_color", UiTheme.INK)
	# Cream on wood and ink on gold both read better without a pale halo.
	b.add_theme_constant_override(&"outline_size", 0)


func _make_card(u: UpgradeDef) -> Card:
	var c := Card.new()
	c.upgrade = u
	c.root = PanelContainer.new()
	c.root.custom_minimum_size = CARD_SIZE
	c.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiTheme.panel_box(Color("fbf0d2"), UiTheme.WOOD, 5, 14)
	sb.set_content_margin_all(14.0)
	sb.shadow_size = 6
	c.root.add_theme_stylebox_override(&"panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	c.root.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 12)
	col.add_child(top)
	c.icon = IconView.new()
	c.icon.custom_minimum_size = Vector2(78, 78)
	c.icon.icon = u.icon
	top.add_child(c.icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	c.title = Label.new()
	c.title.text = u.display_name
	# A long name must wrap, not push the last card past the right edge.
	c.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.title.add_theme_font_override(&"font", UiTheme.display_font())
	c.title.add_theme_font_size_override(&"font_size", 28)
	c.title.add_theme_color_override(&"font_color", UiTheme.WOOD_DARK)
	names.add_child(c.title)
	c.level = Label.new()
	c.level.theme_type_variation = &"SmallLabel"
	names.add_child(c.level)
	c.effect = Label.new()
	c.effect.add_theme_font_override(&"font", UiTheme.body_font(900))
	c.effect.add_theme_font_size_override(&"font_size", 18)
	c.effect.add_theme_color_override(&"font_color", EFFECT_COLOR)
	c.effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(c.effect)
	c.about = Label.new()
	c.about.text = _description(u)
	c.about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.about.add_theme_font_override(&"font", UiTheme.body_font(650))
	c.about.add_theme_font_size_override(&"font_size", 16)
	c.about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(c.about)
	c.evolution = Label.new()
	c.evolution.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.evolution.add_theme_font_override(&"font", UiTheme.body_font(900))
	c.evolution.add_theme_font_size_override(&"font_size", 16)
	c.evolution.add_theme_color_override(&"font_color", EFFECT_COLOR)
	col.add_child(c.evolution)
	# Small numbered buttons that wrap onto a new line if there are many slots,
	# so a big boat's hotbar never stretches the card (and hides the others).
	c.equip_row = HFlowContainer.new()
	c.equip_row.add_theme_constant_override(&"h_separation", 5)
	c.equip_row.add_theme_constant_override(&"v_separation", 4)
	c.equip_row.visible = false
	col.add_child(c.equip_row)
	var equip_label := Label.new()
	equip_label.theme_type_variation = &"SmallLabel"
	equip_label.text = "Hotbar:"
	equip_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.equip_row.add_child(equip_label)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 10)
	col.add_child(bottom)
	c.note = Label.new()
	c.note.add_theme_font_override(&"font", UiTheme.body_font(900))
	c.note.add_theme_font_size_override(&"font_size", 17)
	c.note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(c.note)
	c.buy = Button.new()
	c.buy.custom_minimum_size = Vector2(158, 50)
	c.buy.pressed.connect(_on_buy.bind(c))
	bottom.add_child(c.buy)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.buy.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(26, 26)
	row.add_child(coin)
	c.price = Label.new()
	c.price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.price.add_theme_font_override(&"font", UiTheme.display_font())
	c.price.add_theme_font_size_override(&"font_size", 26)
	c.price.add_theme_color_override(&"font_outline_color", UiTheme.INK)
	c.price.add_theme_constant_override(&"outline_size", 6)
	row.add_child(c.price)
	return c


## At 150% UI scale the shop has only 1280 x 720 to work with. Leave room
## for three full cards, the scroll bar and the rope border before margins.
func _fit_margins(margin: MarginContainer) -> void:
	var sides: int = clampi(floori((_root.size.x - 1240.0) * 0.5), 12, 90)
	var ends: int = clampi(floori((_root.size.y - 680.0) * 0.5), 12, 60)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, sides)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, ends)


func _fit_columns() -> void:
	var w: float = _scroll.size.x - _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if w <= 0.0:
		return
	_grid.columns = maxi(1, int((w + float(CARD_GAP)) / (CARD_SIZE.x + float(CARD_GAP))))
	_roster.fit(mini(_grid.columns, CrewDef.SPECIALTIES.size()))
	if _fleet != null:
		_fleet.fit(_scroll.size)


func _on_tab(i: int) -> void:
	if i != _tab:
		_tab = i
		_rebuild()


func _on_amount(amount: int) -> void:
	_want = amount
	_refresh_all()
