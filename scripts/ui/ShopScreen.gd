class_name ShopScreen
extends CanvasLayer
## The shop (spec section 10). Press Tab (Esc or Tab again to close).
##
## Six tabs: Tools · Hold · Recycler · Boat · Automation · Crew. Every upgrade is a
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

const TAB_NAMES: PackedStringArray = ["Tools", "Hold", "Recycler", "Boat", "Automation", "Crew"]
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
var crew: DeckCrew


func setup(shop: ShopDef, late: LateGameDef, rates: LiveRates = null) -> void:
	_rates = rates
	_shop = shop
	_late = late
	name = "ShopScreen"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	EventBus.hotbar_changed.connect(_on_hotbar_changed)
	EventBus.controls_changed.connect(_name_keys)


func _name_keys() -> void:
	_update_footer()
	for c: Card in _cards:
		c.about.text = InputDefaults.words(c.upgrade.description)


func _update_footer() -> void:
	var tip: String = "Pick a slot number to equip a tool  ·  Automatic gear needs no slot."
	if _tab == UpgradeDef.Category.CREW:
		tip = "Switch tools for free  ·  Counts and averages restart with each tool, ship or session."
	_foot.text = InputDefaults.words("{key:open_shop} or {key:pause} to close  ·  " + tip)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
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
	_root.visible = false
	if GameState.state == GameState.State.SHOP:
		GameState.set_state(GameState.State.PLAYING)
	EventBus.shop_toggled.emit(false)


## Opens on a tab (0 = Tools ... 5 = Crew). Used by dev screenshots.
func show_tab(i: int) -> void:
	_tab = clampi(i, 0, TAB_NAMES.size() - 1)
	if _open:
		_rebuild()


# While open, Tab and Esc close the shop before anything else sees them
# (so Esc doesn't also open the pause menu).
func _input(event: InputEvent) -> void:
	if not _open or get_tree().paused or GameState.state != GameState.State.SHOP:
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
# Cards
# =============================================================================

func _rebuild() -> void:
	for c: Card in _cards:
		c.root.queue_free()
	_cards.clear()
	for u: UpgradeDef in _shop.upgrades:
		if int(u.category) != _tab:
			continue
		var c: Card = _make_card(u)
		_grid.add_child(c.root)
		_cards.append(c)
	for i: int in _tab_buttons.size():
		_tab_buttons[i].button_pressed = i == _tab
	for i: int in _amount_buttons.size():
		_amount_buttons[i].button_pressed = BUY_AMOUNTS[i] == _want
	_update_footer()
	_roster.visible = _tab == UpgradeDef.Category.CREW
	if _roster.visible:
		_roster.refresh(GameState.progress)
	_scroll.scroll_vertical = 0
	_fit_columns()
	_apply_filter()
	_refresh_all()


## Shows or hides the finished cards. Only runs when a tab opens or the button
## is pressed, so a card you just maxed out stays put until you look away.
func _apply_filter() -> void:
	var shown: int = 0
	for c: Card in _cards:
		c.root.visible = not (Settings.hide_finished and GameState.progress.is_finished(c.upgrade))
		if c.root.visible:
			shown += 1
	_all_done.visible = shown == 0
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


func _refresh_all() -> void:
	_coins_label.text = Economy.format_big(GameState.coins)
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


func _refresh_card(c: Card) -> void:
	var p: Progress = GameState.progress
	var u: UpgradeDef = c.upgrade
	var lv: int = p.level(u.id)
	var maxed: bool = p.is_maxed(u)
	var reason: String = p.lock_reason(u, GameState.percent_cleaned)
	var plan: Vector2 = p.plan(u, _want, GameState.coins, GameState.pace)
	var gets: int = maxi(int(plan.x), 1)
	c.affordable = not maxed and reason.is_empty() and plan.x > 0.0
	# Level line.
	if u.is_one_time():
		c.level.text = "OWNED" if maxed else ("New tool" if u.grants_tool != null
				else ("New boat" if u.grants_boat != null else "One-time"))
	else:
		c.level.text = "Level %d / %d" % [lv, u.max_level]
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
	elif u.stat == Progress.HOPPER_BONUS:
		# Show real belt limits, including the installed model and Sea Chart.
		var bonus: float = p.stat(Progress.HOPPER_BONUS, 0.0)
		var now: int = p.recycler.queue_capacity + int(bonus)
		var extra: float = u.value_at(mini(lv + gets, u.max_level)) - u.value_at(lv)
		var after: int = p.recycler.queue_capacity + int(bonus + extra)
		c.effect.text = "Belt limit: %d (max)" % now if maxed else "Belt limit: %d -> %d pcs" % [now, after]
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
		c.note.add_theme_color_override(&"font_color", EFFECT_COLOR)
	elif not reason.is_empty():
		c.note.text = reason
		c.note.add_theme_color_override(&"font_color", NOTE_RED)
		c.buy.disabled = true
		c.price.text = Economy.format_big(Progress.price(u, lv, 1, GameState.pace))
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
	for u: UpgradeDef in _shop.upgrades:
		if p.is_maxed(u) or not p.is_unlocked(u, GameState.percent_cleaned):
			continue
		if p.plan(u, 1, GameState.coins, GameState.pace).x > 0.0:
			counts[int(u.category)] += 1
	for i: int in _tab_buttons.size():
		_tab_buttons[i].text = TAB_NAMES[i] + ("  (%d)" % counts[i] if counts[i] > 0 else "")


## Use the same numbers as the working tool, including Sea Chart bonuses.
func _tool_line(tool: CleanupTool) -> String:
	match tool.def.kind:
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
	if not b.crew_stations.is_empty():
		return "%d crew / %d tools / speed %.1f" % [b.crew_stations.size(), b.tool_slots, b.max_speed]
	return "%d tool slots / top speed %.1f" % [b.tool_slots, b.max_speed]


# =============================================================================
# Buying
# =============================================================================

func _on_buy(c: Card) -> void:
	var u: UpgradeDef = c.upgrade
	var before: String = c.evolution.text
	var bought: int = GameState.buy(u, _want)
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
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	_root.add_child(margin)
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
	var buy_label := Label.new()
	buy_label.theme_type_variation = &"HeaderLabel"
	buy_label.text = "Buy"
	buy_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(buy_label)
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
	for i: int in TAB_NAMES.size():
		var b := Button.new()
		b.text = TAB_NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(120, 50)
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
	b.add_theme_color_override(&"font_outline_color", Color("fff4d8"))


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
	c.about.text = InputDefaults.words(u.description)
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


func _fit_columns() -> void:
	var w: float = _scroll.size.x
	if w <= 0.0:
		return
	_grid.columns = maxi(1, int((w + float(CARD_GAP)) / (CARD_SIZE.x + float(CARD_GAP))))
	_roster.fit(mini(_grid.columns, CrewDef.SPECIALTIES.size()))


func _on_tab(i: int) -> void:
	if i != _tab:
		_tab = i
		_rebuild()


func _on_amount(amount: int) -> void:
	_want = amount
	_refresh_all()
