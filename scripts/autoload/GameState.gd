extends Node
## GameState: which screen the game is on, plus the player's progress numbers.
##
## The flow (spec section 5):
##   BOOT -> TITLE -> PLAYING <-> (SHOP | SKILL_TREE | SETTINGS | PAUSED)
##        -> WIN_SEQUENCE -> POST_GAME
## Coins and the hold arrived in Phase 1; the shop, tools and combos in
## Phase 3 (`progress`, `combo`). Eco points and the rest of the stats join
## with the phases that need them. (Saving comes in Phase 9.)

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
## How much of the ocean is cleaned, 0..100 (kept up to date by the HUD).
var percent_cleaned: float = 0.0
## When (play-time seconds) each pacing milestone happened: upgrade ids the
## first time you buy them, plus "first_sail". The F1 overlay compares these
## with the targets in data/pace.tres.
var milestone_times: Dictionary[StringName, float] = {}
## Starting hold size (before upgrades).
var _base_hold: int = 1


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
	if combo != null and combo.is_active():
		var best: float = combo.multiplier()
		if combo.tick(delta):
			EventBus.combo_ended.emit(best)


## Starts a fresh run (called when the world is built). `shop` = what's for
## sale (null = an empty shop, for tests).
func reset_progress(balance: BalanceDef, shop: ShopDef = null) -> void:
	progress = Progress.new(shop if shop != null else ShopDef.new())
	combo = Combo.new(balance)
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
	EventBus.hold_changed.emit(hold.size(), hold_capacity)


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


func _hold_from_upgrades() -> int:
	if progress == null:
		return _base_hold
	return maxi(int(progress.stat(Progress.HOLD_CAPACITY, float(_base_hold))), 1)
