extends SceneTree
## The streamer's event prices: the rules, the settings file, the live game and
## the price menu. No chat connections; the player's settings are never touched.
## godot --headless --path . --script res://tests/test_event_prices.gd

const PLATFORMS: PackedStringArray = ["twitch", "tiktok", "youtube", "kick", "facebook"]

var _passed: int = 0
var _failed: int = 0
var _def: StreamDef


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(quit.bind(1)) # A script error must fail, not hang.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	_def = load("res://data/stream_events.tres") as StreamDef
	_test_defaults()
	_test_changes()
	_test_picking()
	_test_queue()
	_test_gifts()
	_test_boxes()
	_test_settings_file()
	await _test_game()
	print("Event prices: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _event(id: StringName) -> StreamEventDef:
	for e: StreamEventDef in _def.help_events + _def.sabotage_events:
		if e.id == id:
			return e
	return null


## Out of the box every amount buys exactly what it always did.
func _test_defaults() -> void:
	var p := ChatPrices.new(_def)
	var same: bool = true
	for amount: int in [1, 2, 99, 100, 101, 499, 500, 999, 1000, 4999, 5000, 5001, 999999]:
		for kind: StringName in [&"help", &"sabotage"]:
			var old_tier: int = 1
			for e: StreamEventDef in _def.events_of(kind):
				if amount >= e.min_amount:
					old_tier = e.tier
			for platform: String in PLATFORMS:
				same = same and p.pick(kind, {platform: amount}).tier == old_tier
	_check(same, "the game's prices buy the same events as before, on every platform")
	_check(p.sub_value("twitch") == 500 and p.to_save().is_empty() and not p.is_changed("twitch"),
			"nothing is saved until the streamer changes something")
	_check(_def.currency("twitch") == "Bits" and _def.currency("tiktok") == "coins" and _def.uses_money("youtube")
			and _def.currency("kick") == "KICKs" and _def.currency("facebook") == "Stars" and _def.currency("odysee") == "points",
			"every platform has its own currency")
	_check(_def.amount_text("twitch", 1500) == "1,500 Bits" and _def.amount_text("tiktok", 1) == "1 coin"
			and _def.amount_text("youtube", 250) == "$2.50", "amounts read naturally")
	_check(_def.platform_currencies.size() == _def.platform_ids.size(), "no platform is missing its currency")


func _test_changes() -> void:
	var p := ChatPrices.new(_def)
	var whale: StreamEventDef = _event(&"hungry_whale")
	p.set_price("twitch", "hungry_whale", 800)
	p.set_price("tiktok", "hungry_whale", 50)
	_check(p.price("twitch", whale) == 800 and p.price("tiktok", whale) == 50 and p.price("kick", whale) == 500,
			"each platform keeps its own price")
	_check(p.to_save() == {"twitch": {"hungry_whale": 800}, "tiktok": {"hungry_whale": 50}}, "only changes are saved")
	p.set_price("twitch", "hungry_whale", 500)
	_check(not p.is_changed("twitch") and p.is_changed("tiktok"), "typing the game's own price counts as no change")
	p.set_price("instagram", "hungry_whale", 77)
	_check(p.price("other", whale) == 77 and p.price("some_new_app", whale) == 77, "unknown platforms share one list")
	p.reset("tiktok")
	_check(p.price("tiktok", whale) == 500 and p.price("other", whale) == 77, "reset touches one platform only")
	p.set_price("kick", "hungry_whale", -5)
	_check(p.price("kick", whale) == 1, "a price can't go under 1")
	p.set_price("kick", "no_such_event", 5)
	_check(not p.to_save()["kick"].has("no_such_event"), "unknown events are ignored")
	# A hand-edited or damaged settings file.
	p.load_saved({"twitch": {"hungry_whale": 900.0, "trashnado": "lots", "gone": 4, 7: 7}, "kick": 3, 5: {}, "mars": {"litterbug": 9}})
	_check(p.to_save() == {"twitch": {"hungry_whale": 900}}, "nonsense in the settings file is skipped")


func _test_picking() -> void:
	var p := ChatPrices.new(_def)
	p.set_price("twitch", "seagull_squad", 50)
	_check(p.pick(&"help", {"twitch": 49}) == null and p.pick(&"help", {"twitch": 50}).id == &"seagull_squad",
			"under the cheapest price buys nothing")
	_check(p.pick(&"sabotage", {"twitch": 1}).id == &"litterbug", "help and sabotage prices are separate")
	# A streamer may price a smaller event above a bigger one.
	p.set_price("twitch", "hungry_whale", 3000)
	_check(p.pick(&"help", {"twitch": 2999}).id == &"cleanup_fleet" and p.pick(&"help", {"twitch": 3000}).id == &"hungry_whale",
			"a gift buys the priciest event it can pay for, whatever the order")
	p.set_price("twitch", "hungry_whale", 1000)
	_check(p.pick(&"help", {"twitch": 1000}).id == &"cleanup_fleet", "same price: the bigger event wins")
	_check(p.hidden_by("twitch", _event(&"hungry_whale")) == _event(&"cleanup_fleet")
			and p.hidden_by("twitch", _event(&"cleanup_fleet")) == null, "the menu can point out the one that never happens")
	# Every event can be bought for exactly its price, with any different prices.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var exact: bool = true
	for round_no: int in 200:
		var used: Dictionary = {}
		for e: StreamEventDef in _def.help_events:
			var cost: int = rng.randi_range(1, 20000)
			while used.has(cost):
				cost += 1
			used[cost] = true
			p.set_price("kick", String(e.id), cost)
		for e: StreamEventDef in _def.help_events:
			exact = exact and p.pick(&"help", {"kick": p.price("kick", e)}) == e
	_check(exact, "paying an event's exact price always buys that event")


func _test_queue() -> void:
	var q := StreamQueue.new(_def)
	q.prices.set_price("twitch", "seagull_squad", 50)
	q.prices.set_price("twitch", "cleanup_bomb", 200)
	_check(not q.push(ChatRules.make_event("twitch", "Ann", &"help", 10, "bits", "")) and q.waiting.is_empty(),
			"a gift under the cheapest price never joins the queue")
	_check(q.push(ChatRules.make_event("twitch", "Ann", &"help", 199, "bits", "")) and q.waiting[0]["tier"] == 1
			and q.push(ChatRules.make_event("tiktok", "Bob", &"help", 199, "gift", "")) and q.waiting[1]["tier"] == 2,
			"the same amount buys by each platform's own prices")
	# Half a price in Bits + half a price in coins = one event.
	q = StreamQueue.new(_def)
	q.prices.set_price("twitch", "trashnado", 2000)
	q.prices.set_price("tiktok", "trashnado", 10000)
	q.push(ChatRules.make_event("twitch", "Ann", &"sabotage", 1000, "bits", ""))
	q.push(ChatRules.make_event("tiktok", "Bob", &"sabotage", 4000, "gift", ""))
	q.merge()
	_check(q.waiting.size() == 1 and q.waiting[0]["tier"] == 4, "1/2 + 2/5 of a Trashnado isn't one yet")
	q.push(ChatRules.make_event("tiktok", "Cat", &"sabotage", 1000, "gift", ""))
	q.merge()
	_check(q.waiting[0]["tier"] == 5 and q.waiting[0]["users"].size() == 3, "1/2 + 1/2 is, and everybody gets credit")
	# Cheap prices must not turn a pile of free commands into a paid event.
	q = StreamQueue.new(_def)
	for e: StreamEventDef in _def.help_events:
		q.prices.set_price("twitch", String(e.id), e.tier)
	for k: int in 12:
		var free: Dictionary = ChatRules.make_event("twitch", "V%d" % k, &"help", 1, "command", "!clean")
		free["forced_tier"] = 1
		q.push(free)
	q.merge()
	_check(q.waiting.size() == 1 and q.waiting[0]["tier"] == 1 and q.waiting[0]["merged"] == 12,
			"free commands never add up to a paid event")
	q.push(ChatRules.make_event("twitch", "Rich", &"help", 5, "bits", ""))
	q.merge()
	_check(q.waiting[0]["tier"] == 5, "a paid gift in the pile still counts")


func _test_gifts() -> void:
	var rules := ChatRules.new(_def)
	rules.prices.set_price("twitch", ChatPrices.SUB, 250)
	rules.prices.set_price("youtube", ChatPrices.SUB, 499)
	var sub: Dictionary = rules.from_twitch(TwitchIrc.parse("@msg-id=sub;display-name=Sam;login=sam :tmi.twitch.tv USERNOTICE #chan"), 0.0)
	var bomb: Dictionary = rules.from_twitch(TwitchIrc.parse("@msg-id=submysterygift;msg-param-mass-gift-count=4;display-name=Gus;login=gus :tmi.twitch.tv USERNOTICE #chan"), 0.0)
	var member: Dictionary = rules.from_social_stream({"chatname": "M", "type": "youtube", "event": "sponsorship"}, 0.0)
	var kick_sub: Dictionary = rules.from_streamerbot({"event": {"source": "Kick", "type": "Subscription"}, "data": {"user": {"name": "K"}}}, 0.0)
	_check(sub["amount"] == 250 and bomb["amount"] == 1000 and member["amount"] == 499 and kick_sub["amount"] == 500,
			"subs count as what the streamer chose, per platform")
	# The platform's own number beats a rounded dollar value.
	var coins: Dictionary = rules.from_social_stream({"chatname": "T", "type": "tiktok", "event": "gift", "hasDonation": "3 roses",
			"donoValue": 0.08, "meta": {"giftName": "Rose", "coinsPerGift": 5}}, 0.0)
	var kicks: Dictionary = rules.from_social_stream({"chatname": "K", "type": "kick", "hasDonation": "100 KICKs", "donoValue": 0.9}, 0.0)
	var stars: Dictionary = rules.from_social_stream({"chatname": "F", "type": "facebook", "hasDonation": "300 stars", "donoValue": 2.5}, 0.0)
	var tip: Dictionary = rules.from_social_stream({"chatname": "D", "type": "twitch", "hasDonation": "$4.00", "donoValue": 4}, 0.0)
	var chat: Dictionary = rules.from_social_stream({"chatname": "Y", "type": "youtube", "hasDonation": "$2.50", "donoValue": 2.5}, 0.0)
	_check(coins["amount"] == 15 and kicks["amount"] == 100 and stars["amount"] == 300, "coins, KICKs and Stars are read as they are")
	var map: ChatRules.JsonMap = WebSocketAdapter.map_for(0, {}, PackedStringArray())
	var dollars: Dictionary = rules.from_json({"user": "J", "amount": 2.5, "platform": "YouTube"}, map)
	var sent_stars: Dictionary = rules.from_json({"user": "J", "amount": 250, "platform": "facebook"}, map)
	_check(dollars["amount"] == 250 and sent_stars["amount"] == 250, "another bridge sends dollars for YouTube, Stars for Facebook")
	_check(tip["amount"] == 400 and chat["amount"] == 250, "real money is counted in cents")


func _test_boxes() -> void:
	var p := ChatPrices.new(_def)
	_check(p.box_text("twitch", 12500) == "12,500" and p.box_text("youtube", 12500) == "125.00", "boxes show the platform's currency")
	_check(p.read_box("twitch", " 1,500 ") == 1500 and p.read_box("tiktok", "75") == 75 and p.read_box("twitch", "12.6") == 13,
			"typed numbers are read")
	_check(p.read_box("youtube", "$2.50") == 250 and p.read_box("youtube", "2,50") == 250 and p.read_box("youtube", "3") == 300
			and p.read_box("youtube", "1,500") == 150000 and p.read_box("youtube", "1,234.5") == 123450, "typed dollars are read, both ways of writing them")
	var bad: bool = true
	for text: String in ["", "free", "-5", "0", "1.2.3", "$", "ten"]:
		bad = bad and p.read_box("twitch", text) == 0 and p.read_box("youtube", text) == 0
	_check(bad, "anything that isn't a price is refused")
	_check(p.read_box("twitch", "99999999999999999999") == ChatPrices.HIGHEST, "silly numbers stop at the highest price")
	var round_trip: bool = true
	for amount: int in [1, 7, 99, 100, 12345, 1000000]:
		for platform: String in PLATFORMS:
			round_trip = round_trip and p.read_box(platform, p.box_text(platform, amount)) == amount
	_check(round_trip, "what a box shows reads back as the same price")
	# The + and - buttons climb the whole ladder and come back the same way.
	var up: Array[int] = [ChatPrices.LOWEST]
	while up[-1] < ChatPrices.HIGHEST and up.size() < 200:
		up.append(ChatPrices.step(up[-1], true))
	var ladder: bool = up[-1] == ChatPrices.HIGHEST and up.has(100) and up.has(500) and up.has(1000) and up.has(5000)
	for k: int in range(1, up.size()):
		ladder = ladder and up[k] > up[k - 1] and ChatPrices.step(up[k], false) == up[k - 1]
	_check(ladder and up.size() < 70, "+ and - step through round numbers (%d steps in all)" % up.size())
	_check(ChatPrices.step(1, false) == 1 and ChatPrices.step(ChatPrices.HIGHEST, true) == ChatPrices.HIGHEST
			and ChatPrices.step(437, true) == 500 and ChatPrices.step(437, false) == 400, "in-between prices snap to the next one")


func _test_settings_file() -> void:
	var settings: Node = root.get_node(^"Settings")
	_check(settings.get(&"persist") == false, "tests never write the player's settings")
	var path: String = "user://test_event_prices_%d.cfg" % OS.get_process_id()
	settings.set(&"event_prices", {"twitch": {"hungry_whale": 800}, "youtube": {"sub": 499}})
	settings.set(&"prices_shown", PackedStringArray(["twitch_on"]))
	_check(settings.call(&"save_to", path) == OK, "settings save")
	settings.set(&"event_prices", {})
	settings.set(&"prices_shown", PackedStringArray())
	_check(settings.call(&"load_from", path) and settings.get(&"event_prices") == {"twitch": {"hungry_whale": 800}, "youtube": {"sub": 499}}
			and settings.get(&"prices_shown").has("twitch_on"), "prices survive a restart")
	# A file from before prices existed, with "Gift coins x 2".
	var old := ConfigFile.new()
	old.set_value("stream", "gift_scale", 2.0)
	old.save(path)
	settings.set(&"event_prices", {})
	settings.call(&"load_from", path)
	var p := ChatPrices.new(_def, settings.get(&"event_prices"))
	var same: bool = true
	for coins: int in [1, 49, 50, 249, 250, 500, 2499, 2500]:
		same = same and p.pick(&"help", {"tiktok": coins}) == ChatPrices.new(_def).pick(&"help", {"tiktok": coins * 2})
	_check(same and p.is_changed("tiktok") and not p.is_changed("twitch"), "an old gift multiplier becomes matching TikTok prices")
	old.set_value("stream", "gift_scale", 1.0)
	old.save(path)
	settings.set(&"event_prices", {})
	settings.call(&"load_from", path)
	_check(settings.get(&"event_prices") == {}, "the old normal multiplier changes nothing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	settings.set(&"event_prices", {})
	settings.set(&"prices_shown", PackedStringArray())


## The real game: a price change reaches the live queue, and the menus work.
func _test_game() -> void:
	var settings: Node = root.get_node(^"Settings")
	var state: Node = root.get_node(^"GameState")
	for key: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
		settings.set(key, false)
	settings.set(&"twitch_channel", "") # no channel, no session ID: nothing can connect
	settings.set(&"social_session", "")
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var world: Node = main.get_node(^"World")
	var manager: Node = world.get(&"stream")
	var menu: Node = get_first_node_in_group(&"price_menu")
	var pause: Node = main.get_node(^"SettingsMenu")
	_check(menu != null and manager != null and state.call(&"is_playing"), "the game is running with a price menu ready")

	# --- Opened from F2, in the middle of playing --------------------------------
	world.get(&"stream_panel").call(&"select_platform", "twitch")
	world.get(&"stream_panel").call(&"_open_prices")
	_check(menu.call(&"is_open") and paused and not state.call(&"is_playing"), "the menu pauses the game")
	_check(menu.get(&"_platforms").size() == 6 and menu.get(&"_platform") == "twitch", "no chat on: every platform, starting at the pretend one")
	var whale: Object = _row(menu, "hungry_whale")
	_check(whale.get(&"box").text == "500" and whale.get(&"unit").text == "Bits" and menu.get(&"_reset").disabled, "it starts with the game's prices, in Bits")
	settings.set(&"event_power", 0.5)
	settings.set(&"dump_power", 1.5)
	menu.call(&"_refresh")
	_check(String(whale.get(&"small").text).contains("3,750")
			and String(_row(menu, "meteor_shower").get(&"small").text).contains("2,400"),
			"price hints apply power to both sides and difficulty only to sabotage")
	settings.set(&"event_power", 1.0)
	settings.set(&"dump_power", 1.0)
	whale.get(&"box").text = "800"
	whale.get(&"box").text_submitted.emit("800")
	_check(settings.get(&"event_prices") == {"twitch": {"hungry_whale": 800}} and not menu.get(&"_reset").disabled, "Enter saves a price")
	menu.call(&"_on_step", whale, true)
	_check(whale.get(&"box").text == "1,000" and String(whale.get(&"small").text).contains("same price as Cleanup Fleet"),
			"+ steps up, and the menu warns when an event can't be bought any more")
	whale.get(&"box").text = "oops"
	whale.get(&"box").focus_exited.emit()
	_check(whale.get(&"box").text == "1,000", "a typo brings the old price back")
	whale.get(&"box").text = "750"
	menu.call(&"_show_page", "youtube")
	_check(settings.get(&"event_prices") == {"twitch": {"hungry_whale": 750}} and whale.get(&"box").text == "5.00"
			and whale.get(&"unit").text == "USD", "changing page keeps what you typed; YouTube is in dollars")
	whale.get(&"box").text = "7.50"
	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	menu.call(&"_input", esc)
	_check(not menu.call(&"is_open") and not paused and state.call(&"is_playing") and not pause.call(&"is_open"), "Esc goes back to playing")
	_check(settings.get(&"event_prices")["youtube"] == {"hungry_whale": 750}, "and saves the box you were in")

	# --- The new prices are live ---------------------------------------------------
	world.get(&"chat_events").process_mode = Node.PROCESS_MODE_DISABLED
	settings.set(&"chat_paused", true) # keep them in the queue so we can look
	var queue: StreamQueue = manager.get(&"queue")
	queue.waiting.clear()
	manager.call(&"push", ChatRules.make_event("twitch", "Ann", &"help", 749, "bits", ""))
	manager.call(&"push", ChatRules.make_event("twitch", "Bob", &"help", 750, "bits", ""))
	manager.call(&"push", ChatRules.make_event("kick", "Cat", &"help", 749, "gift", ""))
	_check(queue.waiting.map(func(e: Dictionary) -> int: return e["tier"]) == [2, 3, 3], "749 Bits: a bomb. 750: the whale. Kick keeps 500")
	manager.get(&"simulator").call(&"send", "Test", &"help", 3)
	var sent: Array[Dictionary] = []
	manager.get(&"simulator").call(&"poll", 0.0, 0.0, sent)
	_check(sent[0]["amount"] == 750, "the F2 buttons pay the streamer's price")
	queue.waiting.clear()
	settings.call(&"set_value", &"stream", &"event_prices", {"twitch": {"seagull_squad": 20}})
	manager.call(&"push", ChatRules.make_event("twitch", "Dan", &"help", 19, "bits", ""))
	_check(queue.waiting.is_empty() and manager.get(&"too_small") == 1, "a gift under the cheapest price is counted, not run")
	settings.call(&"set_value", &"stream", &"event_prices", {})

	# --- Switching on a chat asks about prices, once -------------------------------
	pause.call(&"open")
	pause.call(&"_on_check", true, &"stream", &"twitch_on")
	_check(menu.call(&"is_open") and menu.get(&"_platforms") == PackedStringArray(["twitch"]) and menu.get(&"_first_time")
			and menu.get(&"_done").text == "Keep these prices", "switching on Twitch asks for Bit prices")
	menu.call(&"close")
	_check(paused and pause.call(&"is_open") and settings.get(&"event_prices") == {}, "keeping them changes nothing and goes back to Settings")
	pause.call(&"_on_check", false, &"stream", &"twitch_on")
	pause.call(&"_on_check", true, &"stream", &"twitch_on")
	_check(not menu.call(&"is_open"), "it only asks the first time")
	pause.call(&"_on_check", true, &"stream", &"social_on")
	_check(menu.call(&"is_open") and menu.get(&"_platforms")[0] == "youtube" and menu.get(&"_platforms").size() == 6,
			"Social Stream Ninja asks for every platform it can bring")
	menu.call(&"close")
	settings.call(&"set_value", &"stream", &"social_on", false)
	_check(menu.call(&"in_use") == PackedStringArray(["twitch"]), "F2 then shows only the platforms in use")
	settings.set(&"custom_platform", "Facebook")
	pause.call(&"_open_prices", &"custom_on")
	_check(menu.get(&"_platforms") == PackedStringArray(["facebook"]) and _row(menu, "sub").get(&"unit").text == "Stars",
			"the other bridge follows the platform typed for it")
	menu.call(&"close")
	pause.call(&"close")
	_check(not paused and state.call(&"is_playing"), "and the game carries on")
	settings.call(&"set_value", &"stream", &"twitch_on", false)
	settings.set(&"custom_platform", "")
	settings.set(&"chat_paused", false)
	settings.set(&"prices_shown", PackedStringArray())
	main.queue_free()
	await process_frame


func _row(menu: Node, key: String) -> Object:
	for row: Object in menu.get(&"_rows"):
		if row.get(&"key") == key:
			return row
	return null
