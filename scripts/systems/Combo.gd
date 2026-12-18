class_name Combo
extends RefCounted
## The combo (spec section 8.2): grab again quickly and the coin multiplier
## climbs from x1.0 toward x3.0. Wait longer than the combo window and it
## drops back to x1.0.
##
## Every piece you grab remembers the multiplier it was grabbed at and pays
## out with it when the Recycler crunches it. Pure math, no nodes.

var window: float = 3.0
var step: float = 0.1
var max_multiplier: float = 3.0
## Grabs so far in this combo (big tools add fractions: see ToolDef.combo_weight).
var count: float = 0.0
## Seconds left before the combo runs out.
var time_left: float = 0.0
## The best multiplier reached this game (for the stats screen later).
var best: float = 1.0


func _init(balance: BalanceDef) -> void:
	window = balance.combo_window
	step = balance.combo_step
	max_multiplier = balance.combo_max


## A grab happened (`weight` = how much it counts). Returns the new multiplier.
func add(weight: float) -> float:
	count += weight
	time_left = window
	var m: float = multiplier()
	best = maxf(best, m)
	return m


## Moves time forward. Returns true on the frame the combo runs out.
func tick(delta: float) -> bool:
	if time_left <= 0.0:
		return false
	time_left -= delta
	if time_left > 0.0:
		return false
	time_left = 0.0
	count = 0.0
	return true


func multiplier() -> float:
	return minf(1.0 + count * step, max_multiplier)


## 0..1: how much of the combo window is left (the HUD meter drains).
func remaining_share() -> float:
	return clampf(time_left / maxf(window, 0.001), 0.0, 1.0)


func is_active() -> bool:
	return time_left > 0.0 and count > 0.0


func reset() -> void:
	count = 0.0
	time_left = 0.0
	best = 1.0
