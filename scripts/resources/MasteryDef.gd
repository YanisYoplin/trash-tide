class_name MasteryDef
extends Resource
## Captain's Mastery rules (data/mastery.tres). Each choice has its own
## price ladder, so trying a new specialty always costs the starting price.

@export_range(1, 100) var stops_needed: int = 30
@export_range(1, 1000) var first_cost: int = 5
@export_range(1, 1000) var cost_step: int = 3
## This many ranks earn half the possible bonus. Twice as many earn 2/3,
## three times as many earn 3/4, and so on. No runaway gains on New Ocean+.
@export_range(1, 1000) var half_bonus_rank: int = 14
@export var tracks: Array[MasteryTrackDef] = []


func find(id: StringName) -> MasteryTrackDef:
	for track: MasteryTrackDef in tracks:
		if track.id == id:
			return track
	return null


func bonus(track: MasteryTrackDef, rank: int) -> float:
	return track.bonus_limit * float(rank) / float(rank + half_bonus_rank)
