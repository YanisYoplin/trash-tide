extends SceneTree
## Offline only. Burst from 165 simulated viewers through the TikTok parser,
## the real event queue, safety worker, world, receipts and leaderboards.

var _checks: int = 0
var _failed: int = 0
var _team_acts: int = 0
var _most_helpers: int = 0
var _shielded: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _finished(e: Dictionary, pieces: int) -> void:
	if not e.get("team", false):
		return
	_team_acts += 1
	_check(pieces > 0, "team act made a real change")
	if e.kind == "help":
		_most_helpers = maxi(_most_helpers, e.users.size())
		_check(e.tier == 4, "two goals combined into a fleet")
	else:
		_check(e.users.size() == 11 and e.tier == 3, "11 followers sent one meteor shower")
		if e.get("shielded", false):
			_shielded += pieces
		_check(is_equal_approx(e.strength, 0.5 * 0.5 * 1.5), "power, difficulty and shield stack once")


func _test_queue(d: StreamDef) -> void:
	var q := StreamQueue.new(d)
	var goals := TeamTides.new(d)
	var allowed := func(_e: Dictionary) -> bool: return true
	# A goal arriving as the fifth event must not change a gift's banner or credit.
	for amount: int in [1, 1, 1, 5]:
		q.push(ChatRules.make_event("tiktok", "Pear" if amount == 5 else "Kiwi", &"help", amount, "Rose", ""))
	goals.contribute(&"help", "youtube", "Fan", d.team_goal)
	goals.advance(0.0, q)
	_check(q.waiting.size() == 2 and q.merges == 1, "the flood merges gifts but leaves the team act separate")
	var paid: Dictionary = q.next(0.0, allowed)
	_check(not paid.get("team", false) and paid.user == "Pear" and paid.paid == {"tiktok": 8}
			and paid.amount == 8 and paid.tier == 1, "only gifts determine the merged price, tier and headline")
	var board := StreamStats.new()
	board.credit(paid, 80)
	_check(board.top(&"help", 3) == [["Pear", 50, "tiktok"], ["Kiwi", 30, "tiktok"]],
			"team points cannot claim paid leaderboard pieces")
	# Fill the rolling cap, then keep a goal waiting longer than a full rest.
	var sabotage_only := func(e: Dictionary) -> bool: return e.kind == "sabotage"
	for i: int in d.sabotage_per_minute:
		q.push(ChatRules.make_event("tiktok", "Storm", &"sabotage", 1, "gift", ""))
		q.next(0.0, sabotage_only)
	goals.contribute(&"sabotage", "tiktok", "A", d.team_goal)
	goals.advance(0.0, q)
	goals.contribute(&"sabotage", "kick", "B", d.team_goal + 1)
	goals.advance(d.team_rest, q)
	_check(q.next(59.9, sabotage_only).is_empty() and q.waiting.size() == 2 and goals.sabotage.rest == 0.0,
			"both sides have just one pending act and the capped side has not started resting")
	var act: Dictionary = q.next(60.0, sabotage_only)
	_check(act.tier == d.team_tier + 1 and act.user == "B" and act.users.size() == 2
			and act.platforms == 2 and act.paid.is_empty(), "late points upgrade the waiting show with both contributors")
	goals.dispatched(&"sabotage")
	goals.contribute(&"sabotage", "tiktok", "A", d.team_goal)
	goals.advance(d.team_rest - 0.1, q)
	_check(q.waiting.size() == 1 and act.users[0][1] == d.team_goal and goals.sabotage.points == d.team_goal,
			"next goal waits for a full rest without changing the launched show's credit")
	goals.advance(0.2, q)
	_check(q.waiting.size() == 2, "next goal ready after the rest")
	# A small hard limit must still leave room for a paid act on either side.
	var small := d.duplicate() as StreamDef
	small.max_waiting = 2
	q.def = small
	var peak_waiting: int = 0
	for i: int in 20:
		q.push(ChatRules.make_event("tiktok", "Pear", &"help" if i % 2 == 0 else &"sabotage", 1, "Rose", ""))
		goals.advance(0.0, q)
		peak_waiting = maxi(peak_waiting, q.waiting.size())
	_check(peak_waiting <= small.max_waiting and q.waiting.size() == 2
			and q.waiting[0].paid == {"tiktok": 10} and q.waiting[1].paid == {"tiktok": 10},
			"a full queue keeps all gifts separate from team points")
	q.next(120.0, allowed)
	q.next(120.0, allowed)
	goals.advance(0.0, q)
	_check(q.waiting.size() == 2 and q.waiting[0].user == "Fan" and q.waiting[1].user == "A",
			"both displaced goals come back with their original contributors")


func _run() -> void:
	quit(1)
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		printerr("Run headless with no live chats.")
		return
	# The quiet HUD check must not depend on the tester's saved popup setting.
	settings.popups = settings.Popups.BIG_ONLY
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.start_playing()
	var manager: Node = world.stream
	var events: Node = world.chat_events
	var hud: Node = world.stream_hud
	var rules: ChatRules = manager.rules
	var d: StreamDef = manager.def
	var state: Node = root.get_node(^"GameState")
	var field: TrashField = world.field
	var initial: int = field.remaining
	var stats: StreamStats = manager.stats
	events.rng.seed = 165
	events.finished.connect(_finished)
	_check(manager.teams == null and rules.command("tiktok", "a", "A", "!boost", 0.0).is_empty(), "solo defaults unchanged")
	settings.follow_trash = false
	settings.like_trash = false
	settings.event_gap = 2.0
	settings.event_power = 0.5
	settings.dump_power = 1.5
	settings.set_value(&"stream", &"team_tides", true)
	var teams: TeamTides = manager.teams
	hud._process(0.3)
	_check(not hud._tug_box.visible and not hud._board.visible, "enabling team goals leaves the launch HUD clear")
	state.grant_skill(state.skills.def.find(&"chat_shield"))
	_check(rules.command("tiktok", "a", "A", "!whale", 0.0).is_empty(), "team goals do not enable free commands")
	rules.commands_enabled = true
	for text: String in ["!boost", "!storm"]:
		_check(rules.from_tiktok({"event": "chat", "data": {"uniqueId": "Sailor0", "comment": text}}, 0.0).is_empty(),
				"retired commands have no effect even with free commands enabled")
	rules.commands_enabled = false
	manager.simulator.team_room()
	manager._process(0.01)
	_check(manager.received == 17 and manager.too_small == 0, "all 17 gifts accepted without chat commands")
	_check(manager.queue.merges > 0 and events.running() == 1 and manager.queue.waiting.size() <= d.merge_at, "gap and flood limits")
	var likes: int = 165 * 7
	var pending: int = likes + 17 * d.gift_points
	_check(teams.help.rest == 0.0 and teams.sabotage.rest == 0.0 and teams.help.points == pending
			and teams.sabotage.points == 11 * d.follow_points, "queued goals keep building without starting their rest")
	_check(manager.social.likes == likes and manager.social.follows == 11 and manager.social.waiting_likes() == 0
			and manager.social.waiting_follows() == 0, "F2 counts team-only likes and follows without balloon drops")
	_check(not hud._tug_bar.visible and not hud._help_label.get_parent_control().visible,
			"waiting for a bonus event does not show empty totals")
	manager.push(rules.from_tiktok({"event": "follow", "data": {"uniqueId": "Sailor0"}}, 0.0))
	_check(teams.sabotage.points == 11 * d.follow_points and manager.social.follows == 11, "no refollow farming")
	manager.prices.set_price("tiktok", "seagull_squad", 50)
	manager.push(ChatRules.make_event("tiktok", "Kiwi", &"help", 1, "Rose", ""))
	manager._process(0.01)
	_check(manager.too_small == 1 and teams.help.points == pending + d.gift_points
			and hud._tug_box.visible and hud._receipt.visible and hud._receipt.text.contains("Kiwi"),
			"tiny gift acknowledged before any results and added to the pending goal")
	var peak: int = 0
	var saw_launch: bool = false
	for frame: int in 4200:
		for act: RefCounted in events._acts:
			if act.dump != null and act.dump.job != null:
				act.dump.job.join()
		if events._rescue_job != null:
			events._rescue_job.join()
		events._process(1.0 / 60.0)
		manager._process(1.0 / 60.0)
		hud._process(1.0 / 60.0)
		peak = maxi(peak, hud._cards.size())
		if not saw_launch and teams.help.rest > 0.0:
			saw_launch = true
			_check(teams.help.rest == d.team_rest and teams.help.points == 0, "full cooldown begins at dispatch")
			settings.chat_paused = true
			manager._process(1.0)
			_check(teams.help.rest == d.team_rest, "chat pause freezes team cooldown")
			settings.chat_paused = false
			manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9000))
			manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9001))
			_check(teams.help.points == 1 and manager.social.likes == likes + 1, "first stream total is not new likes")
			manager.push(ChatRules.make_event("tiktok", "Kiwi", &"help", 1, "Rose", ""))
	_check(saw_launch and teams.help.rest == 0.0 and teams.help.points == 1 + d.gift_points,
			"a gift during cooldown keeps its full contribution for the next goal")
	_check(peak <= d.max_running and events.running() == 0 and manager.queue.waiting.is_empty(), "bounded cards and drained queue")
	_check(_team_acts == 2 and _most_helpers == 166 and _shielded > 0 and stats.blocked == 1, "both sides kept credit and shield let the show through")
	_check(hud._tug_bar.visible and not hud._help_label.get_parent_control().visible,
			"quiet mode shows the actual balance without a row of counters")
	_check(stats.helped + stats.dumped == stats.by_platform.get("tiktok", 0)
			and stats.top(&"help", 167).size() == 166, "all 165 original viewers plus late giver Kiwi kept credit")
	_check(events.checks > 0 and events.rescues == 0 and initial + stats.dumped - stats.helped == field.remaining,
			"real placement safety and actual piece totals")
	# A small gift doesn't have an opening card. Even if several events
	# finish before it can be shown, it must still get a turn on screen.
	hud._result("First catch")
	hud._on_thanks("Fern", 1)
	for i: int in 5:
		hud._result("Catch %d" % i)
	hud._process(d.alert_seconds)
	_check(hud._receipt.text.contains("Fern"), "event flood cannot evict a small gift")
	hud._on_thanks("Kiwi", 2)
	hud._on_thanks("Pear", 3)
	hud._process(d.alert_seconds)
	_check(hud._receipt.text.begins_with("Catch"), "small gifts leave a turn for results")
	hud._process(d.alert_seconds)
	_check(hud._receipt.text.contains("5 gifts"), "waiting gifts share one counted thank-you")
	_test_queue(d)
	# Feed JSON directly into both offline readers. Never open a socket.
	var bridge := WebSocketAdapter.new(d, rules, "", null, WebSocketAdapter.Format.TIKTOK)
	var fields: ChatRules.JsonMap = WebSocketAdapter.map_for(1, {}, PackedStringArray(), "tiktok")
	var mapped := WebSocketAdapter.new(d, rules, "", fields, WebSocketAdapter.Format.CUSTOM)
	var packet: String = '[{"event":"gift","data":{"uniqueId":"Pear","giftName":"Rose","diamondCount":1,"giftType":1,"repeatCount":2,"repeatEnd":false}},' \
			+ '{"event":"gift","data":{"uniqueId":"Pear","giftName":"Rose","diamondCount":1,"giftType":1,"repeatCount":3,"repeatEnd":true}}]'
	var gifts: Array[Dictionary] = []
	bridge._on_text('{"event":"gift","data":{"uniqueId":"Sky","giftType":2,"diamondCount":5,"repeatEnd":false}}', 0.0, gifts)
	_check(gifts.size() == 1 and gifts[0].amount == 5, "non-streak gifts do not wait for repeatEnd")
	gifts.clear()
	mapped._on_text(packet, 0.0, gifts)
	_check(gifts.size() == 1 and gifts[0].amount == 3, "mapped JSON counts only the final streak total")
	gifts.clear()
	bridge._on_text(packet, 0.0, gifts)
	_check(gifts.size() == 1 and gifts[0].amount == 3, "TikTok JSON counts only the final streak total")
	manager.prices.set_price("tiktok", "seagull_squad", 1)
	var before: int = teams.help.points
	for gift: Dictionary in gifts:
		manager.push(gift)
	_check(teams.help.points == before + d.gift_points, "the whole streak earns one team contribution")
	teams.contribute(&"help", "tiktok", "Fan", d.team_goal)
	teams.advance(0.0, manager.queue)
	_check(manager.queue.waiting.size() == 2, "gift and pending goal wait separately")
	settings.set_value(&"stream", &"team_tides", false)
	_check(manager.teams == null and not rules.commands_enabled, "switching off clears meters and leaves commands off")
	_check(manager.queue.waiting.size() == 1 and manager.queue.waiting[0].paid == {"tiktok": 3},
			"switching off cancels only the pending goal")
	manager.queue.next(manager.clock, func(_e: Dictionary) -> bool: return true)
	gifts.clear()
	bridge._on_text(packet, 0.0, gifts)
	for gift: Dictionary in gifts:
		manager.push(gift)
	_check(manager.queue.waiting.size() == 1 and manager.queue.waiting[0].user == "Pear"
			and manager.queue.waiting[0].shown == "sent 3 Rose" and manager.queue.waiting[0].paid == {"tiktok": 3},
			"gift alone queues one paid event with viewer credit and the full streak")
	print("TikTok simulation: 165 viewers, %d cards peak, %d cleaned, %d added, %d safety checks, %d rescues. %d passed, %d failed." % [
			peak, stats.helped, stats.dumped, events.checks, events.rescues, _checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
