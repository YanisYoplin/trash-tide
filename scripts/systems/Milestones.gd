class_name Milestones
extends RefCounted
## Keeps track of the "% cleaned" milestones (spec section 12): which ones
## you've passed, and which reward each one unlocked.
##
## Pure data: no nodes, no autoloads (tests and the pace simulator use it).

var def: MilestonesDef
## How many milestones you've passed (they come in order).
var reached: int = 0


func _init(milestones_def: MilestonesDef) -> void:
	def = milestones_def if milestones_def != null else MilestonesDef.new()


func reset() -> void:
	reached = 0


## The ocean is now `percent` clean: puts the index of every milestone you
## just passed into `out` (usually none, sometimes several at once) and
## returns how many.
func advance(percent: float, out: PackedInt32Array) -> int:
	out.clear()
	while reached < def.milestones.size() and percent + 1e-9 >= def.milestones[reached].percent:
		out.append(reached)
		reached += 1
	return out.size()


## How many milestones there are in all.
func count() -> int:
	return def.milestones.size()


## The next milestone to aim for (null when they're all done).
func next_milestone() -> MilestoneDef:
	return def.milestones[reached] if reached < def.milestones.size() else null


func get_milestone(i: int) -> MilestoneDef:
	return def.milestones[i] if i >= 0 and i < def.milestones.size() else null


## True once a passed milestone has given this reward (e.g. &"fish").
func has_reward(reward: StringName) -> bool:
	for i: int in reached:
		if def.milestones[i].reward == reward:
			return true
	return false
