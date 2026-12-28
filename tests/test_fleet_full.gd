extends SceneTree
## A working minute at the largest map size. Advance just the Fleet and let
## the Recycler hold everything, so we can count before any payout arrives.
const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const RULES = FleetLog.RULES
const TICKS: int = 60 * 60


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	quit(1)
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").get(&"persist"):
		return
	var game: Node = root.get_node(^"GameState")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	game.reset_progress(world.balance, world.shop, world.skill_tree, world.milestones_def)
	game.ocean_number = RULES.oceans[-1]
	game.grant(world.shop.find(&"horizon"), 1)
	game.grant(world.shop.find(&"black_hole_recycler"), 1)
	world.fresh_ocean = true
	root.add_child(world)
	world.start_playing(false)
	var book: FleetLog = game.fleet
	var fleet: Node = world.fleet
	var sea: TrashField = world.field
	var before: int = sea.remaining
	for i: int in FleetLog.IDS.size():
		for part: int in FleetLog.Part.size():
			if part == FleetLog.Part.SPECIAL:
				book.credit(i, RULES.sea_trials[i])
			for level: int in RULES.max_rank:
				if book.purchase(i, part, game.ocean_number, game.progress.boat_tier(), game.pace, 1e12) == 0.0:
					break
		if not book.special(i):
			printerr("FAIL: ship %d did not finish outfitting" % i)
			return
	var start: int = Time.get_ticks_usec()
	var peak: int = 0
	for frame: int in TICKS:
		var old: int = sea.remaining
		fleet.call(&"_physics_process", 1.0 / 60.0)
		peak = maxi(peak, old - sea.remaining)
		sea.clear_dirty()
	var usec: int = Time.get_ticks_usec() - start
	var actual: int = before - sea.remaining
	var total: int = 0
	print("Full fleet: %d pieces in 60s, %s by ship, peak %d/tick, %.3f ms/tick (including setup)." % [
			actual, fleet.landed, peak, float(usec) / (TICKS * 1000.0)])
	for i: int in FleetLog.IDS.size():
		total += fleet.landed[i]
		if fleet.landed[i] <= 0 or book.catches[i] != RULES.sea_trials[i] + fleet.landed[i]:
			printerr("FAIL: missing work or credit on ship %d" % i)
			return
	if peak > RULES.take_budget or total != actual or game.pieces_collected != actual \
			or world.recycler.bulk_pieces != actual or game.combo.is_active() or game.coins > 0.0:
		printerr("FAIL: budget, credit or payment mismatch")
		return
	if _last_thousand(sea, fleet):
		quit(0)


## Spread single items over the whole map, including its four extreme corners.
## No captain, Sonar, cheats or manual re-targeting once the patrol begins.
func _last_thousand(sea: TrashField, fleet: Node) -> bool:
	var last := PackedInt32Array()
	last.resize(sea.count.size())
	for corner: int in [0, sea.size - 1, last.size() - sea.size, last.size() - 1]:
		last[corner] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 14001
	var pieces: int = 4
	while pieces < 1000:
		var i: int = rng.randi_range(0, last.size() - 1)
		if last[i] == 0:
			last[i] = 1
			pieces += 1
	if not sea.restore({"alive": last}) or sea.remaining != pieces:
		return false
	for tick: int in TICKS * 10:
		fleet.call(&"_physics_process", 1.0 / 60.0)
		sea.clear_dirty()
		if sea.remaining == 0:
			print("Last 1,000 scattered pieces: %.1f simulated seconds, all six on Auto." % [float(tick + 1) / 60.0])
			return true
	printerr("FAIL: Auto left %d pieces after ten simulated minutes" % sea.remaining)
	return false
