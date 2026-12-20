class_name ClearJob
extends RefCounted
## One big clear in progress (Phase 5): the circle a laser blast or a giant
## whirlpool is eating. Taking thousands of pieces in one frame would make the
## game stutter, so a job is worked off a few hundred pieces per frame.
##
## The clear grows from the middle out: `reach_share` (0..1) says how much of
## the radius may be taken so far. The owner raises it over time (the laser's
## burn, the whirlpool's spin) and calls step() every frame.
##
## Pure logic: no nodes, no autoloads, so the pace simulator and the tests
## use it too.

var center := Vector2.ZERO
var radius: float = 0.0
## Most pieces the whole job may take.
var limit: int = 1 << 30
## 0..1: how far out from the middle it may take pieces by now.
var reach_share: float = 1.0
## Pieces taken so far.
var taken: int = 0
## What it was (&"laser", &"whirlpool"...): the owner decides what that means.
var kind: StringName = &""
## The combo multiplier the haul pays with.
var combo: float = 1.0

## Cells with trash inside the circle, nearest the middle first.
var _cells := PackedInt32Array()
var _next: int = 0


func _init(field: TrashField, at: Vector2, r: float, max_pieces: int, what: StringName = &"") -> void:
	center = at
	radius = r
	limit = max_pieces
	kind = what
	field.cells_in_circle(at, r, _cells)


## Takes up to `budget` pieces (each one's type is appended to `out_types`,
## its slot key to `out_keys`). Returns how many it took this time.
func step(field: TrashField, budget: int, out_types: PackedInt32Array,
		out_keys: PackedInt32Array = PackedInt32Array()) -> int:
	var n: int = 0
	var reach: float = radius * clampf(reach_share, 0.0, 1.0)
	var slack: float = field.cell_size * 0.71
	while _next < _cells.size() and n < budget and taken < limit:
		var i: int = _cells[_next]
		var cc: Vector2 = field.cell_center(field.cell_of_index(i))
		if cc.distance_to(center) - slack > reach:
			break # the clear hasn't grown out this far yet
		var want: int = mini(budget - n, limit - taken)
		var got: int = field.take_from_cell(i, center, radius, want, out_types, out_keys)
		n += got
		taken += got
		# Fewer than asked = the cell's inside part is empty (the rest of it,
		# if any, floats outside the circle): move on.
		if got < want:
			_next += 1
	return n


## True when every cell has been worked through (or the limit is reached).
func is_done() -> bool:
	return _next >= _cells.size() or taken >= limit


## Roughly how many pieces are still to come (the cells left are counted whole).
func pieces_left(field: TrashField) -> int:
	var n: int = 0
	for k: int in range(_next, _cells.size()):
		n += field.count[_cells[k]]
	return mini(n, limit - taken)
