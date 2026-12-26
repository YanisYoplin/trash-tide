class_name SkillTree
extends RefCounted
## The rules of the sea-chart skill tree (spec section 11): which stops you
## own, which ones you can buy next, and what they add up to.
##
## Pure data and math: no nodes and no autoloads, so the chart screen, the
## pace simulator and the headless tests all share these rules. GameState
## owns the live copy. What each stop does to the game goes through stats
## (Progress.set_skill_mods), exactly like shop upgrades.

## LOCKED = no route leads here yet. AVAILABLE = you can buy it.
## OWNED = bought. BLOCKED = the route is open, but it needs a part of the
## game you don't have yet (e.g. drones).
enum State { LOCKED, AVAILABLE, OWNED, BLOCKED }

var def: SkillTreeDef
var ocean_number: int = 1
## Stop id -> true for every stop you own (the Captain always).
var owned: Dictionary[StringName, bool] = {}


func _init(tree: SkillTreeDef) -> void:
	def = tree if tree != null else SkillTreeDef.new()
	reset()


## Back to a fresh chart: only the Captain is yours.
func reset() -> void:
	owned.clear()
	for n: SkillNodeDef in def.nodes:
		if n.kind == SkillNodeDef.Kind.ROOT:
			owned[n.id] = true


func is_owned(node_id: StringName) -> bool:
	return owned.has(node_id)


## True when a dotted route leads here from a stop you own.
func route_open(n: SkillNodeDef) -> bool:
	if n.requires.is_empty():
		return true
	for r: StringName in n.requires:
		if owned.has(r):
			return true
	return false


## `has_feature` answers "does the game have this part yet?" (Callable that
## takes a StringName and returns a bool).
func state(n: SkillNodeDef, has_feature: Callable) -> State:
	if owned.has(n.id):
		return State.OWNED
	if ocean_number < n.requires_ocean:
		return State.BLOCKED
	if not route_open(n):
		return State.LOCKED
	if n.needs_feature != &"" and not bool(has_feature.call(n.needs_feature)):
		return State.BLOCKED
	return State.AVAILABLE


## Why you can't buy it, in plain words ("" = you can, or you own it).
func lock_reason(n: SkillNodeDef, points: int, has_feature: Callable) -> String:
	match state(n, has_feature):
		State.LOCKED:
			if n.requires.size() == 1:
				var previous: SkillNodeDef = def.find(n.requires[0])
				if previous != null:
					return "Buy %s first." % previous.display_name
			return "Buy a stop next to it first."
		State.BLOCKED:
			if ocean_number < n.requires_ocean:
				return "Opens in Ocean %d." % n.requires_ocean
			return n.needs_text if n.needs_text != "" else "Not available yet."
		State.AVAILABLE:
			if points < n.cost:
				return "Needs %d more Eco Point%s." % [n.cost - points, "" if n.cost - points == 1 else "s"]
	return ""


func can_buy(n: SkillNodeDef, points: int, has_feature: Callable) -> bool:
	return state(n, has_feature) == State.AVAILABLE and points >= n.cost


## Marks a stop as yours (the caller has already taken the Eco Points).
func buy(n: SkillNodeDef) -> void:
	owned[n.id] = true


## Every stop you own, for the save file.
func saved_stops() -> PackedStringArray:
	var out := PackedStringArray()
	for id: StringName in owned:
		out.append(String(id))
	return out


## A saved chart: stops that no longer exist are skipped, and their Eco
## Points come back. Returns how many points to refund (`paid` = what was
## spent on the chart when it was saved).
func restore(stops: PackedStringArray, paid: int) -> int:
	reset()
	for n: SkillNodeDef in def.nodes:
		if stops.has(String(n.id)):
			owned[n.id] = true
	return maxi(paid - spent(), 0)


## Adds up every owned stop's effect: `add[stat]` gets the sum of ADD stops,
## `mul[stat]` the product of MULTIPLY stops. Both are cleared first.
func collect_mods(add: Dictionary[StringName, float], mul: Dictionary[StringName, float]) -> void:
	add.clear()
	mul.clear()
	for n: SkillNodeDef in def.nodes:
		if n.stat == &"" or not owned.has(n.id):
			continue
		if n.op == SkillNodeDef.Op.MULTIPLY:
			mul[n.stat] = mul.get(n.stat, 1.0) * n.value
		else:
			add[n.stat] = add.get(n.stat, 0.0) + n.value


## How many stops you own (the Captain doesn't count).
func owned_count() -> int:
	var c: int = 0
	for n: SkillNodeDef in def.nodes:
		if n.kind != SkillNodeDef.Kind.ROOT and owned.has(n.id):
			c += 1
	return c


## Eco Points spent so far.
func spent() -> int:
	var c: int = 0
	for n: SkillNodeDef in def.nodes:
		if owned.has(n.id):
			c += n.cost if n.kind != SkillNodeDef.Kind.ROOT else 0
	return c


## Stops you could buy right now with `points` (for the HUD's "press K" nudge).
func affordable(points: int, has_feature: Callable) -> int:
	var c: int = 0
	for n: SkillNodeDef in def.nodes:
		if can_buy(n, points, has_feature):
			c += 1
	return c
