class_name StreamPanel
extends CanvasLayer
## The chat simulator (F2; spec section 13.1): try every chat event without a
## real stream. Type a pretend viewer name, press any help or sabotage tier,
## send a flood of small ones (they merge into one bigger event), or switch on
## Chaos Mode to have made-up viewers spam random events. "Pretend platform"
## tags the events as Twitch, TikTok, YouTube... (or a random mix) to try the
## platform tags and prices. "Event prices" opens the price menu. Live numbers at the bottom show the queue, merges, the
## shield and the never-trapped checks.

const FLOOD_SIZE: int = 10
## The bigger of the two pretend like buttons.
const LIKES: int = 142
const RATES: Array[float] = [12.0, 24.0, 60.0, 120.0]

var manager: StreamManager
var view: FirstPersonCamera

var _panel: PanelContainer
var _title: Label
var _name_box: LineEdit
var _commands: CheckButton
## The ten event buttons (event id -> button): their hints show the price.
var _event_buttons: Dictionary[StringName, Button] = {}
var _vote: Button
var _boost: Button
var _storm: Button
var _chaos_button: Button
var _rate_buttons: Array[Button] = []
var _platform_pick: OptionButton
## The ids behind _platform_pick's items.
var _platform_ids := PackedStringArray()
var _queue_status: Label
var _info: Label
var _info_wait: float = 0.0


func setup(stream_manager: StreamManager, first_person: FirstPersonCamera) -> void:
	manager = stream_manager
	view = first_person
	name = "StreamPanel"
	layer = 91
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visibility_changed.connect(_on_visibility_changed)
	visible = false


## Don't scan the queue while hidden. Refresh on the first frame back.
func _on_visibility_changed() -> void:
	set_process(visible)
	_info_wait = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_stream_sim") and (visible or GameState.is_playing()):
		visible = not visible
		if visible and view != null:
			view.release_mouse()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override(&"panel", UiTheme.panel_box())
	_panel.resized.connect(_place_panel)
	get_viewport().size_changed.connect(_place_panel)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	_panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 28)
	box.add_child(header)
	_title = _text("", UiTheme.display_font(), 26)
	header.add_child(_title)
	EventBus.controls_changed.connect(_refresh_title)
	_refresh_title()
	_commands = CheckButton.new()
	_commands.name = "FreeChatCommands"
	_commands.focus_mode = Control.FOCUS_NONE
	_commands.tooltip_text = "Allow viewers to trigger the ten !commands below. Paid events and simulator buttons always work."
	_commands.toggled.connect(_toggle_commands)
	header.add_child(_commands)
	EventBus.settings_changed.connect(_sync_commands)
	_sync_commands(&"stream", &"free_chat_commands")
	_button(header, "Event prices...", _open_prices)
	var name_row := HBoxContainer.new()
	box.add_child(name_row)
	name_row.add_child(_text("Viewer:", UiTheme.body_font(800), 18))
	_name_box = LineEdit.new()
	_name_box.text = "TestViewer"
	_name_box.max_length = 40
	_name_box.custom_minimum_size = Vector2(240, 0)
	name_row.add_child(_name_box)
	var random := Button.new()
	random.text = "Random"
	random.focus_mode = Control.FOCUS_NONE
	random.pressed.connect(_random_name)
	name_row.add_child(random)
	name_row.add_spacer(false)
	name_row.add_child(_text("Pretend platform:", UiTheme.body_font(800), 18))
	_platform_pick = OptionButton.new()
	_platform_pick.focus_mode = Control.FOCUS_NONE
	for k: int in manager.def.platform_ids.size():
		_platform_ids.append(manager.def.platform_ids[k])
		_platform_pick.add_item(manager.def.platform_name(manager.def.platform_ids[k]))
	_platform_ids.append(SimulatorAdapter.MIXED)
	_platform_pick.add_item("A random mix")
	_platform_pick.select(maxi(_platform_ids.find(manager.simulator.pretend), 0))
	_platform_pick.item_selected.connect(_on_platform)
	name_row.add_child(_platform_pick)
	box.add_child(_text("Chat helps:", UiTheme.body_font(800), 18))
	_tier_row(box, &"help")
	box.add_child(_text("Chat sabotages:", UiTheme.body_font(800), 18))
	_tier_row(box, &"sabotage")
	var flood := HBoxContainer.new()
	flood.add_theme_constant_override(&"separation", 6)
	box.add_child(flood)
	_button(flood, "Flood: %d small helps" % FLOOD_SIZE, _flood.bind(&"help"))
	_button(flood, "Flood: %d small dumps" % FLOOD_SIZE, _flood.bind(&"sabotage"))
	_button(flood, "Trio: 2 whales + Trashnado", _trio)
	var free := HBoxContainer.new()
	free.add_theme_constant_override(&"separation", 6)
	box.add_child(free)
	_button(free, "New follower", _follow).tooltip_text = "Each press is a new viewer following you."
	_button(free, "1 like", _like.bind(1))
	_button(free, "%d likes" % LIKES, _like.bind(LIKES)).tooltip_text = "Likes are added up and dropped together every few seconds."
	_vote = _button(free, "Open vote", _open_vote)
	_vote.tooltip_text = "Team Tides: let chat vote to speed up Help or Sabotage for a while."
	_boost = _button(free, "!boost", _cast_vote.bind("!boost"))
	_storm = _button(free, "!storm", _cast_vote.bind("!storm"))
	var chaos := HBoxContainer.new()
	chaos.add_theme_constant_override(&"separation", 6)
	box.add_child(chaos)
	_chaos_button = _button(chaos, "Chaos Mode: OFF", _toggle_chaos)
	for r: float in RATES:
		_rate_buttons.append(_button(chaos, "%d/min" % int(r), _set_rate.bind(r)))
	_queue_status = _text("", UiTheme.body_font(800), 18)
	box.add_child(_queue_status)
	_info = _text("", UiTheme.body_font(600), 16)
	box.add_child(_info)
	_refresh_chaos()
	_refresh_prices()


func _place_panel() -> void:
	var room: Vector2 = get_viewport().get_visible_rect().size - Vector2(48, 32)
	var fit: float = minf(1.0, minf(room.x / maxf(_panel.size.x, 1.0), room.y / maxf(_panel.size.y, 1.0)))
	_panel.scale = Vector2.ONE * maxf(fit, 0.1)
	_panel.position = Vector2(24, minf(200.0, room.y + 16.0 - _panel.size.y * fit))


func _refresh_title() -> void:
	_title.text = InputDefaults.words("Chat simulator ({key:toggle_stream_sim})")


func _toggle_commands(on: bool) -> void:
	Settings.set_value(&"stream", &"free_chat_commands", on)


## Both F2 and Settings > Stream control the same live rules. Don't emit a
## second toggle when the other screen changes the setting.
func _sync_commands(section: StringName, key: StringName) -> void:
	if section == &"stream" and key == &"free_chat_commands":
		_commands.set_pressed_no_signal(Settings.free_chat_commands)
		_commands.text = "Free chat commands: %s" % ("ON" if Settings.free_chat_commands else "OFF")
	elif section == &"stream" and key == &"event_prices":
		_refresh_prices.call_deferred() # after StreamManager has read them


## Point at an event button to see what it costs on the pretend platform.
func _refresh_prices() -> void:
	var platform: String = manager.simulator.pretend
	for kind: StringName in [&"help", &"sabotage"]:
		for d: StreamEventDef in manager.def.events_of(kind):
			var cost: String = ""
			if platform != SimulatorAdapter.MIXED and platform != "sim":
				cost = "Costs %s on %s. " % [manager.def.amount_text(platform, manager.prices.price(platform, d)),
						manager.def.platform_name(platform)]
			_event_buttons[d.id].tooltip_text = "Simulate this event. %sViewers can use %s for free when free chat commands are on." % [
					cost, d.chat_command]


func _open_prices() -> void:
	var menu := get_tree().get_first_node_in_group(&"price_menu") as PriceMenu
	if menu != null:
		menu.open(menu.in_use(), false, manager.simulator.pretend)


func _tier_row(parent: Container, kind: StringName) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	parent.add_child(row)
	for d: StreamEventDef in manager.def.events_of(kind):
		_event_buttons[d.id] = _button(row, "%s\n%s" % [d.display_name, d.chat_command], _send.bind(kind, d.tier))


func _button(parent: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _text(text: String, font: Font, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", UiTheme.INK)
	return l


func _send(kind: StringName, tier: int) -> void:
	manager.simulator.send(_name_box.text, kind, tier)


## Demonstrate both repeated and opposing events, using the usual queue.
func _follow() -> void:
	manager.simulator.follow(_name_box.text)


func _like(count: int) -> void:
	manager.simulator.like(_name_box.text, count)


func _open_vote() -> void:
	if manager.teams != null:
		manager.teams.open_vote()
		_info_wait = 0.0


func _cast_vote(choice: String) -> void:
	var key: String = _name_box.text.strip_edges().to_lower()
	if not key.is_empty():
		manager.push({"vote": choice, "key": "sim:" + key})


func _trio() -> void:
	manager.simulator.send("SeaPickle", &"help", 3)
	manager.simulator.send("TideTurner", &"help", 3)
	manager.simulator.send("SaltyPretzel", &"sabotage", 5)


func _flood(kind: StringName) -> void:
	for k: int in FLOOD_SIZE:
		var who: String = SimulatorAdapter.FAKE_NAMES[(k * 7 + Time.get_ticks_msec()) % SimulatorAdapter.FAKE_NAMES.size()]
		manager.simulator.send(who, kind, 1)


func _on_platform(index: int) -> void:
	manager.simulator.pretend = _platform_ids[index]
	_refresh_prices()


## Keep the menu and the simulator in sync during scripted demos.
func select_platform(id: String) -> void:
	var index: int = _platform_ids.find(id)
	if index >= 0:
		_platform_pick.select(index)
	manager.simulator.pretend = id
	_refresh_prices()


func _random_name() -> void:
	_name_box.text = SimulatorAdapter.FAKE_NAMES[randi() % SimulatorAdapter.FAKE_NAMES.size()]


func _toggle_chaos() -> void:
	manager.simulator.chaos = not manager.simulator.chaos
	_refresh_chaos()


func _set_rate(r: float) -> void:
	manager.simulator.chaos_per_minute = r
	_refresh_chaos()


func _refresh_chaos() -> void:
	_chaos_button.text = "Chaos Mode: %s" % ("ON" if manager.simulator.chaos else "OFF")
	for k: int in _rate_buttons.size():
		_rate_buttons[k].disabled = is_equal_approx(RATES[k], manager.simulator.chaos_per_minute)


func _process(delta: float) -> void:
	if not visible or manager.events == null:
		return
	_info_wait -= delta
	if _info_wait > 0.0:
		return
	_info_wait = 0.25
	var teams: TeamTides = manager.teams
	_vote.visible = teams != null
	_boost.visible = teams != null
	_storm.visible = teams != null
	if teams != null:
		_vote.disabled = teams.vote_left > 0.0 or teams.challenge_left > 0.0 or Settings.chat_paused
		_boost.disabled = teams.vote_left <= 0.0 or Settings.chat_paused
		_storm.disabled = _boost.disabled
		_vote.text = "Open vote"
		_boost.text = "!boost"
		_storm.text = "!storm"
		if teams.vote_left > 0.0:
			_vote.text = "Vote: %ds" % ceili(teams.vote_left)
			_boost.text = "!boost %d" % teams.boosts
			_storm.text = "!storm %d" % teams.storms
		elif teams.challenge_left > 0.0:
			_vote.text = "%s x%d: %ds" % [String(teams.winner).capitalize(), manager.def.challenge_factor, ceili(teams.challenge_left)]
	var ev: ChatEvents = manager.events
	var q: StreamQueue = manager.queue
	var d: StreamDef = manager.def
	var counts: Dictionary[String, int] = q.waiting_by_platform()
	var platforms := PackedStringArray()
	for id: String in d.platform_ids:
		platforms.append("%s %d" % [d.platform_name(id), counts.get(id, 0)])
	platforms.append("Other %d" % counts.get("", 0))
	var paused: String = " (paused)" if Settings.chat_paused or get_tree().paused else ""
	_queue_status.text = "Shared queue%s    %d waiting    %d/%d running    %d received    %d flood merges\n" % [
			paused, q.waiting.size(), ev.running(), d.max_running, manager.received, q.merges] \
			+ "Waiting events:    " + "    ".join(platforms)
	var room: String = "-" if ev.smallest_room >= 1 << 30 else str(ev.smallest_room)
	_info.text = "Up to %d events at once, including repeats. Merged events count once per platform involved.\n" % d.max_running \
			+ "Over %d waiting: help and sabotage merge separately. Sabotage starts: %d / %d in 60 s. Extras wait.\n" % [
				mini(d.merge_at, d.max_waiting), q.sabotage_last_minute(manager.clock), d.sabotage_per_minute] \
			+ "Free commands: %s s per viewer per platform, %d per %s s across all chats.    Shield hits: %d    Gifts under the cheapest price: %d\n" % [
				str(manager.rules.command_cooldown), d.max_running, str(d.command_window), manager.stats.blocked, manager.too_small] \
			+ "Follows: %d (repeats ignored: %d)    Likes: %d    Waiting: %d follows, %d likes\n" % [
				manager.social.follows, manager.social.repeats, manager.social.likes,
				manager.social.waiting_follows(), manager.social.waiting_likes()] \
			+ "Trap checks %d (slowest %.1f ms)   moved %d   trimmed %d   sea parted %d   least room %s" % [
				ev.checks, ev.check_ms_max, ev.moved, ev.trimmed, ev.rescues, room]
