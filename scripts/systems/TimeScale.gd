class_name TimeScale
extends RefCounted
## One place that sets how fast the game runs (Engine.time_scale).
##
## Several things want slow motion, sometimes at the same moment: the golden
## duck's hit-stop, the milestone show's 0.5 s slow-mo, and the F3 cheat
## panel's time speed. Each one asks here by name and lets go by name; the
## game runs at the cheat speed times the SLOWEST request. So one effect
## ending never cancels another one that's still going.

## The cheat panel's speed (1 = normal).
static var base: float = 1.0
static var _slow: Dictionary[StringName, float] = {}


## Sets the normal game speed (the F3 cheat panel).
static func set_base(speed: float) -> void:
	base = maxf(speed, 0.0)
	_apply()


## Asks for slow motion: `scale` 0..1 (0.3 = a third of normal speed).
static func slow(who: StringName, scale_wanted: float) -> void:
	_slow[who] = clampf(scale_wanted, 0.0, 1.0)
	_apply()


## Lets go of a slow-motion request.
static func release(who: StringName) -> void:
	if _slow.erase(who):
		_apply()


static func is_slowed(who: StringName) -> bool:
	return _slow.has(who)


## Back to normal speed, everything released.
static func reset() -> void:
	_slow.clear()
	base = 1.0
	_apply()


static func _apply() -> void:
	var s: float = 1.0
	for k: StringName in _slow:
		s = minf(s, _slow[k])
	Engine.time_scale = base * s
