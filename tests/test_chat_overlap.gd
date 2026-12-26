extends SceneTree
## Local simulator only. Run with --headless --script res://tests/test_chat_overlap.gd
## Step the real acts ourselves so the result doesn't depend on monitor FPS.

const STEP: float = 1.0 / 60.0
var _failed: int = 0
var _checks: int = 0
var _world: Node
var _manager: Node
var _events: Node
var _field: TrashField
var _credited: Dictionary[String, int] = {}


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _finish(e: Dictionary, pieces: int) -> void:
	var viewer: String = e.user
	_check(not _credited.has(viewer), "%s credited just once" % viewer)
	_credited[viewer] = pieces


func _step() -> void:
	# Only in this test: finish each worker before the next simulated frame.
	# Otherwise a slow build machine could simulate seconds in a millisecond.
	for act: RefCounted in _events._acts:
		if act.dump != null and act.dump.job != null:
			act.dump.job.join()
	if _events._rescue_job != null:
		_events._rescue_job.join()
	_events._process(STEP)
	_manager._process(STEP)


func _drain() -> void:
	for frame: int in 3000:
		_step()
		if _events.running() == 0 and _manager.queue.waiting.is_empty() \
				and _events._rescue_job == null and _events._rescue_wait < 0.0:
			return
	_check(false, "no stuck acts or waiting requests")


func _run() -> void:
	quit(1) # An interrupted test must not pass or hang.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		printerr("Run this isolated test with --headless and no live chats.")
		return
	_world = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_world.start_playing()
	_manager = _world.stream
	_events = _world.chat_events
	_field = _world.field
	_events.rng.seed = 20261222
	_events.finished.connect(_finish)
	var stats: StreamStats = _manager.stats
	var sim: SimulatorAdapter = _manager.simulator
	var initial: int = _field.remaining
	settings.chat_paused = true
	_world.stream_panel._trio()
	sim.send("Fourth", &"help", 2)
	_manager._process(STEP)
	_check(_events.running() == 0 and _manager.queue.waiting.size() == 4, "pause holds the burst")
	settings.chat_paused = false
	_manager._process(STEP)
	_check(_events.running() == 3 and _manager.queue.waiting.size() == 1, "three start in one frame; fourth waits")
	var acts: Array = _events._acts
	_check(acts[0]._mm != acts[1]._mm and acts[0]._mm.multimesh != acts[1]._mm.multimesh,
			"whales animate independently")
	_step()
	_check(acts[0].name_tag != acts[1].name_tag and acts[0].name_tag.text != acts[1].name_tag.text,
			"whales get separate viewer tags")
	for frame: int in 1200:
		_step()
		if _manager.queue.waiting.is_empty():
			break
	_check(_manager.queue.waiting.is_empty() and _events.running() >= 2 and acts.back().who == "Fourth",
			"a freed slot refills while older acts continue")
	_drain()
	_check(_credited.size() == 4 and stats.help_events == 3 and stats.sabotage_events == 1,
			"all four finish with viewer credit")
	_check(stats.helped == _field.removed and stats.dumped == _field.total_trash - initial,
			"chat totals match actual pieces taken and landed")
	_check(_credited["SeaPickle"] > 0 and _credited["TideTurner"] > 0, "both whales clean trash")
	# Simultaneous identical dumps must check one another's unlanded pieces.
	var before: int = _field.total_trash
	var checked: int = _events.checks
	for i: int in 3:
		sim.send("Truck%d" % i, &"sabotage", 2)
	_manager._process(STEP)
	_check(_events.running() == 3 and acts[0]._truck != acts[1]._truck and acts[1]._truck != acts[2]._truck,
			"three duplicate sabotage props are independent")
	_step()
	_check(acts[0].dump.job != null and acts[1].dump.job == null, "only safety decisions take turns")
	_step()
	if acts[1].dump.job == null:
		_step()
	var first: RefCounted = acts[0].dump
	var second: RefCounted = acts[1].dump
	_check(first.ready and first.cells.size() > 0 and second.job != null and
			second.job.counts[first.cells[0]] > _field.count[first.cells[0]] and _field.total_trash == before,
			"second safety map includes first dump before landing, without changing the sea")
	_drain()
	_check(_events.checks >= checked + 4 and _events._falling.is_empty(), "all plans and rescue checked; nothing left airborne")
	_check(_field.total_trash - before == _credited["Truck0"] + _credited["Truck1"] + _credited["Truck2"],
			"simultaneous falling trash credited to the correct trucks")
	var state: Node = root.get_node(^"GameState")
	state.grant_skill(state.skills.def.find(&"chat_shield"))
	sim.send("Shielded", &"sabotage", 1)
	sim.send("Wave1", &"help", 5)
	sim.send("Wave2", &"help", 5)
	sim.send("Plane", &"sabotage", 1)
	_manager._process(STEP)
	_check(stats.blocked == 1 and not _manager.shield_ready() and _events.running() == 3
			and _manager.queue.waiting.size() == 1 and acts[0].quota == roundi(acts[0].def.pieces * _manager.def.shield_share),
			"one charge softens one real act, without bypassing the slot limit")
	_check(_world.stream_hud._cards.size() == 3 and _world.stream_hud._cards[0].shielded,
			"shield alert and viewer stay visible alongside both waves")
	_check(acts[1]._dir != acts[2]._dir, "two simultaneous waves choose different lanes")
	_drain()
	_check(_credited.get("Shielded", 0) > 0 and _credited.size() == 11 and _credited["Wave1"] > 0 and _credited["Wave2"] > 0,
			"both waves and the softened plane earn real credit")
	# Exercise all ten kinds in triples, including the multi-part models. Fast
	# forward between batches to let the rolling sabotage limit expire.
	_manager._shield_wait = INF # Don't soften any member of the test triples.
	for kind: StringName in [&"help", &"sabotage"]:
		for tier: int in range(1, 6):
			_manager.clock += 61.0
			var prior: int = _credited.size()
			for copy: int in 3:
				sim.send("%s%d_%d" % [kind, tier, copy], kind, tier)
			_manager._process(STEP)
			_check(acts.size() == 3 and acts[0].copy_index == 0 and acts[1].copy_index == 1 and acts[2].copy_index == 2,
					"%s tier %d: three independent copies" % [kind, tier])
			if kind == &"sabotage" and tier == 5:
				_check(acts[0]._mat != acts[1]._mat and acts[1]._mat != acts[2]._mat,
						"each Trashnado animates its own funnel material")
			_drain()
			_check(_credited.size() == prior + 3, "%s tier %d: all three finish" % [kind, tier])
	# Even a single batch from a bridge should fill all slots before merging.
	for i: int in 8:
		sim.send("Burst%d" % i, &"help", 1)
	_manager._process(STEP)
	var waiting: Array = _manager.queue.waiting
	_check(acts.size() == 3 and acts[0].who == "Burst0" and acts[2].who == "Burst2"
			and waiting.size() == 1 and waiting[0].users.size() == 5, "only the five waiting requests merge")
	_drain()
	_check(initial + stats.dumped - stats.helped == _field.remaining, "final ocean balance matches all results")
	print("Chat overlap: %d passed, %d failed. Cleaned %d, dumped %d, shield hits %d, safety checks %d." % [
			_checks - _failed, _failed, stats.helped, stats.dumped, stats.blocked, _events.checks])
	quit(1 if _failed > 0 else 0)
