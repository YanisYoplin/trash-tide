extends Node
## GameState: which screen the game is on, plus the player's progress numbers.
##
## The flow (spec section 5):
##   BOOT -> TITLE -> PLAYING <-> (SHOP | SKILL_TREE | SETTINGS | PAUSED)
##        -> WIN_SEQUENCE -> POST_GAME
## Phase 0 only uses PLAYING and PAUSED. Coins, eco points, unlocks and stats
## arrive with the phases that need them (Phase 1+).

enum State { BOOT, TITLE, PLAYING, SHOP, SKILL_TREE, SETTINGS, PAUSED, WIN_SEQUENCE, POST_GAME }

var state: State = State.BOOT
## Seconds spent actually playing (paused time doesn't count).
var play_time_seconds: float = 0.0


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
