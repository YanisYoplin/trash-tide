extends RefCounted
## A few real pieces zip out of the water to the moving drone or boom tip.
## The machine handles the payout separately; a full pool only skips the show.

const Evolution = preload("res://scripts/systems/GearEvolution.gd")


static func show_pickup(juice: Juice, pickup: Evolution, goal: Node3D, limit: int, duration: float) -> void:
	var renderer: TrashRenderer = juice.renderer
	var field: TrashField = renderer.field
	var available: int = maxi(0, juice.free_flights() - Evolution.DEF.reserve_flights)
	for i: int in mini(available, mini(limit, pickup.keys.size())):
		var key: int = pickup.keys[i]
		var cell: int = field.cell_index_of_key(key)
		var slot: int = key % TrashField.SLOTS
		var ty: int = pickup.types[i]
		var paint: Vector2 = renderer.slot_paint(cell, slot, ty)
		var piece_scale: float = renderer.slot_scale(cell, slot, ty)
		var p: Vector2 = field.slot_position(cell, slot)
		var from: Vector3 = Vector3(p.x, field.types[ty].waterline_offset, p.y) \
				+ WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
		juice.launch_suck(ty, paint.x, paint.y, piece_scale, from, goal, Vector3.ZERO, duration)
