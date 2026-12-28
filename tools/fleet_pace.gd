extends SceneTree
## godot --headless --path . --script res://tools/fleet_pace.gd
## A repeatable spending estimate, NOT a sailing bot or a save. Only the
## shipyard transactions and locks are exact. Compare the assumed duty cycles
## below with pieces/s and coins/min from a whole Horizon run, not a busy bay.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const RULES = FleetLog.RULES
const BASE: BalanceDef = preload("res://data/balance.tres")
const OCEANS: OceanProgressionDef = preload("res://data/ocean_progression.tres")
const SHOP: ShopDef = preload("res://data/shop.tres")
const CHART: SkillTreeDef = preload("res://data/skill_tree.tres")
const LATE: LateGameDef = preload("res://data/late_game.tres")
const PERKS: PerksDef = preload("res://data/perks.tres")
const FIRST_OCEAN: int = 5
const LAST_OCEAN: int = 50 # Stop even if a future lock makes completion impossible.
const SHOP_SECONDS: float = 60.0
const PASS_GAP: int = 10 # Turning, searching, checking the chart; breaks a streak.
# Starting assumptions, not measured play: a short swipe versus staying on a
# bank long enough to build a capped combo. Both spend the same time turning.
const CASUAL_PASS: int = 5
const OPTIMIZED_PASS: int = 20
const SWEEPS_PER_SECOND: int = 10 # SweeperBooms, without loading its World dependencies.

var _progress := Progress.new(SHOP)
var _fleet: FleetLog
var _coins: float
var _piece_pay: float
var _dense_share: float
var _events := PackedStringArray()
var _refits: int
var _finished: String


func _initialize() -> void:
	# Start with the same kit so only the play pattern changes between runs.
	for id: StringName in [&"horizon", &"black_hole_recycler", &"premium_sorting", &"sweeper_booms", &"boom_size"]:
		var item: UpgradeDef = SHOP.find(id)
		_progress.apply(item, item.max_level)
	var chart := SkillTree.new(CHART)
	for stop: SkillNodeDef in CHART.nodes:
		if stop.branch == SkillNodeDef.Branch.RECYCLER:
			chart.buy(stop)
	var adds: Dictionary[StringName, float] = {}
	var multipliers: Dictionary[StringName, float] = {}
	chart.collect_mods(adds, multipliers)
	_progress.set_skill_mods(adds, multipliers)
	_sample_ocean()
	print("Fleet pacing ESTIMATE: Ocean %d, %s tier %d, empty fleet and purse, price pace x%.2f." % [
			FIRST_OCEAN, _progress.boat.display_name, _progress.boat_tier(), BASE.global_pace])
	print("Black Hole, max Premium Sorting and Longer Booms, Recycler chart. No other income, purchases, Mastery, saves or chat.")
	print("One seeded Ocean %d mix: ~%.0f coins/piece before ocean and combo. Fleet at x1 combo; instant settlement." % [FIRST_OCEAN, _piece_pay])
	print("Buy each minute: save for cheapest open commission first; otherwise cheapest unlocked refit or signature. Carry coins and catches.")
	print("Fleet estimate: half a fresh sweep per chunk sailed, thick banks first, isolated strays at Sonar. Not a route or final-piece simulation.")
	print("Goal: commission all %d, finish each refit to rank %d and earn and buy every signature. Times are minutes into that ocean." % [
			RULES.names.size(), RULES.max_rank])
	_run("Casual", CASUAL_PASS)
	_run("Optimized", OPTIMIZED_PASS)
	_run("High-income stress case", OPTIMIZED_PASS, true)
	quit()


## Use a real layout including ducks, caches and regional trash. Hold its mix
## constant so differences between the two runs aren't luck of the draw.
func _sample_ocean() -> void:
	var layout: int = BASE.field_seed
	for _clear: int in range(1, FIRST_OCEAN):
		layout = OCEANS.next_seed(layout)
	var field := TrashField.new()
	field.generate(OCEANS.for_ocean(BASE, FIRST_OCEAN, layout))
	var total: float = 0.0
	var thick: int = 0
	for cell: int in field.count.size():
		var n: int = field.count[cell]
		if n >= RULES.dense_limit:
			thick += n
		for slot: int in n:
			total += field.types[field.slot_type(cell, slot)].value
	_dense_share = float(thick) / float(field.total_trash)
	# Same average bulk bonuses as Recycler._bulk_luck with the Recycler chart.
	var luck: float = 1.0 + (PERKS.grinder_multiplier - 1.0) / float(PERKS.grinder_every)
	luck *= 1.0 + _progress.stat(Progress.BONUS_COIN_CHANCE, 0.0) * (PERKS.bonus_coin_multiplier - 1.0)
	_piece_pay = total / float(field.total_trash) * _progress.recycler.value_multiplier \
			* _progress.stat(Progress.RECYCLER_VALUE, 1.0) * luck


func _run(label: String, working: int, stress: bool = false) -> void:
	_fleet = FleetLog.new()
	_coins = 0.0
	_finished = ""
	var boom: CleanupTool = CleanupTool.create(_progress.tool_of_kind(&"booms"), _progress)
	var peak: float = LATE.boom_rate * boom.size_multiplier()
	var player_rate: float = peak * float(working) / float(working + PASS_GAP)
	# Average the real combo curve over a fresh pass, one sweep at a time.
	var streak := Combo.new(BASE)
	streak.max_multiplier = _progress.stat(Progress.COMBO_MAX, BASE.combo_max)
	var bonus: float = 0.0
	var sweeps: int = working * SWEEPS_PER_SECOND
	for _sweep: int in sweeps:
		bonus += streak.add(peak * LATE.boom_combo_weight / float(SWEEPS_PER_SECOND))
	bonus /= float(sweeps)
	if stress:
		# Deliberately optimistic: compare a captain chaining multiple tools.
		player_rate = 500.0
		bonus = 4.5
		print("\n%s: assume continuous 500 pieces/s, x4.5 with multiple tools." % label)
	else:
		print("\n%s: %ds full booms / %ds searching, ~%.0f player pieces/s, ~x%.1f average boom combo." % [
				label, working, PASS_GAP, player_rate, bonus])
	var spent: float = 0.0
	for ocean: int in range(FIRST_OCEAN, LAST_OCEAN + 1):
		var sea: BalanceDef = OCEANS.for_ocean(BASE, ocean, BASE.field_seed)
		var pay: float = _piece_pay * OCEANS.multiplier(ocean)
		var left: int = sea.total_trash
		var seconds: float = 0.0
		var opening: float = _coins
		var earned: float = 0.0
		var landed: int = 0
		var fraction := PackedFloat64Array()
		fraction.resize(RULES.names.size())
		_events.clear()
		_refits = 0
		_shop(ocean, seconds)
		while left > 0:
			var remaining: float = float(left) / float(sea.total_trash)
			var rates := PackedFloat64Array()
			var combined: float = player_rate
			for i: int in RULES.names.size():
				var rate: float = _ship_rate(i, remaining) if _fleet.owned(i) else 0.0
				rates.append(rate)
				combined += rate
			# Split a single finite pool. A faster fleet shortens the ocean;
			# it doesn't add extra income on top of a full player clear.
			var dt: float = minf(SHOP_SECONDS, float(left) / combined)
			var taken: int = mini(left, roundi(combined * dt))
			var helpers: int = 0
			for i: int in rates.size():
				fraction[i] += rates[i] * dt
				var pieces: int = mini(taken - helpers, floori(fraction[i]))
				fraction[i] -= pieces
				_fleet.credit(i, pieces)
				helpers += pieces
			landed += helpers
			left -= taken
			seconds += dt
			var income: float = pay * (float(helpers) + float(taken - helpers) * bonus)
			earned += income
			_coins += income
			_shop(ocean, seconds)
		var bill: float = opening + earned - _coins
		spent += bill
		print("O%d ~%.0f min | gross ~%s | fleet %.0f%% of catches | spent %s | unspent ~%s | %d ships, +%d refits | %s" % [
				ocean, seconds / 60.0, Economy.format_big(earned), 100.0 * float(landed) / float(sea.total_trash),
				Economy.format_big(roundf(bill)), Economy.format_big(_coins), _fleet.count(), _refits, _next_step(ocean)])
		if not _events.is_empty():
			print("  " + "; ".join(_events))
		if not _finished.is_empty():
			break
	var result: String = "not reached by Ocean %d" % LAST_OCEAN if _finished.is_empty() else _finished
	print("%s goal: %s. Total invested %s; unspent at last clear ~%s." % [
			label, result, Economy.format_big(roundf(spent)), Economy.format_big(_coins)])


## Simple travel + work cycle. Reach means more pieces before moving again;
## engines save travel time. Only an earned, purchased special changes rates.
func _ship_rate(i: int, remaining: float) -> float:
	var sparse: bool = remaining <= LATE.sonar_unlock_share
	var density: int = roundi(float(BASE.total_trash) / float(BASE.grid_size * BASE.grid_size))
	if sparse:
		density = 1
	elif remaining > 1.0 - _dense_share:
		density = RULES.dense_limit
	var reach: float = _fleet.radius(i) * _fleet.radius_factor(i, density)
	var chunk: float = float(BASE.chunk_size) * BASE.cell_size
	var distance: float = chunk * (4.0 if sparse else 1.0)
	var travel: float = maxf(distance - reach * RULES.approach, 0.0) / (_fleet.speed(i) * _fleet.speed_factor(i, distance))
	var load_size: float = 1.0 if sparse else 0.5 * PI * pow(reach / BASE.cell_size, 2.0) * float(density)
	var work: float = load_size / (_fleet.rate(i) * _fleet.rate_factor(i, density))
	return load_size / (travel + RULES.think_seconds + maxf(work, RULES.sweep_seconds))


## Returning the same choice even when it's too expensive is intentional:
## we save for the next hull instead of spending its money on cheap upgrades.
func _target(ocean: int) -> Vector2i:
	var choice := Vector2i(-1, -1)
	var cheapest: float = INF
	for part: int in FleetLog.Part.size():
		for i: int in RULES.names.size():
			if not _fleet.lock_reason(i, part, ocean, _progress.boat_tier()).is_empty():
				continue
			var cost: float = _fleet.price(i, part, BASE.global_pace)
			if cost < cheapest:
				cheapest = cost
				choice = Vector2i(i, part)
		if part == FleetLog.Part.HULL and choice.x >= 0:
			break
	return choice


func _shop(ocean: int, seconds: float) -> void:
	var minute: String = "~%dm" % roundi(seconds / 60.0)
	while true:
		var goal: Vector2i = _target(ocean)
		if goal.x < 0:
			if _finished.is_empty() and _blocked(ocean).is_empty():
				_finished = "Ocean %d at %s" % [ocean, minute]
			return
		var bill: float = _fleet.purchase(goal.x, goal.y, ocean, _progress.boat_tier(), BASE.global_pace, _coins)
		if bill <= 0.0:
			return
		_coins -= bill
		var ship: String = RULES.names[goal.x]
		match goal.y:
			FleetLog.Part.HULL:
				_events.append("%s commission %s (%s)" % [minute, ship, Economy.format_big(bill)])
			FleetLog.Part.SPECIAL:
				_events.append("%s %s signature" % [minute, ship])
			_:
				_refits += 1
				if _refits == 1:
					_events.append("%s first refit this sea: %s %s" % [minute, ship, FleetLog.Part.keys()[goal.y]])


func _next_step(ocean: int) -> String:
	var goal: Vector2i = _target(ocean)
	if goal.x >= 0:
		var gap: float = _fleet.price(goal.x, goal.y, BASE.global_pace) - _coins
		return "need ~%s for %s %s" % [Economy.format_big(gap), RULES.names[goal.x], FleetLog.Part.keys()[goal.y]]
	var reason: String = _blocked(ocean)
	return "complete" if reason.is_empty() else reason


func _blocked(ocean: int) -> String:
	for i: int in RULES.names.size():
		for part: int in FleetLog.Part.size():
			if _fleet.price(i, part, BASE.global_pace) > 0.0:
				return "%s: %s" % [RULES.names[i], _fleet.lock_reason(i, part, ocean, _progress.boat_tier())]
	return ""
