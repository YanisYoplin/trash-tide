class_name GearEvolution
extends RefCounted
## Read only the actual shop levels, never a skill multiplier. Existing voyages
## and New Ocean+ automatically get the same evolutions without a save flag.

const Rules = preload("res://scripts/resources/GearEvolutionDef.gd")
const DEF: Rules = preload("res://data/evolutions.tres")

# The first entry is the machine itself. The rest are its dedicated upgrades.
const CRANE: Array[StringName] = [&"claw_crane", &"claw_size", &"extra_crane"]
const CHARGES: Array[StringName] = [&"depth_charges", &"charge_radius", &"charge_reload", &"charge_racks"]
const BOOMS: Array[StringName] = [&"sweeper_booms", &"boom_size"]
const DRONES: Array[StringName] = [&"cleaner_drones", &"drone_count", &"drone_speed", &"drone_range"]

# Scratch space for one bonus catch. Each machine reuses its own copy.
var types := PackedInt32Array()
var keys := PackedInt32Array()
var _cells := PackedInt32Array()


static func active(group: Array[StringName], p: Progress) -> bool:
	if p == null or group.is_empty():
		return false
	for id: StringName in group:
		var u: UpgradeDef = p.shop.find(id)
		if u == null or not p.is_maxed(u):
			return false
	return true


static func hint(id: StringName, p: Progress) -> String:
	if id in CRANE:
		return "Magnetic Sweep: pulls extra metal." if active(CRANE, p) else "Max Mega Pincher + Extra Crane to unlock Magnetic Sweep."
	if id in CHARGES:
		return "Undertow: blasts leave a vortex." if active(CHARGES, p) else "Max Bigger Badaboom, Reload Speed + Extra Racks to unlock Undertow."
	if id in BOOMS:
		return "Twin Jets: scoop beyond both tips." if active(BOOMS, p) else "Max Longer Booms to unlock Twin Jets."
	if id in DRONES:
		return "Tractor Beams: scoop on the way back." if active(DRONES, p) else "Max Bring a Friend, Angry Bees + Long Leash to unlock Tractor Beams."
	return ""


## For jets and tractor beams. Always start fresh, including on an empty sea.
func scoop(field: TrashField, at: Vector2, radius: float, limit: int) -> int:
	types.clear()
	keys.clear()
	field.cells_in_circle(at, radius, _cells)
	for i: int in _cells:
		if types.size() >= limit:
			break
		field.take_from_cell(i, at, radius, limit - types.size(), types, keys)
	return types.size()


## Only look after the regular claw has taken its pick. Stop at the limit,
## rather than sorting every individual piece in a large patch of metal.
func sweep_metal(field: TrashField, at: Vector2, radius: float) -> int:
	types.clear()
	keys.clear()
	field.cells_in_circle(at, radius, _cells)
	var mask: int = field.metal_mask()
	var reach_squared: float = radius * radius
	for i: int in _cells:
		var bits: int = field.alive[i]
		for slot: int in TrashField.SLOTS:
			if (bits >> slot) & 1 == 0 or (mask >> field.slot_type(i, slot)) & 1 == 0:
				continue
			if field.slot_position(i, slot).distance_squared_to(at) > reach_squared:
				continue
			var ty: int = field.remove_piece(i, slot)
			if ty >= 0:
				types.append(ty)
				keys.append(i * TrashField.SLOTS + slot)
			if types.size() >= DEF.magnet_limit:
				return types.size()
	return types.size()
