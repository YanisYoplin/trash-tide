class_name Progress
extends RefCounted
## Everything you've bought (spec sections 7, 9 and 10) and what it adds up to.
##
## Pure data and math: no nodes and no autoloads, so the game, the shop
## screen, the pace simulator and the headless tests all share this one copy
## of the rules. GameState owns the live instance.
##
## Each shop upgrade sets one "stat". The game asks for stats by name:
##   hold_capacity   GameState: how many pieces the hold carries
##   reach_bonus     every tool: + meters of reach
##   cooldown_mult   every tool: x time between uses (smaller = faster)
##   recycler_speed  Recycler: x pieces crunched per second
##   recycler_value  Recycler: x coins per piece
##   hopper_bonus    Recycler: + pieces that can wait inside
##   conveyor        1 = the Auto-Deposit Conveyor is on deck
##   belt_speed      Conveyor: pieces per second it carries
##   sail_speed      Boat: x top speed
##   (tool sizes)    named by each tool's ToolDef.size_stat, e.g. net_size
##   duck_chance     Lucky Duck: chance a grabbed piece hides a golden duck
##   drone_count     Cleaner Drones: how many fly (Phase 5)
##   drone_speed     Cleaner Drones: x flying speed
##
## Big one-time buys: tools (grants_tool), boats (grants_boat) and, from
## Phase 5, Recycler models (grants_recycler: Shredder ... Black Hole).
##
## The skill tree (Phase 4) changes stats too, on top of the shop: see
## set_skill_mods(). Its own stats are listed with the constants below.

const HOLD_CAPACITY := &"hold_capacity"
const REACH_BONUS := &"reach_bonus"
const COOLDOWN_MULT := &"cooldown_mult"
const RECYCLER_SPEED := &"recycler_speed"
const RECYCLER_VALUE := &"recycler_value"
const HOPPER_BONUS := &"hopper_bonus"
const CONVEYOR := &"conveyor"
const BELT_SPEED := &"belt_speed"
const SAIL_SPEED := &"sail_speed"
const DUCK_CHANCE := &"duck_chance"
const DRONE_COUNT := &"drone_count"
const DRONE_SPEED := &"drone_speed"
const DRONE_RANGE := &"drone_range" ## x how far the drones fly for trash
const AUTOPILOT := &"autopilot" ## 0 off, 1 Cruise Control, 2 Trash Seeker
const CHARGE_RELOAD := &"charge_reload" ## x seconds between depth charge volleys
const CHARGE_RACKS := &"charge_racks" ## + barrels per side per volley
const EXTRA_CRANES := &"extra_cranes" ## + deck cranes (up to the boat's mounts)
# Skill tree stats (Phase 4).
const AREA_MULT := &"area_mult" ## x radius of nets, claws, magnets, hoses
const PIECES_MULT := &"pieces_mult" ## x pieces one area swing can take
const CRIT_CHANCE := &"crit_chance" ## chance (0..1) a grab is a CRIT
const CRIT_BONUS := &"crit_bonus" ## + to the CRIT multiplier
const COMBO_WINDOW := &"combo_window" ## seconds the combo lasts
const COMBO_MAX := &"combo_max" ## highest combo multiplier
const BONUS_COIN_CHANCE := &"bonus_coin_chance" ## Coin Fountain
const TURN_MULT := &"turn_mult" ## x boat turning
const HULL_SCALE := &"hull_scale" ## x hull size for trash collisions
const PERK_NET_MAGNET := &"perk_net_magnet"
const PERK_WHIRLPOOL := &"perk_whirlpool"
const PERK_GRINDER := &"perk_grinder"
const PERK_NITRO := &"perk_nitro"
const PERK_RAM := &"perk_ram"
const PERK_TRADE_WINDS := &"perk_trade_winds"
const PERK_STICKY := &"perk_sticky"
const PERK_AUTOCRANE := &"perk_autocrane"

## Buy-amount buttons in the shop: x1, x10 and "as many as I can afford".
const BUY_MAX: int = -1

var shop: ShopDef
var ocean_number: int = 1
## Upgrade id -> level bought (missing = 0).
var levels: Dictionary[StringName, int] = {}
## Every tool you own, in the order you got them.
var owned_tools: Array[ToolDef] = []
## Only explicit choices go here. An untouched station follows its original
## specialty as you buy tools. The crew never borrow a captain's hotbar slot.
var crew_tools: Dictionary[int, StringName] = {}
var crew_revision: int = 0
## The hotbar: one entry per tool slot on your boat (null = empty slot).
var slots: Array[ToolDef] = []
## Which hotbar slot is in your hands.
var active_slot: int = 0
## The boat you sail.
var boat: BoatDef
## The Recycler model on your deck (Phase 5: you can buy bigger ones).
var recycler: RecyclerDef

var _stats: Dictionary[StringName, float] = {}
## Skill tree effects: stat -> amount added / factor multiplied (Phase 4).
var _skill_add: Dictionary[StringName, float] = {}
var _skill_mul: Dictionary[StringName, float] = {}


func _init(shop_def: ShopDef) -> void:
	shop = shop_def
	reset()


## Back to a brand-new game: bare hands, the dinghy, nothing bought.
func reset() -> void:
	levels.clear()
	crew_tools.clear()
	crew_revision += 1
	owned_tools.clear()
	boat = shop.starting_boat if shop.starting_boat != null else BoatDef.new()
	recycler = shop.starting_recycler if shop.starting_recycler != null else RecyclerDef.new()
	var first: ToolDef = shop.starting_tool if shop.starting_tool != null else ToolDef.new()
	owned_tools.append(first)
	slots.clear()
	slots.resize(maxi(boat.tool_slots, 1))
	slots[0] = first
	active_slot = 0
	_recompute()


# =============================================================================
# Reading
# =============================================================================

func level(upgrade_id: StringName) -> int:
	return levels.get(upgrade_id, 0)


## A stat's current value, or `fallback` if nothing you've bought sets it.
## Skill tree stops then add to it and multiply it:
##   (shop value + skill adds) x skill multipliers
func stat(stat_name: StringName, fallback: float) -> float:
	var v: float = _stats.get(stat_name, fallback)
	if stat_name == HOLD_CAPACITY:
		v += hull_storage(boat)
	if _skill_add.has(stat_name):
		v += _skill_add[stat_name]
	if _skill_mul.has(stat_name):
		v *= _skill_mul[stat_name]
	return v


## True when a skill-tree trick (a perk_... stat) is switched on.
func perk(stat_name: StringName) -> bool:
	return stat(stat_name, 0.0) >= 0.5


## The skill tree's effects (see SkillTree.collect_mods). Keeps references.
func set_skill_mods(add: Dictionary[StringName, float], mul: Dictionary[StringName, float]) -> void:
	_skill_add = add
	_skill_mul = mul


## Count the hull once, even when skipping a boat or loading an old voyage.
func hull_storage(hull: BoatDef) -> int:
	return maxi(hull.tier - 1, 0) * shop.hold_per_tier


func boat_tier() -> int:
	return boat.tier


## The tool in your hands right now.
func active_tool() -> ToolDef:
	var t: ToolDef = slots[active_slot] if active_slot < slots.size() else null
	return t if t != null else owned_tools[0]


## Do you own a tool of this kind (&"net", &"crane", &"drones"...)?
func owns_tool_kind(kind: StringName) -> bool:
	for t: ToolDef in owned_tools:
		if t.kind == kind:
			return true
	return false


## Your tool of this kind (null if you don't own one).
func tool_of_kind(kind: StringName) -> ToolDef:
	for t: ToolDef in owned_tools:
		if t.kind == kind:
			return t
	return null


func owns_tool(tool_id: StringName) -> bool:
	for t: ToolDef in owned_tools:
		if t.id == tool_id:
			return true
	return false


## Which hotbar slot holds this tool (-1 = not on the hotbar).
func slot_of(tool_id: StringName) -> int:
	for i: int in slots.size():
		if slots[i] != null and slots[i].id == tool_id:
			return i
	return -1


func is_maxed(u: UpgradeDef) -> bool:
	return level(u.id) >= u.max_level


## Nothing left to do on this shop card: fully bought, or an older boat or
## Recycler you can never buy again. A hotbar tool you own is never finished,
## because its card is where you pick the hotbar slot.
func is_finished(u: UpgradeDef) -> bool:
	if u.charter:
		# Keep the active terms readable; the other offers cannot be bought.
		return level(u.id) == 0 and active_charter() != null
	if u.grants_tool != null and not u.grants_tool.passive and owns_tool(u.grants_tool.id):
		return false
	if u.grants_boat != null and u.grants_boat.tier <= boat.tier:
		return true
	if u.grants_recycler != null and u.grants_recycler.tier <= recycler.tier:
		return true
	return is_maxed(u)


# =============================================================================
# Prices
# =============================================================================

## What `count` levels cost, starting from level `from_level`.
## `pace` is the game's global pace (2 = everything costs half).
static func price(u: UpgradeDef, from_level: int, count: int, pace: float) -> float:
	var total: float = 0.0
	for i: int in count:
		total += Economy.upgrade_cost(u.base_cost, u.growth, from_level + i)
	return total / maxf(pace, 0.01)


## Rentals scale with the same coin bonus as the ocean, even after the map
## stops growing. A permanent upgrade always keeps its original price.
func next_price(u: UpgradeDef, lv: int, pace: float) -> float:
	var cost: float = price(u, lv, 1, pace)
	if u.charter:
		const OCEANS: OceanProgressionDef = preload("res://data/ocean_progression.tres")
		cost *= OCEANS.multiplier(maxi(ocean_number, u.requires_ocean))
	return cost


## How many levels a buy button would get you, and for how much:
## Vector2(levels, cost). `want` = 1, 10 or BUY_MAX. If you can't afford even
## one, it returns (0, price of one) so the card can show what to save for.
func plan(u: UpgradeDef, want: int, coins: float, pace: float) -> Vector2:
	# Bare Hands only has a slot picker. Never create a purchase receipt.
	if u.grants_tool != null and u.grants_tool == shop.starting_tool:
		return Vector2.ZERO
	var lv: int = level(u.id)
	var left: int = u.max_level - lv
	# Even a MAX purchase must never charge for workers without a station.
	if u.id == &"hire_crew":
		left = mini(left, boat.crew_stations.size() - lv)
	if left <= 0:
		return Vector2(0.0, 0.0)
	var limit: int = left if want == BUY_MAX else mini(want, left)
	var n: int = 0
	var total: float = 0.0
	while n < limit:
		var next: float = next_price(u, lv + n, pace)
		if total + next > coins:
			break
		total += next
		n += 1
	if n == 0:
		return Vector2(0.0, next_price(u, lv, pace))
	return Vector2(float(n), total)


## The regular purchase list doubles as the receipt, so Continue can't
## remove or renew a charter. Only setting sail on another map ends it.
func active_charter() -> UpgradeDef:
	for u: UpgradeDef in shop.upgrades:
		if u.charter and level(u.id) > 0:
			return u
	return null


func end_charter() -> void:
	var rental: UpgradeDef = active_charter()
	if rental != null:
		levels.erase(rental.id)
		_recompute()


# =============================================================================
# Unlocking
# =============================================================================

## Can you buy this yet? `percent` = how much of the ocean is cleaned (0..100).
func is_unlocked(u: UpgradeDef, percent: float) -> bool:
	return lock_reason(u, percent).is_empty()


## Why you can't buy it yet, in plain words ("" = you can).
func lock_reason(u: UpgradeDef, percent: float) -> String:
	if ocean_number < u.requires_ocean:
		return "Opens in Ocean %d." % u.requires_ocean
	if u.charter:
		var active: UpgradeDef = active_charter()
		if active != null and active.id != u.id:
			return "%s active." % active.display_name
		if percent >= 100.0:
			return "Ocean complete. Rent on the next map."
	if u.requires != &"":
		var need: UpgradeDef = shop.find(u.requires)
		if need != null and level(u.requires) < u.requires_level:
			if need.is_one_time() or u.requires_level <= 1:
				return "Needs %s." % need.display_name
			return "Needs %s level %d." % [need.display_name, u.requires_level]
	if boat.tier < u.requires_boat_tier:
		return "Needs a bigger boat (tier %d)." % u.requires_boat_tier
	if u.id == &"hire_crew" and not is_maxed(u) and level(u.id) >= boat.crew_stations.size():
		return "Full crew. Needs Horizon."
	if percent < u.requires_percent:
		return "Clean %s%% of the ocean first." % _short_number(u.requires_percent)
	if u.grants_boat != null and u.grants_boat.tier <= boat.tier:
		return "You already have a better boat."
	if u.grants_recycler != null and u.grants_recycler.tier <= recycler.tier:
		return "You already have a better Recycler."
	return ""


# =============================================================================
# Buying (the caller has already taken the coins)
# =============================================================================

## Adds `count` levels of `u`. Tools go onto the hotbar (passive deck gear
## doesn't need a slot); boats replace your boat (and may bring more hotbar
## slots); Recycler models replace your Recycler.
func apply(u: UpgradeDef, count: int) -> void:
	if count <= 0:
		return
	levels[u.id] = mini(level(u.id) + count, u.max_level)
	if u.grants_tool != null and not owns_tool(u.grants_tool.id):
		owned_tools.append(u.grants_tool)
		_put_on_hotbar(u.grants_tool)
	if u.grants_boat != null and u.grants_boat.tier > boat.tier:
		set_boat(u.grants_boat)
	if u.grants_recycler != null and u.grants_recycler.tier > recycler.tier:
		recycler = u.grants_recycler
	_recompute()


## A saved game: buys back every level, then puts the tools in the slots they
## were in. Upgrades that no longer exist are skipped, and levels never go
## above today's limits, so a save from another version still loads.
func restore(from_levels: Dictionary, slot_ids: PackedStringArray, slot: int) -> void:
	reset()
	# Boats and Recyclers in order of size, so the best one ends up in use.
	for u: UpgradeDef in shop.upgrades:
		var lv: int = SaveCodec.whole(from_levels, String(u.id), 0)
		if lv > 0:
			apply(u, mini(lv, u.max_level))
	if slot_ids.size() == slots.size():
		for i: int in slots.size():
			slots[i] = null
			for t: ToolDef in owned_tools:
				if String(t.id) == slot_ids[i] and not t.passive and slot_of(t.id) < 0:
					slots[i] = t
		if slot_of(owned_tools[0].id) < 0 and _hotbar_is_empty():
			slots[0] = owned_tools[0]
		_fill_empty_slots()
	active_slot = clampi(slot, 0, slots.size() - 1)
	if slots[active_slot] == null:
		active_slot = 0


## What restore() needs to bring all this back.
func saved_levels() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in levels:
		out[String(id)] = levels[id]
	return out


func saved_slots() -> PackedStringArray:
	var out := PackedStringArray()
	for t: ToolDef in slots:
		out.append(String(t.id) if t != null else "")
	return out


func _hotbar_is_empty() -> bool:
	for t: ToolDef in slots:
		if t != null:
			return false
	return true


## Changes boat. The hotbar grows (or shrinks) to the new boat's slot count;
## new empty slots fill with your best tools that aren't on it yet.
func set_boat(b: BoatDef) -> void:
	boat = b
	var n: int = maxi(b.tool_slots, 1)
	var dropped: bool = slots.size() > n
	slots.resize(n)
	if dropped:
		active_slot = mini(active_slot, n - 1)
	_fill_empty_slots()


## Puts an owned tool into a hotbar slot (swapping if it was in another one).
func equip(tool: ToolDef, slot: int) -> void:
	if slot < 0 or slot >= slots.size() or not owns_tool(tool.id) or tool.passive:
		return
	var was: int = slot_of(tool.id)
	if was >= 0:
		slots[was] = slots[slot]
	slots[slot] = tool
	active_slot = slot


## Switches to hotbar slot `i`. False if that slot is empty or doesn't exist.
func select_slot(i: int) -> bool:
	if i < 0 or i >= slots.size() or slots[i] == null or i == active_slot:
		return false
	active_slot = i
	return true


func _put_on_hotbar(tool: ToolDef) -> void:
	if tool.passive:
		return
	for i: int in slots.size():
		if slots[i] == null:
			slots[i] = tool
			active_slot = i
			return
	# Hotbar full: the new tool replaces your weakest one (you still own it;
	# put it back from the shop's Tools tab), and goes straight into your hands.
	var weakest: int = 0
	for i: int in slots.size():
		if slots[i].tier < slots[weakest].tier:
			weakest = i
	slots[weakest] = tool
	active_slot = weakest


func _fill_empty_slots() -> void:
	for i: int in slots.size():
		if slots[i] != null:
			continue
		var best: ToolDef = null
		for t: ToolDef in owned_tools:
			if not t.passive and slot_of(t.id) < 0 and (best == null or t.tier > best.tier):
				best = t
		if best == null:
			return
		slots[i] = best


func _recompute() -> void:
	_stats.clear()
	for u: UpgradeDef in shop.upgrades:
		if u.stat != &"" and not u.multiplies_stat:
			_stats[u.stat] = u.value_at(level(u.id))
	# Apply Ocean+ refits last so the result doesn't depend on card order.
	# No base upgrade for drone bags: their normal size is x1.
	for u: UpgradeDef in shop.upgrades:
		if u.multiplies_stat and level(u.id) > 0:
			_stats[u.stat] = _stats.get(u.stat, 1.0) * u.value_at(level(u.id))


static func _short_number(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
