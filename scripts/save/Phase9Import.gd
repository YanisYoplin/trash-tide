extends RefCounted
## Read the other release's TTIDE save without touching live progress. Convert
## its nested records to VoyageSave's flat schema, then let the normal reader
## validate the grid, gear, cargo and counters together before applying any.

static func convert(source: Dictionary, max_side: int, version: int) -> Dictionary:
	var game: Dictionary = SaveCodec.part(source, "game")
	var field: Dictionary = SaveCodec.part(source, "field")
	var boat: Dictionary = SaveCodec.part(source, "boat")
	var machine: Dictionary = SaveCodec.part(source, "recycler")
	if not field.get("size") is int or field["size"] < 8 or field["size"] > max_side:
		return {}
	var side: int = field["size"]
	var overrides: PackedByteArray = _moved_pieces(SaveCodec.part(field, "types"), side * side * TrashField.SLOTS)
	if overrides.is_empty() or not field.get("lucky_cell") is int or not field.get("lucky_slot") is int:
		return {}
	if not game.get("levels") is Dictionary or not game.get("times") is Dictionary \
			or not game.get("skills") is PackedStringArray or not game.get("tips") is PackedStringArray:
		return {}
	var levels: Dictionary = {}
	var times: Dictionary = {}
	for key: Variant in game.levels:
		if not key is String:
			return {}
		levels[StringName(key)] = game.levels[key]
	for key: Variant in game.times:
		if not key is String:
			return {}
		times[StringName(key)] = game.times[key]
	var skills: Array[StringName] = []
	var tips: Array[StringName] = []
	for id: String in game.skills:
		skills.append(StringName(id))
	for id: String in game.tips:
		tips.append(StringName(id))
	# Each piece in the old pile was [type, paint, seed, size, combo]. Like
	# a native resume, redraw it with fresh paint but retain its exact payout.
	if not source.get("pile") is PackedFloat32Array:
		return {}
	var pile: PackedFloat32Array = source.pile
	if pile.size() % 5 != 0:
		return {}
	var hold := PackedInt32Array()
	var combos := PackedFloat32Array()
	for i: int in range(0, pile.size(), 5):
		if not is_finite(pile[i]) or pile[i] < 0.0 or pile[i] >= TrashField.NO_OVERRIDE or floorf(pile[i]) != pile[i]:
			return {}
		hold.append(int(pile[i]))
		combos.append(pile[i + 4])
	# In TTIDE the counters restart on each ocean except total play time.
	# The Recycler combines all pending pieces and their pre-multiplier value.
	return {
		"save_version": version, "timestamp": source.get("saved_at"), "day": source.get("time_of_day"),
		"size": side, "grid_override": side, "ocean_seed": field.get("seed"),
		"runs": field.get("alive"), "overrides": overrides, "lucky": Vector2i(field.lucky_cell, field.lucky_slot),
		"total": field.get("total"), "removed": field.get("removed"),
		"ocean_number": game.get("ocean"), "won": game.get("won"), "ocean_start_coins": 0.0,
		"ocean_start_pieces": 0, "ocean_time_seconds": game.get("play_time"),
		"play_time_seconds": game.get("total_play_time"), "best_combo": game.get("best_combo"),
		"coins": game.get("coins"), "lifetime_coins": game.get("lifetime_coins"),
		"pieces_collected": game.get("collected"), "pieces_recycled": game.get("recycled"),
		"golden_ducks": game.get("ducks"), "eco_points": game.get("eco"),
		"lifetime_eco_points": game.get("lifetime_eco"), "reached": game.get("milestones"),
		"levels": levels, "slots": game.get("slots"), "active_slot": game.get("slot"),
		"skills": skills, "times": times, "tips": tips, "stream": source.get("stream", {}),
		"pose": Vector3(SaveCodec.num(boat, "x", NAN), SaveCodec.num(boat, "z", NAN), SaveCodec.num(boat, "heading", NAN)),
		"changing_boat": false, "hold": hold, "hold_combo": combos, "queue": PackedInt32Array(),
		"queue_combo": PackedFloat32Array(), "bags": PackedInt32Array(), "grinder": 0, "whirlpool": 0,
		"bulk_pieces": machine.get("pieces"), "bulk_value": machine.get("value"),
		"lump_pieces": 0, "lump_coins": 0.0, "offline": {"ttide_income": SaveCodec.num(game, "income", 0.0)}
	}


## Sparse keys must be unique, ordered and inside the grid. Never silently
## drop a bad entry: a valid backup might still have the original cargo.
static func _moved_pieces(sparse: Dictionary, slots: int) -> PackedByteArray:
	if not sparse.get("keys") is PackedInt32Array or not sparse.get("types") is PackedByteArray:
		return PackedByteArray()
	var keys: PackedInt32Array = sparse["keys"]
	var types: PackedByteArray = sparse.types
	if keys.size() != types.size() or keys.size() > slots:
		return PackedByteArray()
	var last: int = -1
	for i: int in keys.size():
		if keys[i] <= last or keys[i] >= slots or types[i] == TrashField.NO_OVERRIDE:
			return PackedByteArray()
		last = keys[i]
	return SaveCodec.sparse_decode(sparse, slots, TrashField.NO_OVERRIDE)
