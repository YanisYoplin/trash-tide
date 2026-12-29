class_name CreditsDef
extends Resource
## Who made Trash Tide (res://data/credits.tres). To change the credits, open
## that file in the Inspector: every job in every section is given to every
## person in `people`, in a random order that is new every time they roll.

@export var people: PackedStringArray = PackedStringArray(["YanisYoplin", "Jaishun", "Bread Dorito"])
## Another number = another mix of the names. The game picks a new one each time
## the credits roll (shuffle_again), so this one is only for tests.
@export var mix_seed: int = 5
## Between two names on one line.
@export var joiner: String = "  &  "

@export_group("Words")
## The story at the very top, one paragraph per line.
@export var opening: PackedStringArray = PackedStringArray([
	"Once there was an ocean, and on it floated one million pieces of trash.",
	"Somebody had to clean it all up. Somebody very brave, in a very leaky boat.",
	"That somebody was you.",
	"But somebody also had to MAKE all of this. That took a huge team of experts:",
])
@export var sections: Array[CreditsSection] = []
## Quiet lines near the end, one per line.
@export var closing: PackedStringArray = PackedStringArray([
	"No seagulls were harmed in the making of this game. Several were fed.",
	"All trash was put back where it belongs: in the Recycler.",
	"Thank you for cleaning the ocean. The fish say hi.",
])
@export var goodbye: String = "THE END"


## A new random mix. The credits call this every time they start.
func shuffle_again() -> void:
	mix_seed = randi_range(1, 1000000)


## Everybody, in the order they're named for job number `i` (0 = the first
## job in the credits). It's random but fair: in every little run of jobs each
## person goes first equally often. The same mix_seed gives the same order.
func names_for(i: int) -> PackedStringArray:
	var n: int = people.size()
	if n < 2:
		return people.duplicate()
	var run: int = n * 2 # each person goes first twice per run
	var rng := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	rng.seed = hash(mix_seed * 1009 + i / run)
	var firsts := PackedInt32Array()
	for k: int in run:
		firsts.append(k % n)
	for k: int in range(run - 1, 0, -1): # shuffle
		var j: int = rng.randi_range(0, k)
		var keep: int = firsts[k]
		firsts[k] = firsts[j]
		firsts[j] = keep
	# Who goes first is settled. Everybody else is drawn out of a hat.
	var first: int = firsts[i % run]
	var out := PackedStringArray([people[first]])
	var hat: PackedStringArray = people.duplicate()
	hat.remove_at(first)
	rng.seed = hash(mix_seed * 7919 + i)
	while not hat.is_empty():
		var pick: int = rng.randi_range(0, hat.size() - 1)
		out.append(hat[pick])
		hat.remove_at(pick)
	return out


func names_line(i: int) -> String:
	return joiner.join(names_for(i))


func job_count() -> int:
	var c: int = 0
	for s: CreditsSection in sections:
		c += s.jobs.size()
	return c
