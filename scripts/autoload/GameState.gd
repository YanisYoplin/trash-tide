extends Node
## GameState: which screen the game is on, plus the player's progress numbers.
##
## The flow (spec section 5):
##   BOOT -> TITLE -> PLAYING <-> (SHOP | SKILL_TREE | SETTINGS | PAUSED)
##        -> WIN_SEQUENCE -> POST_GAME
## Coins and the hold arrived in Phase 1; the shop, tools and combos in
## Phase 3 (`progress`, `combo`); Eco Points, the skill tree and the %
## milestones in Phase 4 (`skills`, `milestones`). Phase 9 saves all of it
## (save_state / load_state; SaveSystem writes the file) and counts oceans.

## CINEMATIC = a short show (the NEW BOAT! orbit) that takes over the camera.
enum State { BOOT, TITLE, PLAYING, SHOP, SKILL_TREE, SETTINGS, PAUSED, WIN_SEQUENCE, POST_GAME, CINEMATIC }

var state: State = State.BOOT
## Seconds spent actually playing (paused time doesn't count).
var play_time_seconds: float = 0.0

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
## Which % milestones you've passed (Phase 4).
var milestones: Milestones
## Parts of the game that later phases switch on (&"saves", &"streamer").
## Skill stops that need them stay closed until then.
var features: Dictionary[StringName, bool] = {}
## Tutorial tips the player no longer needs ("sea_chart" = has opened the
## Sea Chart). Their nudges stop showing once a tip is here. Saved.
var tips_seen: Dictionary[StringName, bool] = {}

## Phase 9: which ocean this is (1 = the first, 2+ = New Ocean+), how many
## you've finished, and what every coin is multiplied by because of them.
var ocean_number: int = 1
var oceans_cleaned: int = 0
var coin_bonus: float = 1.0
## The ending has played for this ocean.
var won: bool = false
## Golden ducks found (for the stats screen).
var golden_ducks: int = 0
## Play time over every ocean.
var total_play_time: float = 0.0
## Coins earned in each of the last minutes you played (the Night Shift pays
## a share of this average while you're away).
var _minutes := PackedFloat64Array()
var _minute_coins: float = 0.0
var _minute_time: float = 0.0
## Minutes remembered (SaveDef.income_window_minutes).
var income_window: int = 10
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


func _process(delta: float) -> void:
	if state == State.PLAYING:
		play_time_seconds += delta
		total_play_time += delta
		_minute_time += delta
		if _minute_time >= 60.0:
			_minutes.append(_minute_coins)
			if _minutes.size() > income_window:
				_minutes.remove_at(0)
			_minute_time = 0.0
			_minute_coins = 0.0
	if combo != null and combo.is_active():
		var best: float = combo.multiplier()
		if combo.tick(delta):
			EventBus.combo_ended.emit(best)


## Starts a fresh run (called when the world is built). `shop` = what's for
## sale, `tree` = the skill tree, `milestone_def` = the % milestones (null =
## empty ones, for tests).
func reset_progress(balance: BalanceDef, shop: ShopDef = null, tree: SkillTreeDef = null,
		milestone_def: MilestonesDef = null) -> void:
	progress = Progress.new(shop if shop != null else ShopDef.new())
	combo = Combo.new(balance)
	_combo_window = balance.combo_window
	_combo_max = balance.combo_max
	skills = SkillTree.new(tree)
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
	ocean_number = 1
	oceans_cleaned = 0
	coin_bonus = 1.0
	won = false
	golden_ducks = 0
	total_play_time = 0.0
	tips_seen.clear()
	_minutes.clear()
	_minute_coins = 0.0
	_minute_time = 0.0
	hold_capacity = _hold_from_upgrades()
	EventBus.coins_changed.emit(coins, 0.0)
	EventBus.eco_points_changed.emit(eco_points, 0)
	EventBus.hold_changed.emit(hold.size(), hold_capacity)


## `as_income` = false for gifts (the Night Shift, cheats): they don't count
## toward "what you usually earn".
func add_coins(amount: float, as_income: bool = true) -> void:
	if amount == 0.0:
		return
	coins += amount
	if amount > 0.0:
		lifetime_coins += amount
		if as_income:
			_minute_coins += amount
	EventBus.coins_changed.emit(coins, amount)


## Coins per second, averaged over the last minutes you played.
func income_per_second() -> float:
	var sum: float = _minute_coins
	for c: float in _minutes:
		sum += c
	return sum / maxf(float(_minutes.size()) * 60.0 + _minute_time, 60.0)


# --- Saving (Phase 9) -----------------------------------------------------------

## Every number in here that a save needs.
func save_state() -> Dictionary:
	var times: Dictionary = {}
	for id: StringName in milestone_times:
		times[String(id)] = milestone_times[id]
	return {
		"ocean": ocean_number, "oceans_cleaned": oceans_cleaned, "won": won,
		"play_time": play_time_seconds, "total_play_time": total_play_time,
		"coins": coins, "lifetime_coins": lifetime_coins, "income": income_per_second(),
		"collected": pieces_collected, "recycled": pieces_recycled,
		"ducks": golden_ducks, "best_combo": combo.best,
		"eco": eco_points, "lifetime_eco": lifetime_eco_points,
		"levels": progress.saved_levels(), "slots": progress.saved_slots(), "slot": progress.active_slot,
		"skills": skills.saved_stops(), "skills_paid": skills.spent(),
		"milestones": milestones.reached, "times": times, "tips": saved_tips(),
	}


## Puts a saved game back (right after reset_progress, while the world is
## still being built, so nothing celebrates things you already did).
func load_state(d: Dictionary) -> void:
	ocean_number = maxi(SaveCodec.whole(d, "ocean", 1), 1)
	oceans_cleaned = maxi(SaveCodec.whole(d, "oceans_cleaned", 0), 0)
	won = SaveCodec.flag(d, "won", false)
	play_time_seconds = maxf(SaveCodec.num(d, "play_time", 0.0), 0.0)
	total_play_time = maxf(SaveCodec.num(d, "total_play_time", play_time_seconds), play_time_seconds)
	coins = maxf(SaveCodec.num(d, "coins", 0.0), 0.0)
	lifetime_coins = maxf(SaveCodec.num(d, "lifetime_coins", coins), coins)
	pieces_collected = maxi(SaveCodec.whole(d, "collected", 0), 0)
	pieces_recycled = maxi(SaveCodec.whole(d, "recycled", 0), 0)
	golden_ducks = maxi(SaveCodec.whole(d, "ducks", 0), 0)
	eco_points = maxi(SaveCodec.whole(d, "eco", 0), 0)
	lifetime_eco_points = maxi(SaveCodec.whole(d, "lifetime_eco", eco_points), 0)
	progress.restore(SaveCodec.part(d, "levels"), SaveCodec.words(d, "slots"), SaveCodec.whole(d, "slot", 0))
	eco_points += skills.restore(SaveCodec.words(d, "skills"), SaveCodec.whole(d, "skills_paid", 0))
	milestones.reached = clampi(SaveCodec.whole(d, "milestones", 0), 0, milestones.count())
	var times: Dictionary = SaveCodec.part(d, "times")
	for id: Variant in times:
		if id is String:
			milestone_times[StringName(String(id))] = SaveCodec.num(times, id, 0.0)
	load_tips(SaveCodec.words(d, "tips"))
	combo.best = maxf(SaveCodec.num(d, "best_combo", 1.0), 1.0)
	# Start the income average from what it was.
	var income: float = maxf(SaveCodec.num(d, "income", 0.0), 0.0)
	if income > 0.0:
		_minutes.append(income * 60.0)
	_apply_skills()
	hold_capacity = _hold_from_upgrades()
	EventBus.coins_changed.emit(coins, 0.0)
	EventBus.eco_points_changed.emit(eco_points, 0)
	EventBus.hold_changed.emit(hold.size(), hold_capacity)


func saved_tips() -> PackedStringArray:
	var out := PackedStringArray()
	for tip: StringName in tips_seen:
		if tips_seen[tip]:
			out.append(String(tip))
	return out


func load_tips(tips: PackedStringArray) -> void:
	for tip: String in tips:
		tips_seen[StringName(tip)] = true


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

## Buys up to `want` levels (1, 10 or Progress.BUY_MAX). Returns how many
## levels were bought (0 = couldn't afford it, or it's locked / maxed).
func buy(u: UpgradeDef, want: int) -> int:
	if progress == null or not progress.is_unlocked(u, percent_cleaned):
		return 0
	var p: Vector2 = progress.plan(u, want, coins, pace)
	var n: int = int(p.x)
	if n <= 0:
		return 0
	add_coins(-p.y)
	_apply_purchase(u, n, p.y)
	return n


## Gives levels for free (the F3 cheat panel, tests). Skips the lock checks.
func grant(u: UpgradeDef, n: int) -> void:
	if progress == null or n <= 0:
		return
	_apply_purchase(u, mini(n, u.max_level - progress.level(u.id)), 0.0)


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
