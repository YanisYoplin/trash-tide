extends RefCounted
## The permanent shipyard ledger. Navigation and moving models live in Fleet;
## this part can run in a test or the pace calculator without loading a world.

const RULES = preload("res://data/fleet.tres")
const IDS: Array[StringName] = [&"leaky_dinghy", &"fishing_skiff", &"trawler", &"cleanup_barge", &"eco_clipper", &"mothership"]
# Keep these in save order. New orders and fittings go at the end.
enum Ship { DINGHY, SKIFF, TRAWLER, BARGE, CLIPPER, MOTHERSHIP }
enum Order { AUTO, ESCORT, DENSE, STRAYS, NORTH_WEST, NORTH_EAST, SOUTH_WEST, SOUTH_EAST, DOCK }
enum Part { HULL, ENGINE, GEAR, REACH, SPECIAL }
const MAX_CATCH: int = 1 << 60 # Save sanity limit, not a target.

var orders := PackedInt32Array()
var catches := PackedInt64Array()
var revision: int = 0
var _levels := PackedInt32Array()
var _count: int = 0


func _init() -> void:
	orders.resize(IDS.size())
	catches.resize(IDS.size())
	_levels.resize(IDS.size() * Part.size())


func rank(i: int, part: int) -> int:
	if i < 0 or i >= IDS.size() or part < 0 or part >= Part.size():
		return 0
	return _levels[i * Part.size() + part]


func owned(i: int) -> bool:
	return rank(i, Part.HULL) > 0


func count() -> int:
	return _count


func speed(i: int) -> float:
	return RULES.speeds[i] * (1.0 + RULES.speed_step * rank(i, Part.ENGINE))


func rate(i: int) -> float:
	return RULES.rates[i] * (1.0 + RULES.rate_step * rank(i, Part.GEAR))


func radius(i: int) -> float:
	return RULES.radii[i] * (1.0 + RULES.radius_step * rank(i, Part.REACH))


func special(i: int) -> bool:
	return rank(i, Part.SPECIAL) > 0


func speed_factor(i: int, distance: float) -> float:
	if i == Ship.CLIPPER and distance > RULES.sprint_distance and special(i):
		return RULES.special_mult
	return 1.0


func rate_factor(i: int, density: int) -> float:
	if i == Ship.TRAWLER and density >= RULES.dense_limit and special(i):
		return RULES.special_mult
	return 1.0


func radius_factor(i: int, density: int) -> float:
	if not special(i):
		return 1.0
	if i == Ship.MOTHERSHIP or (i == Ship.BARGE and density >= RULES.dense_limit) \
			or ((i == Ship.DINGHY or i == Ship.SKIFF) and density <= RULES.stray_limit):
		return RULES.special_mult
	return 1.0


func _limit(part: int) -> int:
	return 1 if part == Part.HULL or part == Part.SPECIAL else RULES.max_rank


func price(i: int, part: int, pace: float) -> float:
	if i < 0 or i >= IDS.size() or part < 0 or part >= Part.size() or rank(i, part) >= _limit(part):
		return 0.0
	var base: float = RULES.hull_prices[i] * RULES.cost_factors[part]
	# Quote a whole-coin price. A tiny floating point tail on a high rank
	# must never make a player with the exact displayed amount come up short.
	return roundf(Economy.upgrade_cost(base, RULES.cost_growth, rank(i, part)) / maxf(pace, 0.01))


func lock_reason(i: int, part: int, ocean: int, tier: int) -> String:
	if i < 0 or i >= IDS.size() or part < 0 or part >= Part.size():
		return "Unavailable"
	if rank(i, part) >= _limit(part):
		return "Maxed"
	if ocean < RULES.oceans[i]:
		return "Ocean %d" % RULES.oceans[i]
	if tier < RULES.min_tier:
		return "Needs Horizon"
	if part != Part.HULL and not owned(i):
		return "Launch first"
	if part == Part.SPECIAL and catches[i] < RULES.sea_trials[i]:
		return "%s more catches" % Economy.group_digits(RULES.sea_trials[i] - catches[i])
	return ""


## Validate and change the ledger before any money signal can ask for it again.
func purchase(i: int, part: int, ocean: int, tier: int, pace: float, coins: float) -> float:
	if not lock_reason(i, part, ocean, tier).is_empty():
		return 0.0
	var bill: float = price(i, part, pace)
	if not is_finite(coins) or not is_finite(bill) or bill <= 0.0 or coins < bill:
		return 0.0
	_levels[i * Part.size() + part] += 1
	if part == Part.HULL:
		_count += 1
	revision += 1
	return bill


func set_order(i: int, order: int) -> bool:
	if not owned(i) or order < 0 or order >= Order.size() or orders[i] == order:
		return false
	orders[i] = order
	revision += 1
	return true


func credit(i: int, amount: int) -> void:
	if amount > 0 and owned(i):
		catches[i] += mini(amount, MAX_CATCH - catches[i])


## One plain record per commissioned ship. Don't keep shared arrays alive on
## the save worker, or the next purchase could change an in-flight save.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	for i: int in IDS.size():
		if owned(i):
			out[String(IDS[i])] = {"order": orders[i], "catches": catches[i],
				"levels": _levels.slice(i * Part.size(), (i + 1) * Part.size())}
	return out


## Parse a complete candidate before touching the live fleet. Old voyages
## have no fleet section and supply {}, which is a valid empty shipyard.
func restore(data: Dictionary, ocean: int, tier: int) -> bool:
	var next_orders := PackedInt32Array()
	var next_catches := PackedInt64Array()
	var next_levels := PackedInt32Array()
	next_orders.resize(IDS.size())
	next_catches.resize(IDS.size())
	next_levels.resize(_levels.size())
	for key: Variant in data:
		if not key is String or not data[key] is Dictionary:
			return false
		var i: int = IDS.find(StringName(key))
		if i < 0 or ocean < RULES.oceans[i] or tier < RULES.min_tier:
			return false
		var row: Dictionary = data[key]
		if not row.get("order") is int or not row.get("catches") is int or not row.get("levels") is PackedInt32Array:
			return false
		var order: int = row.order
		var taken: int = row.catches
		var levels: PackedInt32Array = row.levels
		if order < 0 or order >= Order.size() or taken < 0 or taken > MAX_CATCH \
				or levels.size() != Part.size() or levels[Part.HULL] != 1:
			return false
		if levels[Part.SPECIAL] > 0 and taken < RULES.sea_trials[i]:
			return false
		for part: int in Part.size():
			if levels[part] < 0 or levels[part] > _limit(part):
				return false
			next_levels[i * Part.size() + part] = levels[part]
		next_orders[i] = order
		next_catches[i] = taken
	_levels = next_levels
	orders = next_orders
	catches = next_catches
	_count = data.size()
	revision += 1
	return true
