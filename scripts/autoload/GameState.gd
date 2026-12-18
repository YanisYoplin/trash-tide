extends Node
## GameState: which screen the game is on, plus the player's progress numbers.
##
## The flow (spec section 5):
##   BOOT -> TITLE -> PLAYING <-> (SHOP | SKILL_TREE | SETTINGS | PAUSED)
##        -> WIN_SEQUENCE -> POST_GAME
## Coins and the hold arrive in Phase 1; eco points, unlocks and the rest of
## the stats join with the phases that need them. (Saving comes in Phase 9.)

enum State { BOOT, TITLE, PLAYING, SHOP, SKILL_TREE, SETTINGS, PAUSED, WIN_SEQUENCE, POST_GAME }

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


## Starts a fresh run (called when the world is built).
func reset_progress(balance: BalanceDef) -> void:
	coins = 0.0
	lifetime_coins = 0.0
	pieces_collected = 0
	pieces_recycled = 0
	hold.clear()
	hold_capacity = maxi(balance.starting_hold_capacity, 1)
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
