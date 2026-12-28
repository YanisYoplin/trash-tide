extends RefCounted
## One aftershock. Only the band OUTSIDE the original shot is eligible, even
## if the beam hit its limit or a chat dump refilled the middle afterwards.

var radius: float
var _center: Vector2
var _inner: float
var _left: int
var _cells := PackedInt32Array()
var _next: int = 0
var _age: float = 0.0


func _init(field: TrashField, beam: ClearJob, share: float) -> void:
	_center = beam.center
	_inner = beam.radius
	radius = _inner * (1.0 + share)
	# The smaller pulse gets its own fraction of the upgraded shot capacity.
	_left = ceili(float(beam.limit) * share)
	field.cells_in_circle(_center, radius, _cells)


func is_done() -> bool:
	return _left <= 0 or _next >= _cells.size()


## Follow Juice's spreading foam ring. As with ClearJob, cells are visited
## nearest first and we resume in the same cell if the frame budget runs out.
func step(field: TrashField, delta: float, seconds: float, budget: int,
		types: PackedInt32Array, keys: PackedInt32Array) -> int:
	_age += delta
	var u: float = minf(1.0, _age / seconds) if seconds > 0.0 else 1.0
	var front: float = radius * (1.0 - pow(1.0 - u, 3.0))
	if front < _inner:
		return 0
	var margin: float = field.cell_size * sqrt(0.5) # Centre to corner.
	var n: int = 0
	while n < budget and not is_done():
		var i: int = _cells[_next]
		var d: float = field.cell_center(field.cell_of_index(i)).distance_to(_center)
		if d - margin > front and u < 1.0:
			break
		var want: int = mini(budget - n, _left)
		var got: int = 0
		if d - margin > _inner:
			got = field.take_from_cell(i, _center, radius, want, types, keys)
		elif d + margin > _inner:
			# This cell straddles the inner rim. Test both boundaries per slot.
			for slot: int in TrashField.SLOTS:
				if not field.is_slot_alive(i, slot):
					continue
				var d2: float = field.slot_position(i, slot).distance_squared_to(_center)
				if d2 <= _inner * _inner or d2 > radius * radius:
					continue
				var ty: int = field.remove_piece(i, slot)
				if ty >= 0:
					types.append(ty)
					keys.append(i * TrashField.SLOTS + slot)
					got += 1
					if got == want:
						break
		n += got
		_left -= got
		if got < want or field.count[i] == 0:
			_next += 1
	return n
