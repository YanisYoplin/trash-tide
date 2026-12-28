extends Node
## GameState: which screen the game is on, plus the player's progress numbers.
##
## The flow (spec section 5):
##   BOOT -> TITLE -> PLAYING <-> (SHOP | SKILL_TREE | SETTINGS | PAUSED)
##        -> WIN_SEQUENCE -> POST_GAME
## Coins and the hold arrived in Phase 1; the shop, tools and combos in
## Phase 3 (`progress`, `combo`); Eco Points, the skill tree and the %
## milestones in Phase 4 (`skills`, `milestones`). New Ocean+ keeps the
## captain's belongings and records but starts a fresh map and milestones.

const OCEANS: OceanProgressionDef = preload("res://data/ocean_progression.tres")

## CINEMATIC = a short show (the NEW BOAT! orbit) that takes over the camera.
enum State { BOOT, TITLE, PLAYING, SHOP, SKILL_TREE, SETTINGS, PAUSED, WIN_SEQUENCE, POST_GAME, CINEMATIC }

var state: State = State.BOOT
## Seconds spent actually playing (paused time doesn't count).
var play_time_seconds: float = 0.0

## The first ocean is number 1. These starting counters let the summary
## show just this voyage without losing any of the captain's lifetime stats.
var ocean_number: int = 1:
	set(number):
		ocean_number = number
		# New Ocean+ and Continue both update the shop's refit requirements.
		if progress != null:
			progress.ocean_number = number
var ocean_seed: int = 0
## Phase 9 saves used larger seas on the second and third voyages.
var ocean_grid_size: int = 0
## The ending has been seen; free sailing can reopen the logbook.
var won: bool = false
var oceans_cleaned: int:
	get:
		return ocean_number - 1 + int(won)
var ocean_time_seconds: float = 0.0
var ocean_start_pieces: int = 0
var ocean_start_coins: float = 0.0
var golden_ducks: int = 0
var best_combo: float = 1.0:
	get:
		return maxf(best_combo, combo.best) if combo != null else best_combo

## Money to spend in the shop (Phase 3).
var coins: float = 0.0
## Every coin ever earned (for stats and the end screen).
var lifetime_coins: float = 0.0
## Pieces pulled out of the sea / pieces turned into coins.
var pieces_collected: int = 0
var pieces_recycled: int = 0

## The hold: trash type index of every piece on deck, oldest first.
var hold := PackedInt32Array()
## How many pieces the hold carries.
var hold_capacity: int = 1

## Everything you've bought: tools, hotbar, boat, upgrade levels (Phase 3).
var progress: Progress
## The combo meter (Phase 3).
var combo: Combo
## The game's global pace (balance.tres): 2 = everything costs half.
var pace: float = 1.0
## How much of the ocean is cleaned, 0..100 (World keeps it up to date).
var percent_cleaned: float = 0.0
## When (play-time seconds) each pacing milestone happened: upgrade ids the
## first time you buy them, plus "first_sail". The F1 overlay compares these
## with the targets in data/pace.tres.
var milestone_times: Dictionary[StringName, float] = {}
## Starting hold size (before upgrades).
var _base_hold: int = 1

## Eco Points: the skill tree's currency (from % milestones and golden ducks).
var eco_points: int = 0
var lifetime_eco_points: int = 0
## The sea-chart skill tree: which stops you own (Phase 4).
var skills: SkillTree
var mastery := CaptainMastery.new()
const FleetLog = preload("res://scripts/systems/FleetLog.gd")
var fleet := FleetLog.new()
## Which % milestones you've passed (Phase 4).
var milestones: Milestones
## Parts of the game that later phases switch on (&"saves", &"streamer").
## Skill stops that need them stay closed until then.
var features: Dictionary[StringName, bool] = {}
## Tutorial tips the player no longer needs ("sea_chart" = has opened the
## Sea Chart). Their nudges stop showing once a tip is here. Saved in Phase 9.
var tips_seen: Dictionary[StringName, bool] = {}
var _skill_add: Dictionary[StringName, float] = {}
var _skill_mul: Dictionary[StringName, float] = {}
var _new_milestones := PackedInt32Array()
var _combo_window: float = 3.0
var _combo_max: float = 3.0


func _ready() -> void:
	EventBus.jackpot_found.connect(_on_jackpot_found)


func set_state(next: State) -> void:
	if next == state:
		return
	var previous: State = state
	state = next
	EventBus.game_state_changed.emit(previous, next)


func is_playing() -> bool:
	return state == State.PLAYING


## Browsing prices leaves the crew in charge. Manual actions still require is_playing().
func simulation_running() -> bool:
	return state == State.PLAYING or state == State.SHOP


func _process(delta: float) -> void:
	if simulation_running():
		play_time_seconds += delta
		if not ocean_complete():
			ocean_time_seconds += delta
	if combo != null and combo.is_active():
		var best: float = combo.multiplier()
		if combo.tick(delta):
			EventBus.combo_ended.emit(best)


## Starts a fresh run (called when the world is built). `shop` = what's for
## sale, `tree` = the skill tree, `milestone_def` = the % milestones (null =
## empty ones, for tests).
func reset_progress(balance: BalanceDef, shop: ShopDef = null, tree: SkillTreeDef = null,
		milestone_def: MilestonesDef = null) -> void:
	voyage_field = null
	ocean_number = 1
	won = false
	ocean_grid_size = 0
	ocean_seed = balance.field_seed
	ocean_time_seconds = 0.0
	ocean_start_pieces = 0
	ocean_start_coins = 0.0
	golden_ducks = 0
	best_combo = 1.0
	tips_seen.clear()
	progress = Progress.new(shop if shop != null else ShopDef.new())
	combo = Combo.new(balance)
	_combo_window = balance.combo_window
	_combo_max = balance.combo_max
	skills = SkillTree.new(tree)
	mastery.reset()
	fleet = FleetLog.new()
	milestones = Milestones.new(milestone_def)
	eco_points = 0
	lifetime_eco_points = 0
	_apply_skills()
	pace = balance.global_pace
	percent_cleaned = 0.0
	_base_hold = maxi(balance.starting_hold_capacity, 1)
	play_time_seconds = 0.0
	coins = 0.0
	lifetime_coins = 0.0
	pieces_collected = 0
	pieces_recycled = 0
	hold.clear()
	milestone_times.clear()
	hold_capacity = _hold_from_upgrades()
	EventBus.coins_changed.emit(coins, 0.0)
	EventBus.eco_points_changed.emit(eco_points, 0)
	EventBus.hold_changed.emit(hold.size(), hold_capacity)


# --- New Ocean+ (spec section 18) --------------------------------------------

func ocean_multiplier() -> float:
	return OCEANS.multiplier(ocean_number)


func next_ocean_multiplier() -> float:
	return OCEANS.multiplier(ocean_number + 1)


## Shared by the map generator and the save reader when checking a grid's size.
func ocean_balance(base: BalanceDef, number: int, layout_seed: int, grid_override: int = 0) -> BalanceDef:
	return OCEANS.for_ocean(base, number, layout_seed, grid_override)


## Imported voyages can already be ahead of the usual growth schedule.
## The preview and the next save must agree, and a 512-cell sea never shrinks.
func next_grid_override() -> int:
	if ocean_grid_size == 0:
		return 0
	return mini(ocean_grid_size + OCEANS.cells_per_clear, OCEANS.max_side)


## Previewing the dance in F3 isn't a win. The final milestone has to be
## earned, and the ocean must really be empty (not just rounded to 100%).
func ocean_complete() -> bool:
	return percent_cleaned >= 100.0 and milestones != null and milestones.count() > 0 \
			and milestones.reached == milestones.count()


## Called once, between worlds. Permanent gear, skills and slots stay put.
## Only the optional charter ends, never on a save, reload or cancelled trip.
func start_new_ocean() -> bool:
	if not ocean_complete():
		return false
	progress.end_charter()
	ocean_number += 1
	won = false
	ocean_grid_size = next_grid_override()
	ocean_seed = OCEANS.next_seed(ocean_seed)
	ocean_time_seconds = 0.0
	ocean_start_pieces = pieces_collected
	ocean_start_coins = lifetime_coins
	percent_cleaned = 0.0
	milestones.reset()
	milestone_times.clear()
	hold.clear()
	var record: float = best_combo
	combo.reset()
	best_combo = record
	return true


func add_coins(amount: float) -> void:
	if amount == 0.0:
		return
	coins += amount
	if amount > 0.0:
		lifetime_coins += amount
	EventBus.coins_changed.emit(coins, amount)


# --- The hold -----------------------------------------------------------------

func hold_space() -> int:
	return maxi(hold_capacity - hold.size(), 0)


func is_hold_full() -> bool:
	return hold_space() == 0


## Puts a piece in the hold. Returns false (and keeps nothing) if it's full.
func hold_push(type_index: int) -> bool:
	if is_hold_full():
		return false
	hold.append(type_index)
	pieces_collected += 1
	EventBus.hold_changed.emit(hold.size(), hold_capacity)
	return true


## Empties the hold and returns what was in it.
func hold_take_all() -> PackedInt32Array:
	var taken: PackedInt32Array = hold.duplicate()
	hold.clear()
	EventBus.hold_changed.emit(0, hold_capacity)
	return taken


## Takes one piece of this type out of the hold (the conveyor carried it off).
## Returns false if there wasn't one.
func hold_remove_type(type_index: int) -> bool:
	var i: int = hold.find(type_index)
	if i < 0:
		return false
	hold.remove_at(i)
	EventBus.hold_changed.emit(hold.size(), hold_capacity)
	return true


## Pieces that skipped the hold (the crane drops them straight in the Recycler).
func count_collected(pieces: int) -> void:
	pieces_collected += pieces


# --- The shop (Phase 3) ----------------------------------------------------------

## Fleet fittings are permanent, one at a time. A stale button or a second
## confirmation can't spend while a menu covers the live shop.
func buy_fleet(i: int, part: int) -> bool:
	if state != State.SHOP or get_tree().paused or progress == null:
		return false
	var bill: float = fleet.purchase(i, part, ocean_number, progress.boat_tier(), pace, coins)
	if bill <= 0.0:
		return false
	add_coins(-bill)
	if part == FleetLog.Part.HULL:
		AudioBus.play(&"new_tool")
		if fleet.count() == 1:
			EventBus.toast_requested.emit("%s at sea! Follow its flag on the map." % FleetLog.RULES.names[i], &"good")
	elif part == FleetLog.Part.SPECIAL or fleet.rank(i, part) == FleetLog.RULES.max_rank:
		AudioBus.play(&"upgrade_max")
	else:
		AudioBus.play(&"upgrade_hit")
	return true


func order_fleet(i: int, order: int) -> bool:
	return state == State.SHOP and not get_tree().paused and fleet.set_order(i, order)


## During the last chat event the world waits to award 100%. Don't sell
## a rental on an empty sea while that animation is still finishing.
var voyage_field: TrashField


func shop_percent() -> float:
	return 100.0 if voyage_field != null and voyage_field.remaining == 0 else percent_cleaned


## Buys up to `want` levels (1, 10 or Progress.BUY_MAX). Returns how many
## levels were bought (0 = couldn't afford it, or it's locked / maxed).
func buy(u: UpgradeDef, want: int) -> int:
	if progress == null or not progress.is_unlocked(u, shop_percent() if u.charter else percent_cleaned):
		return 0
	var p: Vector2 = progress.plan(u, want, coins, pace)
	var n: int = int(p.x)
	if n <= 0:
		return 0
	# A Vector2 quote rounds to 32 bits. Calculate the bill with the same
	# full precision as plan(), or a big MAX purchase can overdraw the purse.
	var cost: float = 0.0
	for i: int in n:
		cost += progress.next_price(u, progress.level(u.id) + i, pace)
	add_coins(-cost)
	_apply_purchase(u, n, cost)
	return n


## Gives levels for free (the F3 cheat panel, tests). Skips the lock checks.
func grant(u: UpgradeDef, n: int) -> void:
	if progress == null or n <= 0:
		return
	# Only grant a rental its voyage can actually support.
	if u.charter and not progress.is_unlocked(u, shop_percent()):
		return
	# Even a free grant must leave a voyage that can be loaded again.
	var cap: int = u.max_level
	if u.id == &"hire_crew":
		cap = mini(cap, progress.boat.crew_stations.size())
	_apply_purchase(u, mini(n, cap - progress.level(u.id)), 0.0)


func _apply_purchase(u: UpgradeDef, n: int, cost: float) -> void:
	if n <= 0:
		return
	var tool_before: ToolDef = progress.active_tool()
	var slots_before: int = progress.slots.size()
	progress.apply(u, n)
	mark_milestone(u.id)
	EventBus.upgrade_purchased.emit(u, n, cost)
	# Hold upgrades take effect right away.
	var cap: int = _hold_from_upgrades()
	if cap != hold_capacity:
		hold_capacity = cap
		EventBus.hold_changed.emit(hold.size(), hold_capacity)
	if u.grants_tool != null or u.grants_boat != null or progress.slots.size() != slots_before:
		EventBus.hotbar_changed.emit()
	if u.grants_recycler != null and progress.recycler == u.grants_recycler:
		EventBus.recycler_changed.emit(u.grants_recycler)
	if progress.active_tool() != tool_before:
		EventBus.tool_changed.emit(progress.active_tool(), progress.active_slot)


## Remembers when something first happened (only the first time counts).
func mark_milestone(id: StringName) -> void:
	if not milestone_times.has(id):
		milestone_times[id] = play_time_seconds


## Switches to hotbar slot `i` (keys 1..9). False if there's no tool there.
func select_tool(i: int) -> bool:
	if progress == null or not progress.select_slot(i):
		return false
	EventBus.tool_changed.emit(progress.active_tool(), progress.active_slot)
	return true


## Puts an owned tool into a hotbar slot (the shop's Tools tab) and picks it up.
func equip_tool(tool: ToolDef, slot: int) -> void:
	if progress == null:
		return
	progress.equip(tool, slot)
	EventBus.hotbar_changed.emit()
	EventBus.tool_changed.emit(progress.active_tool(), progress.active_slot)


# --- Eco Points, the skill tree, milestones (Phase 4) -----------------------------

func add_eco_points(amount: int) -> void:
	if amount == 0:
		return
	eco_points = maxi(eco_points + amount, 0)
	if amount > 0:
		lifetime_eco_points += amount
	EventBus.eco_points_changed.emit(eco_points, amount)


## Does the game have this part yet? Skill stops that need it stay closed.
func has_feature(feature: StringName) -> bool:
	if progress == null:
		return false
	match feature:
		&"net", &"crane", &"drones":
			return progress.owns_tool_kind(feature)
		&"conveyor":
			return progress.stat(Progress.CONVEYOR, 0.0) >= 1.0
	return features.get(feature, false)


## Buys a sea-chart stop with Eco Points. False if you can't (yet).
func buy_skill(n: SkillNodeDef) -> bool:
	if skills == null or not skills.can_buy(n, eco_points, has_feature):
		return false
	add_eco_points(-n.cost)
	skills.buy(n)
	EventBus.skill_purchased.emit(n)
	_apply_skills()
	return true


## Spend spare leaves on permanent ranks, without consuming another chart stop.
func buy_mastery(id: StringName) -> bool:
	if skills == null:
		return false
	var cost: int = mastery.buy(id, skills, eco_points)
	if cost <= 0:
		return false
	add_eco_points(-cost)
	_apply_skills()
	return true


## Gives a stop for free (the F3 cheat panel, tests). Skips the checks.
func grant_skill(n: SkillNodeDef) -> void:
	if skills == null or skills.is_owned(n.id):
		return
	skills.buy(n)
	EventBus.skill_purchased.emit(n)
	_apply_skills()


## How many stops you could buy right now (the HUD's "press K" nudge).
func affordable_skills() -> int:
	return skills.affordable(eco_points, has_feature) if skills != null else 0


## The ocean is now `percent` clean (0..100). Hands out every milestone you
## just passed: Eco Points now, the show via EventBus.milestone_reached.
func set_percent(percent: float) -> void:
	percent_cleaned = percent
	if milestones == null or milestones.advance(percent, _new_milestones) == 0:
		return
	for i: int in _new_milestones:
		var m: MilestoneDef = milestones.get_milestone(i)
		mark_milestone(StringName("clean_%s" % m.percent))
		add_eco_points(m.eco_points)
		EventBus.milestone_reached.emit(i, m.percent)


## Every skill effect goes into the stats; the combo picks up its new limits.
func _apply_skills() -> void:
	if skills == null or progress == null:
		return
	skills.collect_mods(_skill_add, _skill_mul)
	mastery.apply(_skill_add, _skill_mul)
	progress.set_skill_mods(_skill_add, _skill_mul)
	if combo != null:
		combo.window = progress.stat(Progress.COMBO_WINDOW, _combo_window)
		combo.max_multiplier = progress.stat(Progress.COMBO_MAX, _combo_max)
	var cap: int = _hold_from_upgrades()
	if cap != hold_capacity:
		hold_capacity = cap
		EventBus.hold_changed.emit(hold.size(), hold_capacity)
	EventBus.skills_changed.emit()


## Golden ducks are worth Eco Points too.
func _on_jackpot_found(_type_index: int, _where: Vector3) -> void:
	golden_ducks += 1
	if milestones != null:
		add_eco_points(milestones.def.duck_eco_points)


func _hold_from_upgrades() -> int:
	if progress == null:
		return _base_hold
	return maxi(int(progress.stat(Progress.HOLD_CAPACITY, float(_base_hold))), 1)
