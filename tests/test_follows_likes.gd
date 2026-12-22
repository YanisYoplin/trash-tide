extends SceneTree
## Follows and stream likes: reading each chat's messages, never counting a
## like twice, and the real game dropping exactly that much trash, safely.
## No chat connections; the player's settings are never touched.
## godot --headless --path . --script res://tests/test_follows_likes.gd

var _passed: int = 0
var _failed: int = 0
var _def: StreamDef


func _initialize() -> void:
	create_timer(75.0, true, false, true).timeout.connect(quit.bind(1)) # A script error must fail, not hang.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	_def = load("res://data/stream_events.tres") as StreamDef
	_test_messages()
	_test_follows()
	_test_like_totals()
	_test_batches()
	_test_stats()
	await _test_game()
	print("Follows and likes: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _is_social(e: Dictionary, what: String, platform: String, user: String, count: int) -> bool:
	return e.get("social", "") == what and e["source"] == platform and e["user"] == user and e["count"] == count


func _test_messages() -> void:
	var rules := ChatRules.new(_def)
	# TikTok bridges.
	var like: Dictionary = rules.from_tiktok({"event": "like", "data": {"uniqueId": "reef", "nickname": "Reef",
			"likeCount": 6, "totalLikeCount": 21349}}, 0.0)
	_check(_is_social(like, "like", "tiktok", "Reef", 6) and like["total"] == 21349, "TikTok likes: this viewer's and the stream's")
	_check(_is_social(rules.from_tiktok({"event": "like", "data": {"uniqueId": "a", "nickname": "A"}}, 0.0), "like", "tiktok", "A", 1),
			"a like without a number is one like")
	var total_only: Dictionary = rules.from_tiktok({"event": "like", "data": {"totalLikeCount": 50}}, 0.0)
	_check(total_only["count"] == 0 and total_only["total"] == 50, "a bare total isn't somebody's like")
	var follow: Dictionary = rules.from_tiktok({"event": "follow", "data": {"uniqueId": "reef", "nickname": "Reef"}}, 0.0)
	_check(_is_social(follow, "follow", "tiktok", "Reef", 1) and follow["key"] == "reef", "TikTok follow")
	# Social Stream Ninja.
	_check(_is_social(rules.from_social_stream({"chatname": "Tap", "type": "tiktok", "event": "liked", "userid": "9",
			"meta": {"messageId": "1", "roomId": "2", "likeCount": 15}}, 0.0), "like", "tiktok", "Tap", 15), "Social Stream: a viewer's taps")
	var update: Dictionary = rules.from_social_stream({"type": "youtube", "event": "likes_update", "meta": 5120}, 0.0)
	_check(_is_social(update, "like", "youtube", "", 0) and update["total"] == 5120, "Social Stream: a running total, without a name")
	_check(rules.from_social_stream({"overlayNinja": {"type": "youtube", "event": "likes_update", "meta": 7}}, 0.0).get("total", 0) == 7,
			"the same, wrapped")
	_check(_is_social(rules.from_social_stream({"chatname": "Fay", "type": "tiktok", "event": "followed", "chatmessage": "followed"}, 0.0),
			"follow", "tiktok", "Fay", 1), "Social Stream: followed")
	_check(_is_social(rules.from_social_stream({"chatname": "Yan", "type": "youtube", "event": "new_follower",
			"meta": {"grouped": true, "count": 4, "others": 3}}, 0.0), "follow", "youtube", "Yan", 4), "Social Stream: four new subscribers in one message")
	_check(rules.from_social_stream({"chatname": "x", "type": "kick", "event": "follower_update", "meta": 900}, 0.0).is_empty()
			and rules.from_social_stream({"type": "kick", "event": "viewer_update", "meta": 12}, 0.0).is_empty(), "other counters are ignored")
	# Streamer.bot.
	_check(_is_social(rules.from_streamerbot({"event": {"source": "Kick", "type": "Follow"}, "data": {"user": {"id": "5", "name": "Kit"}}}, 0.0),
			"follow", "kick", "Kit", 1), "Streamer.bot: Kick follow")
	var twitch: Dictionary = rules.from_streamerbot({"event": {"source": "Twitch", "type": "Follow"}, "data": {
			"broadcaster": {"id": "1", "name": "TheStreamer"}, "targetUser": {"id": "77", "login": "tess", "name": "Tess"}}}, 0.0)
	_check(_is_social(twitch, "follow", "twitch", "Tess", 1) and twitch["key"] == "77", "Streamer.bot: Twitch follow (the follower, not the channel)")
	_check(_is_social(rules.from_streamerbot({"event": {"source": "YouTube", "type": "NewSubscriber"}, "data": {"user": {"id": "u", "name": "Uma"}}}, 0.0),
			"follow", "youtube", "Uma", 1), "Streamer.bot: YouTube subscriber")
	_check(rules.from_streamerbot({"event": {"source": "YouTube", "type": "StatisticsUpdated"}, "data": {"likeCount": 88, "viewCount": 4}}, 0.0).get("total", 0) == 88,
			"Streamer.bot: YouTube's like total")
	var asked: Dictionary = (JSON.parse_string(ChatRules.streamerbot_subscribe()) as Dictionary)["events"]
	_check(asked["Kick"].has("Follow") and asked["Twitch"] == ["Follow"] and asked["YouTube"].has("StatisticsUpdated"), "and the game asks for them")
	# Another bridge.
	var map: ChatRules.JsonMap = WebSocketAdapter.map_for(0, {}, PackedStringArray())
	_check(_is_social(rules.from_json({"user": "Bo", "type": "like", "amount": 5, "platform": "YouTube"}, map), "like", "youtube", "Bo", 5)
			and _is_social(rules.from_json({"user": "Bo", "type": "follow", "platform": "facebook"}, map), "follow", "facebook", "Bo", 1),
			"another bridge can send them too")
	# Paid things still count as paid things.
	_check(rules.from_tiktok({"event": "gift", "data": {"nickname": "G", "giftName": "Rose", "diamondCount": 1}}, 0.0).get("amount", 0) == 1
			and rules.from_social_stream({"chatname": "S", "type": "twitch", "event": "new_subscriber"}, 0.0).get("raw_type", "") == "sub", "gifts and subs are unchanged")


func _social() -> ChatSocial:
	var s := ChatSocial.new(_def)
	s.follow_pieces = 25
	return s


func _test_follows() -> void:
	var s: ChatSocial = _social()
	s.add(ChatRules.make_social("follow", "tiktok", "Reef", "reef1", 1))
	s.add(ChatRules.make_social("follow", "tiktok", "Reef renamed", "reef1", 1))
	_check(s.follows == 1 and s.repeats == 1 and s.waiting_follows() == 1, "refollowing does nothing, even after a rename")
	s.add(ChatRules.make_social("follow", "kick", "Reef", "reef1", 1))
	_check(s.follows == 2, "the same name on another platform is somebody else")
	var e: Dictionary = s.next(ChatSocial.FOLLOW)
	_check(e["user"] == "Reef" and e["pieces"] == 25 and e["kind"] == "sabotage" and e["def"] == _def.follow_event, "one follower, one pile")
	s.next(ChatSocial.FOLLOW)
	_check(s.next(ChatSocial.FOLLOW).is_empty(), "and then nothing")
	for k: int in 12:
		s.add(ChatRules.make_social("follow", "tiktok", "F%d" % k, "f%d" % k, 1))
	e = s.next(ChatSocial.FOLLOW)
	_check(e["amount"] == 12 and e["pieces"] == 300 and e["users"].size() == 12 and s.waiting_follows() == 0, "a crowd shares one pile, with credit for all")
	s.follows_on = false
	s.add(ChatRules.make_social("follow", "tiktok", "Late", "late", 1))
	_check(s.waiting_follows() == 0 and s.follows == 14, "switched off: nothing")


func _like(s: ChatSocial, user: String, count: int, total: int = -1) -> void:
	s.add(ChatRules.make_social("like", "tiktok", user, user, count, total))


func _test_like_totals() -> void:
	var s: ChatSocial = _social()
	_like(s, "A", 5, 1005)
	_check(s.likes == 5, "the first total is a starting point: 1,000 old likes don't fall on you")
	_like(s, "B", 3, 1008)
	_check(s.likes == 8, "a message with both numbers counts once")
	_like(s, "", 0, 1020)
	_check(s.likes == 20, "likes TikTok didn't name are filled in from the total")
	_like(s, "C", 10)
	_like(s, "", 0, 1025)
	_check(s.likes == 30, "a total that lags behind adds nothing")
	_like(s, "", 0, 1031)
	_check(s.likes == 31, "until it passes the likes we already had")
	for total: int in [1030, 1031, 1029, 1031]:
		_like(s, "", 0, total)
	_check(s.likes == 31, "liking and un-liking again can't pile up trash")
	_like(s, "", 0, 0)
	_like(s, "", 0, 900)
	_check(s.likes == 31, "a new stream's total is a new starting point")
	_like(s, "", 0, 904)
	_like(s, "", 0, 12)
	_like(s, "", 0, 15)
	_check(s.likes == 38, "and so is a total that starts over")
	# Any mix of named likes and totals adds up to the stream's real number.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var exact: bool = true
	for run: int in 50:
		s = _social()
		var real: int = 500
		_like(s, "", 0, real)
		for step: int in 60:
			var n: int = rng.randi_range(1, 15)
			real += n
			if rng.randf() < 0.6:
				_like(s, "V%d" % (step % 7), n) # TikTok skips some of these
			if rng.randf() < 0.3:
				_like(s, "", 0, real)
		_like(s, "", 0, real)
		exact = exact and s.likes == real - 500
	_check(exact, "however the messages arrive, every like counts exactly once")
	# Switched off for a while, then on: no flood of old likes.
	s = _social()
	_like(s, "", 0, 100)
	s.likes_on = false
	_like(s, "A", 50, 150)
	s.likes_on = true
	_like(s, "B", 2, 152)
	_check(s.likes == 2, "likes from while it was off stay off")


func _test_batches() -> void:
	var s: ChatSocial = _social()
	s.like_pieces = 3
	_like(s, "A", 100)
	_like(s, "B", 40)
	_like(s, "", 2)
	var e: Dictionary = s.next(ChatSocial.LIKE)
	_check(e["amount"] == 142 and e["pieces"] == 426 and e["user"] == "A" and e["users"].size() == 3 and s.waiting_likes() == 0,
			"likes drop together, credited to whoever gave them")
	_like(s, "A", 1)
	_check(s.next(ChatSocial.LIKE).is_empty(), "the next ones add up for a few seconds")
	s.tick(_def.like_batch_seconds)
	_check(s.next(ChatSocial.LIKE)["amount"] == 1, "and then drop")
	# A flood is spread over several drops, and nothing is lost.
	s = _social()
	for k: int in 300:
		_like(s, "V%d" % k, 100)
	var got: int = 0
	var biggest: int = 0
	var drops: int = 0
	while s.waiting_likes() > 0 and drops < 50:
		e = s.next(ChatSocial.LIKE)
		got += int(e.get("pieces", 0))
		biggest = maxi(biggest, int(e.get("pieces", 0)))
		drops += 1
	_check(got == 30000 and biggest <= _def.like_batch_pieces, "30,000 likes: 30,000 pieces, in %d drops" % drops)
	# What found no safe spot comes along next time.
	s = _social()
	_like(s, "A", 10)
	s.landed(s.next(ChatSocial.LIKE), 4)
	s.add(ChatRules.make_social("follow", "kick", "K", "k", 1))
	_check(s.next(ChatSocial.FOLLOW)["pieces"] == 31, "pieces that didn't fit are kept for the next drop")


func _test_stats() -> void:
	var st := StreamStats.new()
	st.credit({"social": &"like", "kind": "sabotage", "users": [["A", 30, "tiktok"], ["", 70, "tiktok"]]}, 100)
	_check(st.dumped == 100 and st.sabotage_events == 0 and st.by_platform["tiktok"] == 100, "likes count as dumped trash, not as attacks")
	_check(st.top(&"sabotage", 5) == [["A", 30, "tiktok"]], "nameless likes stay off the leaderboard")


# =============================================================================
# The real game
# =============================================================================

func _pieces(field: Object) -> int:
	var n: int = 0
	for c: int in field.get(&"count") as PackedByteArray:
		n += c
	return n


## Waits (real seconds) until `done` says so. Returns whether it did.
func _wait(done: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return false


func _test_game() -> void:
	var settings: Node = root.get_node(^"Settings")
	_check(settings.get(&"persist") == false, "tests never write the player's settings")
	for key: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
		settings.set(key, false)
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var world: Node = main.get_node(^"World")
	var manager: Node = world.get(&"stream")
	var events: Node = world.get(&"chat_events")
	var field: Object = world.get(&"field")
	var social: ChatSocial = manager.get(&"social")
	var hud: Node = root.find_child("StreamHud", true, false)
	_check(events != null and hud != null, "the game is running")

	# --- A follower and some likes, at the same time -------------------------------
	var landed: Array[Dictionary] = []
	root.get_node(^"EventBus").connect(&"stream_event_finished", func(e: Dictionary, pieces: int) -> void:
		landed.append({"what": e.get("social", &"paid"), "pieces": pieces, "wanted": e.get("pieces", 0)}))
	var before: int = _pieces(field)
	manager.call(&"push", ChatRules.make_social("follow", "tiktok", "<b>Reef</b>", "reef", 1))
	manager.call(&"push", ChatRules.make_social("like", "tiktok", "Tap", "tap", 142))
	await process_frame
	await process_frame
	_check(events.call(&"social_running", &"follow") and events.call(&"social_running", &"like") and events.call(&"running") == 0,
			"both float down, without using a paid event's place")
	var cards: Array = hud.get(&"_cards")
	_check(cards.size() == 2 and cards[1].get(&"who").text == "142 likes!", "each has its alert")
	_check(manager.get(&"received") == 0 and manager.get(&"queue").sabotage_last_minute(manager.get(&"clock")) == 0,
			"neither uses up the sabotage limit")
	manager.call(&"push", ChatRules.make_social("like", "tiktok", "Tap", "tap", 8))
	# Paid events can still fill all three places.
	for k: int in 3:
		manager.get(&"simulator").call(&"send", "Paid%d" % k, &"help", 1)
	await process_frame
	await process_frame
	_check(events.call(&"running") == 3, "paid events still get all three places")
	_check(await _wait(func() -> bool: return landed.filter(func(r: Dictionary) -> bool: return r["what"] != &"paid").size() >= 3, 25.0),
			"the balloons pop and the trash lands (and the 8 later likes follow)")
	var free: Array = landed.filter(func(r: Dictionary) -> bool: return r["what"] != &"paid")
	var sum: int = 0
	for r: Dictionary in free:
		sum += int(r["pieces"])
	_check(sum == 25 + 150, "exactly 25 pieces for the follow and one per like (landed %d)" % sum)
	_check(await _wait(func() -> bool: return events.call(&"running") == 0, 25.0), "the paid events finish too")
	var cleaned: int = 0
	for r: Dictionary in landed:
		if r["what"] == &"paid":
			cleaned += int(r["pieces"])
	_check(_pieces(field) == before + sum - cleaned, "the sea holds exactly that much more")

	# --- A big wave of likes never boxes the boat in ---------------------------------
	settings.call(&"set_value", &"stream", &"like_pieces", 50)
	landed.clear()
	var boat: Node3D = world.call(&"boat_node")
	var hull: Vector4 = events.call(&"hull_segment")
	var keep: float = events.call(&"keep_out")
	var counts: PackedByteArray = (field.get(&"count") as PackedByteArray).duplicate()
	manager.call(&"push", ChatRules.make_social("like", "tiktok", "Tap", "tap", 110))
	_check(await _wait(func() -> bool: return landed.size() >= 1, 20.0) and landed[0]["pieces"] > 5000, "5,500 pieces from 110 likes at 50 each")
	var close: int = 0
	var after: PackedByteArray = field.get(&"count")
	for i: int in after.size():
		if after[i] > counts[i] and HullShape.distance_to_segment(field.call(&"cell_center", field.call(&"cell_of_index", i)), hull) < keep - 1.5:
			close += 1
	_check(close == 0 and events.get(&"checks") >= 4 and boat != null, "never next to the hull, and every drop was checked")

	# --- Pause and the switches ----------------------------------------------------------
	settings.call(&"set_value", &"stream", &"like_pieces", 1)
	settings.call(&"set_value", &"stream", &"chat_paused", true)
	manager.call(&"push", ChatRules.make_social("like", "tiktok", "Tap", "tap", 30))
	manager.call(&"push", ChatRules.make_social("follow", "tiktok", "Ned", "ned", 1))
	for k: int in 5:
		await process_frame
	_check(social.waiting_likes() == 30 and social.waiting_follows() == 1, "with chat paused they wait")
	settings.call(&"set_value", &"stream", &"like_trash", false)
	_check(social.waiting_likes() == 0 and social.waiting_follows() == 1, "switching likes off drops the waiting ones, not the follows")
	settings.call(&"set_value", &"stream", &"follow_trash", false)
	settings.call(&"set_value", &"stream", &"chat_paused", false)
	manager.call(&"push", ChatRules.make_social("follow", "tiktok", "Zed", "zed", 1))
	manager.call(&"push", ChatRules.make_social("like", "tiktok", "Tap", "tap", 3))
	await process_frame
	await process_frame
	_check(not events.call(&"social_running", &"follow") and social.waiting_likes() == 0, "switched off, nothing falls")

	# --- The menu ---------------------------------------------------------------------------
	var menu: Node = get_first_node_in_group(&"price_menu")
	menu.call(&"open", PackedStringArray(["tiktok"]))
	var follow_row: Object = _row(menu, "follow_pieces")
	var like_row: Object = _row(menu, "like_pieces")
	_check(not follow_row.get(&"check").button_pressed and follow_row.get(&"box").text == "25" and like_row.get(&"box").text == "1", "the menu shows both, switched off")
	follow_row.get(&"check").button_pressed = true
	_check(settings.get(&"follow_trash") == true and social.follows_on, "ticking the box switches it on at once")
	follow_row.get(&"box").text = "60"
	follow_row.get(&"box").text_submitted.emit("60")
	menu.call(&"_on_step", like_row, true)
	_check(settings.get(&"follow_pieces") == 60 and social.follow_pieces == 60 and settings.get(&"like_pieces") == 2, "typing and + set the pieces")
	like_row.get(&"box").text = "9999"
	like_row.get(&"box").text_submitted.emit("9999")
	_check(settings.get(&"like_pieces") == 50 and like_row.get(&"box").text == "50" and settings.get(&"event_prices") == {}, "with a sensible limit, apart from the prices")
	menu.call(&"close")
	for pair: Array in [[&"follow_trash", true], [&"like_trash", true], [&"follow_pieces", 25], [&"like_pieces", 1]]:
		settings.set(pair[0], pair[1])
	main.queue_free()
	await process_frame


func _row(menu: Node, key: String) -> Object:
	for row: Object in menu.get(&"_rows"):
		if row.get(&"key") == key:
			return row
	return null
