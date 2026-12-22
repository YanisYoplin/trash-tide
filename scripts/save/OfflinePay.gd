class_name OfflinePay
extends RefCounted
## What the Night Shift earns while the game is closed (spec section 19).
## Pure math, so the tests can check it.


## The seconds that count: nothing for a short break, never more than the cap.
static func paid_seconds(def: SaveDef, away_seconds: float) -> float:
	if away_seconds < def.offline_min_minutes * 60.0:
		return 0.0
	return minf(away_seconds, def.offline_max_hours * 3600.0)


## Coins earned: your usual income x the Night Shift's share x the time away.
static func coins(def: SaveDef, income_per_second: float, rate: float, away_seconds: float) -> float:
	if income_per_second <= 0.0 or rate <= 0.0:
		return 0.0
	return floorf(income_per_second * rate * paid_seconds(def, away_seconds))


## "2 h 5 min", "14 min".
static func time_text(seconds: float) -> String:
	var minutes: int = int(seconds / 60.0)
	@warning_ignore("integer_division")
	var hours: int = minutes / 60
	@warning_ignore("integer_division")
	var days: int = hours / 24
	if days > 1:
		return "%d days" % days
	if hours > 0:
		return "%d h %d min" % [hours, minutes % 60] if minutes % 60 > 0 else "%d h" % hours
	return "%d min" % maxi(minutes, 1)
