class_name OfflineIncome
extends RefCounted
## Night Shift (spec 19). Estimate steady work from the equipment in the save,
## NOT from a momentary coin counter. It's a wage: no actual pieces change hands,
## and nothing advances the ocean, the Recycler queue, milestones or combos.

const RULES: OfflineIncomeDef = preload("res://data/offline_income.tres")
const SUMMARY: GDScript = preload("res://scripts/ui/OfflineSummary.gd")
const SECONDS_PER_HOUR: float = 3600.0


## Called on the main thread before the save goes to the compression worker.
static func snapshot(world: World) -> Dictionary:
	var rate: float = _rate(world)
	return {"coins_per_second": rate} if is_finite(rate) and rate > 0.0 else {}


## SaveSystem supplies elapsed wall time once it has restored progress and the
## field. Never trust an old (or edited) save to set a higher rate than today's
## equipment supports. Consume the receipt before emitting any money signals.
static func resume(world: World, data: Dictionary, seconds_away: float) -> void:
	if not is_finite(seconds_away) or seconds_away <= 0.0:
		return
	var saved: Variant = data.get("coins_per_second")
	if not (saved is float or saved is int) or not is_finite(float(saved)) or float(saved) <= 0.0:
		return
	var paid_seconds: float = minf(seconds_away, RULES.max_hours * SECONDS_PER_HOUR)
	var amount: float = floorf(paid_seconds * minf(float(saved), _rate(world)))
	if not is_finite(amount) or amount <= 0.0:
		return
	data.erase("coins_per_second")
	GameState.add_coins(amount)
	if world.hud != null:
		var capped: bool = seconds_away > paid_seconds
		world.hud.add_top_center(SUMMARY.new(amount, paid_seconds, capped, RULES.summary_seconds))


static func _rate(world: World) -> float:
	var p: Progress = GameState.progress
	if p == null or world.field == null or world.field.remaining <= 0:
		return 0.0
	# Only the Night Shift stop currently supplies this stat. Without it even
	# the biggest automated ship earns nothing while the game is closed.
	var share: float = clampf(p.stat(&"offline_rate", 0.0), 0.0, 1.0)
	if share <= 0.0:
		return 0.0
	var intake: float = _automated_intake(p, world.late_game, world.perks_def)
	# Searching takes longer on an almost clean sea. Read just two counters,
	# never scan the grid or simulate hours of work during a save or load.
	var left: float = float(world.field.remaining) / float(maxi(world.field.total_trash, 1))
	intake *= RULES.collection_share * clampf(left, 0.0, 1.0)
	var capacity: float = p.recycler.process_speed * p.stat(Progress.RECYCLER_SPEED, 1.0)
	var value: float = p.recycler.value_multiplier * p.stat(Progress.RECYCLER_VALUE, 1.0)
	return minf(intake, capacity) * _ordinary_value(world.field.types) * value * GameState.ocean_multiplier() * share


## No jackpot ducks, cache bonuses, lucky rolls, crits or combo multiplier.
static func _ordinary_value(types: Array[TrashType]) -> float:
	var total: float = 0.0
	var weight: float = 0.0
	for piece: TrashType in types:
		if not piece.is_jackpot and piece.rarity_weight > 0.0:
			total += piece.value * piece.rarity_weight
			weight += piece.rarity_weight
	return total / weight if weight > 0.0 else 0.0


## Pieces per second over full cycles, not the size of a single big catch.
## The conveyor doesn't make new catches. Hand tools, chat and aimed shots
## don't work unattended, even if they deposit automatically.
static func _automated_intake(p: Progress, late: LateGameDef, perks: PerksDef) -> float:
	var intake: float = CrewDef.estimated_intake(p, perks)
	var seeker: bool = p.stat(Progress.AUTOPILOT, 0.0) >= 2.0 # Trash Seeker, not Cruise Control
	if seeker and p.perk(Progress.PERK_STICKY):
		intake += 1.0 / perks.sticky_seconds
	for tool: ToolDef in p.owned_tools:
		if p.boat_tier() < tool.min_boat_tier:
			continue
		match tool.kind:
			&"drones":
				var drones: int = clampi(roundi(p.stat(Progress.DRONE_COUNT, float(late.drone_count))), 0, late.max_drones)
				var speed: float = late.drone_speed * p.stat(Progress.DRONE_SPEED, 1.0)
				var trip: float = 2.0 * tool.reach * RULES.drone_trip_share / speed
				trip += late.drone_dip_seconds + (late.drone_drop_seconds + RULES.drone_pad_seconds) * p.stat(&"drone_dispatch", 1.0)
				intake += drones * CleanupTool.create(tool, p).max_pieces() / trip
			&"crane":
				if p.perk(Progress.PERK_AUTOCRANE):
					var cranes: int = mini(1 + int(p.stat(Progress.EXTRA_CRANES, 0.0)), p.boat.crane_mounts.size())
					# The swing counts toward the interval. Extra arms leave one at a time.
					var cycle: float = maxf(perks.autocrane_seconds, tool.strike_time + tool.recover_time)
					cycle += maxi(cranes - 1, 0) * perks.autocrane_stagger
					intake += cranes * CleanupTool.create(tool, p).max_pieces() / cycle
			&"charges":
				var racks: int = mini(1 + int(p.stat(Progress.CHARGE_RACKS, 0.0)), p.boat.charge_mounts.size())
				var reload_time: float = late.charge_reload * p.stat(Progress.CHARGE_RELOAD, 1.0)
				# Every mount has a matching rack on the opposite rail.
				intake += 2.0 * racks * CleanupTool.create(tool, p).max_pieces() / reload_time
			&"wake_net":
				if seeker:
					intake += float(tool.pieces_per_action) * p.stat(&"wake_rate", 1.0)
			&"booms":
				if seeker and p.boat.has_boom_mounts:
					intake += late.boom_rate * CleanupTool.create(tool, p).size_multiplier()
	return intake
