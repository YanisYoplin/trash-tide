extends SceneTree
## Exhaust the shipyard on exact change, independently of the shop and saves.
const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const RULES = FleetLog.RULES
const Part = FleetLog.Part
const Ship = FleetLog.Ship
var _checks: int = 0
var _failed: int = 0


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _initialize() -> void:
	quit(1)
	var book := FleetLog.new()
	var tier: int = RULES.min_tier
	var ocean: int = RULES.oceans[-1]
	var total: float = 0.0
	_check(book.snapshot().is_empty() and not book.set_order(0, 1), "empty shipyard")
	_check(book.purchase(-1, 0, ocean, tier, 1.0, 1e12) == 0.0 and book.purchase(0, Part.size(), ocean, tier, 1.0, 1e12) == 0.0, "bad indices")
	for i: int in FleetLog.IDS.size():
		var launch: float = RULES.hull_prices[i]
		var first: int = RULES.oceans[i]
		_check(book.price(i, Part.HULL, 1.0) == launch and book.price(i, Part.HULL, 2.0) == launch * 0.5, "starting price and pace")
		_check(book.purchase(i, Part.HULL, first - 1, tier, 1.0, launch) == 0.0, "too early")
		_check(book.purchase(i, Part.HULL, first, tier - 1, 1.0, launch) == 0.0, "no Horizon")
		_check(book.purchase(i, Part.HULL, first, tier, 1.0, INF) == 0.0, "no infinite purse")
		_check(book.purchase(i, Part.ENGINE, first, tier, 1.0, launch) == 0.0, "no fitting without hull")
		book.credit(i, RULES.sea_trials[i])
		_check(book.catches[i] == 0, "can't train an unowned ship")
		for part: int in Part.size():
			if part == Part.SPECIAL:
				book.credit(i, RULES.sea_trials[i] - 1)
				_check(book.purchase(i, part, first, tier, 1.0, launch) == 0.0, "no skipping trials")
				book.credit(i, 1)
			var cap: int = 1 if part in [Part.HULL, Part.SPECIAL] else RULES.max_rank
			var last: float = 0.0
			for level: int in cap:
				var cost: float = book.price(i, part, 1.0)
				_check(cost > last and roundf(cost) == cost, "whole, rising prices")
				_check(book.purchase(i, part, first, tier, 1.0, cost - 0.01) == 0.0, "short a cent")
				_check(book.purchase(i, part, first, tier, 1.0, cost) == cost and book.rank(i, part) == level + 1, "exact change")
				last = cost
				total += cost
			_check(book.price(i, part, 1.0) == 0.0 and book.purchase(i, part, ocean, tier, 1.0, 1e12) == 0.0, "cap")
		_check(book.count() == i + 1 and book.speed(i) > RULES.speeds[i] and book.rate(i) > RULES.rates[i] and book.radius(i) > RULES.radii[i], "all stats improved")
		_check(not book.set_order(i, -1) and not book.set_order(i, FleetLog.Order.size()), "reject invalid orders")
		for order: int in range(1, FleetLog.Order.size()):
			_check(book.set_order(i, order) and not book.set_order(i, order), "switch orders once")
		_check(book.set_order(i, FleetLog.Order.AUTO), "recall")
	_check(book.speed_factor(Ship.CLIPPER, RULES.sprint_distance + 1.0) > 1.0 and book.speed_factor(Ship.CLIPPER, 0.0) == 1.0, "long runs")
	_check(book.rate_factor(Ship.TRAWLER, RULES.dense_limit) > 1.0 and book.rate_factor(Ship.TRAWLER, 1) == 1.0, "thick hauls")
	for i: int in [Ship.DINGHY, Ship.SKIFF, Ship.BARGE, Ship.MOTHERSHIP]:
		_check((book.radius_factor(i, 1) > 1.0) == (i != Ship.BARGE), "sparse reach")
		_check((book.radius_factor(i, RULES.dense_limit) > 1.0) == (i in [Ship.BARGE, Ship.MOTHERSHIP]), "dense reach")
	var old: Dictionary = book.snapshot()
	_check(not book.restore(old, ocean - 1, tier) and book.snapshot() == old, "failed restore is atomic")
	_check(book.restore({}, 1, 1) and book.count() == 0 and book.restore(old, ocean, tier) and book.snapshot() == old, "round trip")
	print("Fleet ledger: %d checks, %d failed. All commissions, fittings and signatures: %.0f coins." % [_checks, _failed, total])
	quit(1 if _failed > 0 else 0)
