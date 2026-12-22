class_name LiveRates
extends RefCounted
## Recent gross earnings and pieces removed. Compare cumulative counters, not
## the wallet (spending) or remaining trash (chat can put more in the sea).
## Only the HUD clock pauses; a full bucket still expires if the boat idles.

var coins_per_second: float = 0.0
var pieces_per_second: float = 0.0
var _times := PackedFloat64Array()
var _coins := PackedFloat64Array()
var _removed := PackedInt64Array()
var _period: float
var _clock: float = 0.0
var _next: float = 0.0
var _cursor: int = 0


func _init(feel: FeelDef) -> void:
	_period = feel.rate_update_seconds
	var slots: int = maxi(1, roundi(feel.rate_window_seconds / _period))
	_times.resize(slots)
	_coins.resize(slots)
	_removed.resize(slots)


## Start from a clean baseline after loading or using a debug shortcut.
func reset(earned: float, removed: int) -> void:
	_clock = 0.0
	_next = _period
	_times.fill(0.0)
	_coins.fill(earned)
	_removed.fill(removed)
	coins_per_second = 0.0
	pieces_per_second = 0.0


## The oldest sample is overwritten only after measuring the full window.
func tick(seconds: float, earned: float, removed: int) -> bool:
	_clock += seconds
	if _clock < _next:
		return false
	_next += _period
	if _next <= _clock:
		_next = _clock + _period
	var elapsed: float = _clock - _times[_cursor]
	coins_per_second = maxf(earned - _coins[_cursor], 0.0) / elapsed
	pieces_per_second = float(maxi(removed - _removed[_cursor], 0)) / elapsed
	_times[_cursor] = _clock
	_coins[_cursor] = earned
	_removed[_cursor] = removed
	_cursor = (_cursor + 1) % _times.size()
	return true


static func display(rate: float) -> String:
	if rate <= 0.0:
		return "0"
	if rate < 0.1:
		return "<0.1"
	return "%.1f" % rate if rate < 100.0 else Economy.format_big(rate)
