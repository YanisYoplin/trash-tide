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
	state.grant_skill(state.skills.def.find(&"chat_shield"))
	_check(rules.command("tiktok", "a", "A", "!whale", 0.0).is_empty(), "voting does not enable free commands")
	world.stream_panel._open_vote()
	manager.simulator.team_room()
	manager._process(0.01)
	_check(teams.boosts == 110 and teams.storms == 55 and manager.received == 17, "165 ballots and 17 gifts")
	_check(manager.queue.merges > 0 and events.running() == 1 and manager.queue.waiting.size() <= d.merge_at, "gap and flood limits")
	_check(teams.help.rest > 0 and teams.sabotage.rest > 0 and manager.social.waiting_likes() == 0
			and manager.social.waiting_follows() == 0, "both goals launched without extra balloon drops")
	manager.push(rules.from_tiktok({"event": "chat", "data": {"uniqueId": "SAILOR0", "comment": "!boost"}}, 0.0))
	manager.push(rules.from_tiktok({"event": "follow", "data": {"uniqueId": "Sailor0"}}, 0.0))
	_check(teams.boosts == 110 and teams.sabotage.points == 0, "no double votes or refollow farming")
	manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9000))
	manager.push(ChatRules.make_social("like", "youtube", "", "", 0, 9001))
	_check(teams.help.points == 1, "first stream total is not new likes")
	var left: float = teams.vote_left
	settings.chat_paused = true
	manager._process(1.0)
	_check(teams.vote_left == left, "chat pause freezes vote")
	settings.chat_paused = false
	manager.prices.set_price("tiktok", "seagull_squad", 50)
	manager.push(ChatRules.make_event("tiktok", "Kiwi", &"help", 1, "Rose", ""))
	manager._process(0.01)
	_check(manager.too_small == 1 and teams.help.points == 1 + d.gift_points
			and hud._receipt.visible and hud._receipt.text.contains("Kiwi"), "tiny gift acknowledged without buying an act")
	var peak: int = 0
	var checked_winner: bool = false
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
		if not checked_winner and teams.vote_left <= 0.0:
			checked_winner = true
			teams.contribute(&"help", "tiktok", "Kiwi", 3)
			_check(teams.winner == &"help" and teams.help.points == 1 + d.gift_points + 3 * d.challenge_factor,
					"winning side gets a temporary boost")
	_check(checked_winner and teams.winner == &"" and teams.challenge_left == 0.0, "boost expired")
	_check(peak <= d.max_running and events.running() == 0 and manager.queue.waiting.is_empty(), "bounded cards and drained queue")
	_check(_team_acts == 2 and _most_helpers == 165 and _shielded > 0 and stats.blocked == 1, "both sides kept credit and shield let the show through")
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
	teams.open_vote()
	teams.vote("tiktok:one", "!storm")
	teams.vote("twitch:one", "!boost")
	teams.advance(d.vote_seconds, manager.queue)
	_check(teams.winner == &"" and teams.challenge_left == 0.0, "a tied vote stays calm")
	settings.set_value(&"stream", &"team_tides", false)
	_check(manager.teams == null and not rules.votes_enabled, "switching off clears meters and votes")
	print("TikTok simulation: 165 viewers, %d cards peak, %d cleaned, %d added, %d safety checks, %d rescues. %d passed, %d failed." % [
			peak, stats.helped, stats.dumped, events.checks, events.rescues, _checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
