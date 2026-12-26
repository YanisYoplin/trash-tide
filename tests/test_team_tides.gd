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


func _run() -> void:
	quit(1)
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		printerr("Run headless with no live chats.")
		return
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
	_check(teams.help.rest > 0 and teams.sabotage.rest > 0 and manager.social.waiting_likes() == 0
			and manager.social.waiting_follows() == 0, "both goals launched without extra balloon drops")
	_check(not hud._tug_bar.visible and not hud._help_label.get_parent_control().visible,
			"starting a bonus event does not show empty totals")
	manager.push(rules.from_tiktok({"event": "follow", "data": {"uniqueId": "Sailor0"}}, 0.0))
	_check(teams.sabotage.points == 0, "no refollow farming")
	manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9000))
	manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9001))
	_check(teams.help.points == 1, "first stream total is not new likes")
	var left: float = teams.help.rest
	settings.chat_paused = true
	manager._process(1.0)
	_check(teams.help.rest == left, "chat pause freezes team cooldown")
	settings.chat_paused = false
	manager.prices.set_price("tiktok", "seagull_squad", 50)
	manager.push(ChatRules.make_event("tiktok", "Kiwi", &"help", 1, "Rose", ""))
	manager._process(0.01)
	_check(manager.too_small == 1 and teams.help.points == 1 + d.gift_points
			and hud._tug_box.visible and hud._receipt.visible and hud._receipt.text.contains("Kiwi"),
			"tiny gift acknowledged before any results without buying an act")
	var peak: int = 0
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
	_check(teams.help.rest == 0.0 and teams.help.points == 1 + d.gift_points,
			"a gift during cooldown keeps its full contribution for the next goal")
	_check(peak <= d.max_running and events.running() == 0 and manager.queue.waiting.is_empty(), "bounded cards and drained queue")
	_check(_team_acts == 2 and _most_helpers == 165 and _shielded > 0 and stats.blocked == 1, "both sides kept credit and shield let the show through")
	_check(hud._tug_bar.visible and not hud._help_label.get_parent_control().visible,
			"quiet mode shows the actual balance without a row of counters")
	_check(stats.helped + stats.dumped == stats.by_platform.get("tiktok", 0)
			and stats.top(&"help", 165).size() == 165, "viewer and platform credits")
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
	settings.set_value(&"stream", &"team_tides", false)
	_check(manager.teams == null and not rules.commands_enabled, "switching off clears meters and leaves commands off")
	# A TikTok gift works by itself, including a streak with no accompanying text.
	var gift := {"uniqueId": "Pear", "giftName": "Rose", "diamondCount": 1, "repeatCount": 3, "repeatEnd": false}
	_check(rules.from_tiktok({"event": "gift", "data": gift}, 0.0).is_empty(), "wait for the end of a streak")
	gift.repeatEnd = true
	manager.push(rules.from_tiktok({"event": "gift", "data": gift}, 0.0))
	_check(manager.queue.waiting.size() == 1 and manager.queue.waiting[0].user == "Pear"
			and manager.queue.waiting[0].shown == "sent 3 Rose" and manager.queue.waiting[0].paid == {"tiktok": 3},
			"gift alone queues one paid event with viewer credit and the full streak")
	print("TikTok simulation: 165 viewers, %d cards peak, %d cleaned, %d added, %d safety checks, %d rescues. %d passed, %d failed." % [
			peak, stats.helped, stats.dumped, events.checks, events.rescues, _checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
