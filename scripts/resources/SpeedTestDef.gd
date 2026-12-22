class_name SpeedTestDef
extends Resource
## The first-launch speed test and the "running slow?" helper (spec section
## 21). res://data/speed_test.tres

## Each quality preset gets this long to settle, then this long to be timed (s).
@export var settle_seconds: float = 0.5
@export var measure_seconds: float = 0.75
## Aim for the monitor's refresh rate, but never more than this (fps).
@export var goal_max_fps: float = 144.0
## This share of the goal counts as hitting it.
@export_range(0.5, 1.0, 0.01) var good_enough: float = 0.95
## A better preset is tried when there's this much speed to spare (x the goal).
@export var spare_speed: float = 1.45
## ...and it's only kept if it still beats the goal by this much: the late
## game, with its fleets and floods, is busier than the sea at the start.
@export var spare_kept: float = 1.2

@export_group("Running slow?")
## Under this share of the goal for this many seconds = suggest lower settings.
@export_range(0.1, 1.0, 0.01) var slow_share: float = 0.8
@export var slow_seconds: float = 10.0


## The speed to reach on this monitor (fps).
func goal(refresh_rate: float, fps_cap: int) -> float:
	var g: float = refresh_rate if refresh_rate > 1.0 else 60.0
	if fps_cap > 0:
		g = minf(g, float(fps_cap))
	return minf(g, goal_max_fps)


## What to try after `id` ran at measured[id] fps: another preset, or &"" when
## we're done. `ids` = every preset, cheapest first.
func next_to_try(ids: Array[StringName], id: StringName, measured: Dictionary[StringName, float], goal_fps: float) -> StringName:
	var i: int = ids.find(id)
	var fps: float = measured.get(id, 0.0)
	if fps >= goal_fps * spare_speed and i + 1 < ids.size() and not measured.has(ids[i + 1]):
		return ids[i + 1]
	if fps < goal_fps * good_enough and i > 0 and not measured.has(ids[i - 1]):
		return ids[i - 1]
	return &""


## The prettiest preset that was fast enough (or the cheapest one tried).
## `start` = the preset the test began with; better ones need speed to spare.
func choose(ids: Array[StringName], measured: Dictionary[StringName, float], goal_fps: float, start: StringName) -> StringName:
	var best: StringName = &""
	for i: int in ids.size(): # cheapest first
		var id: StringName = ids[i]
		var need: float = goal_fps * (spare_kept if i > ids.find(start) else good_enough)
		if measured.has(id) and (best == &"" or measured[id] >= need):
			best = id
	return best
