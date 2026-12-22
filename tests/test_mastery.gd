extends SceneTree
## godot --headless --path . --script res://tests/test_mastery.gd
## Uses the real chart, buttons and GameState, but never touches a save file.

const RULES: MasteryDef = CaptainMastery.RULES

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").get(&"persist"):
		quit(1)
		return
	var chart := load("res://data/skill_tree.tres") as SkillTreeDef
	_test_ranks(chart)
	_test_save()
	await _test_screen(chart)
	print("Captain's Mastery: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_ranks(chart: SkillTreeDef) -> void:
	var skills := SkillTree.new(chart)
	var mastery := CaptainMastery.new()
	var first: int = RULES.first_cost
	var eligible: int = 0
	for stop: SkillNodeDef in chart.nodes:
		if stop.kind == SkillNodeDef.Kind.ROOT or stop.branch == SkillNodeDef.Branch.STREAMER:
			continue
		eligible += 1
		if eligible == RULES.stops_needed:
			_check(mastery.buy(&"sweep", skills, first) == 0, "one stop short, Captain doesn't count")
		if eligible <= RULES.stops_needed:
			skills.buy(stop)
	_check(RULES.stops_needed <= eligible and mastery.unlocked(skills), "unlocks without Streamer stops")
	_check(mastery.buy(&"bogus", skills, first) == 0 and mastery.buy(&"sweep", skills, first - 1) == 0
			and mastery.total_rank() == 0, "unknown and unaffordable choices are no-ops")
	var adds: Dictionary[StringName, float] = {}
	var mul: Dictionary[StringName, float] = {}
	skills.collect_mods(adds, mul)
	var original_adds: Dictionary = adds.duplicate()
	var original_mul: Dictionary = mul.duplicate()
	mastery.apply(adds, mul)
	_check(adds == original_adds and mul == original_mul, "no passive change for earlier voyages")
	for track: MasteryTrackDef in RULES.tracks:
		var id: StringName = track.id
		_check(mastery.buy(id, skills, first) == first and mastery.rank(id) == 1, "%s starts at the same price" % id)
		var price: int = first + RULES.cost_step
		_check(mastery.buy(id, skills, price) == price and mastery.rank(id) == 2, "%s repeat price" % id)
		var gain: float = absf(RULES.bonus(track, 1))
		var second: float = absf(RULES.bonus(track, 2))
		_check(second > gain and second < gain * 2.0, "%s diminishing returns" % id)
		var extreme: float = RULES.bonus(track, CaptainMastery.MAX_SAFE_RANK)
		_check(absf(extreme) < absf(track.bonus_limit) and extreme > -1.0, "%s stays bounded" % id)
	mastery.apply(adds, mul)
	_check(adds == original_adds and skills.owned_count() == RULES.stops_needed, "flat bonuses and stops untouched")
	for track: MasteryTrackDef in RULES.tracks:
		var before: float = original_mul.get(track.stat, 1.0)
		_check(is_equal_approx(mul[track.stat], before * (1.0 + RULES.bonus(track, 2))),
				"%s stacks with the chart" % track.id)
	_check(mul[Progress.CHARGE_RELOAD] < 1.0 and mul[Progress.DRONE_SPEED] > 1.0, "less reload time, faster drones")


func _test_save() -> void:
	var m := CaptainMastery.new()
	_check(m.restore({"sweep": 5, "charges": 9}), "valid ranks")
	var saved: Dictionary = m.snapshot()
	m.reset()
	_check(m.total_rank() == 0 and saved.size() == 2, "detached snapshot")
	_check(m.restore(bytes_to_var(var_to_bytes(saved))) and m.rank(&"sweep") == 5 and m.total_rank() == 14,
			"native voyage serialization round trip")
	for bad: Dictionary in [{"missing": 1}, {1: 2}, {"sweep": 1.2}, {"sweep": "2"}, {"charges": true},
			{"sweep": 10, "drones": -1}, {"drones": CaptainMastery.MAX_SAFE_RANK + 1}]:
		_check(not m.restore(bad) and m.snapshot() == saved, "refuse bad ranks without partial changes: %s" % bad)
	_check(m.restore({}) and m.total_rank() == 0, "old save defaults to no ranks")


func _test_screen(chart: SkillTreeDef) -> void:
	var state: Node = root.get_node(^"GameState")
	var balance := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var awards := load("res://data/milestones.tres") as MilestonesDef
	state.reset_progress(balance, shop, chart, awards)
	var screen: Node = load("res://scripts/ui/SkillTreeScreen.gd").new()
	root.add_child(screen)
	screen.setup(chart, load("res://data/perks.tres"))
	screen.open()
	var toggle := screen.find_child("MasteryToggle", true, false) as Button
	var buy := screen.find_child("streak", true, false) as Button
	toggle.pressed.emit()
	await process_frame
	_check(buy.is_visible_in_tree() and buy.disabled, "locked preview on the real Sea Chart")
	screen.close()
	for stop: SkillNodeDef in chart.nodes:
		if stop.branch != SkillNodeDef.Branch.STREAMER:
			state.grant_skill(stop)
	var points: int = RULES.first_cost
	state.add_eco_points(points)
	var window: float = state.combo.window
	screen.open()
	_check(not buy.is_visible_in_tree(), "chart reopens on the map")
	toggle.pressed.emit()
	_check(not buy.disabled, "exact price enables the button")
	buy.pressed.emit()
	var m: CaptainMastery = state.mastery
	_check(m.rank(&"streak") == 1 and state.eco_points == 0 and state.lifetime_eco_points == points
			and buy.disabled and state.combo.window > window, "one debit, live effect and updated card")
	_check(not state.buy_mastery(&"streak") and m.total_rank() == 1, "no overdraft on a second click")
	state.add_eco_points(m.cost(&"streak"))
	_check(not buy.disabled, "new Eco Points refresh the open page")
	buy.pressed.emit()
	var after: float = state.combo.window
	_check(m.rank(&"streak") == 2 and is_equal_approx(after, window * (1.0 + RULES.bonus(RULES.find(&"streak"), 2))),
			"repeat rank recalculates rather than double applying")
	toggle.pressed.emit()
	_check(not buy.is_visible_in_tree() and screen.is_open(), "back to map without closing")
	_check(toggle.text.contains("Rank 2"), "map reflects total mastery without adding a chart stop")
	screen.close()
	screen.queue_free()
	await process_frame
	state.set_percent(100.0)
	_check(state.start_new_ocean() and state.mastery.rank(&"streak") == 2 and state.combo.window == after,
			"New Ocean+ carries ranks and effects")
	state.reset_progress(balance, shop, chart, awards)
	_check(state.mastery.total_rank() == 0 and state.combo.window == balance.combo_window, "new game clears mastery")
