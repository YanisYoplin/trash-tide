class_name CaptainMastery
extends RefCounted
## A second page of the Sea Chart. Only bought ranks are saved; the effect
## and next price always come from today's data. No scene or autoload needed.

const RULES: MasteryDef = preload("res://data/mastery.tres")
## Save sanity limit, well beyond a lifetime of voyages. Keeps prices and
## the bonus calculation safe even if a damaged save contains a huge number.
const MAX_SAFE_RANK: int = 1_000_000

var _ranks: Dictionary[StringName, int] = {}


func reset() -> void:
	_ranks.clear()


func rank(id: StringName) -> int:
	return _ranks.get(id, 0)


func total_rank() -> int:
	var total: int = 0
	for id: StringName in _ranks:
		total += _ranks[id]
	return total


## Any mix of routes counts. The Captain doesn't count, and there are
## enough ordinary stops to unlock this without ever switching on chat.
func unlocked(skills: SkillTree) -> bool:
	return skills != null and skills.owned_count() >= RULES.stops_needed


func cost(id: StringName) -> int:
	if RULES.find(id) == null or rank(id) >= MAX_SAFE_RANK:
		return 0
	return RULES.first_cost + rank(id) * RULES.cost_step


## Return the amount for GameState to subtract (zero means nothing changed).
func buy(id: StringName, skills: SkillTree, points: int) -> int:
	var price: int = cost(id)
	if price <= 0 or points < price or not unlocked(skills):
		return 0
	_ranks[id] = rank(id) + 1
	return price


## Run immediately after SkillTree.collect_mods. All six tracks are relative
## boosts: leave flat bonuses intact and multiply, never replace, chart buffs.
func apply(_adds: Dictionary[StringName, float], multipliers: Dictionary[StringName, float]) -> void:
	for track: MasteryTrackDef in RULES.tracks:
		var level: int = rank(track.id)
		if level > 0:
			var previous: float = multipliers.get(track.stat, 1.0)
			multipliers[track.stat] = previous * (1.0 + RULES.bonus(track, level))


func snapshot() -> Dictionary:
	var data: Dictionary = {}
	for id: StringName in _ranks:
		data[String(id)] = _ranks[id]
	return data


## Old voyages supply {}. Validate the whole record before changing anything.
func restore(data: Dictionary) -> bool:
	var restored: Dictionary[StringName, int] = {}
	for key: Variant in data:
		if not (key is String or key is StringName) or not data[key] is int:
			return false
		var id := StringName(key)
		var level: int = data[key]
		if RULES.find(id) == null or level < 0 or level > MAX_SAFE_RANK:
			return false
		if level > 0:
			restored[id] = level
	_ranks = restored
	return true
