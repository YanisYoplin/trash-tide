class_name CreditsDef
extends Resource
## Who made Trash Tide (res://data/credits.tres). To change the credits, open
## that file in the Inspector: every job in every section is given to every
## person in `people`, and who comes first is mixed up along the way.

@export var people: PackedStringArray = PackedStringArray(["YanisYoplin", "Jaishun"])
## Another number = another mix of who comes first.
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


## Everybody, in the order they're named for job number `i` (0 = the first
## job in the credits). It looks random but it's fair: in every little run of
## jobs each person goes first equally often, and it's the same every time.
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
	var first: int = firsts[i % run]
	var out := PackedStringArray()
	for k: int in n:
		out.append(people[(first + k) % n])
	return out


func names_line(i: int) -> String:
	return joiner.join(names_for(i))


func job_count() -> int:
	var c: int = 0
	for s: CreditsSection in sections:
		c += s.jobs.size()
	return c
