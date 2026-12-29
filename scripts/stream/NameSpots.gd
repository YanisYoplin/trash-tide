class_name NameSpots
extends RefCounted
## Where a viewer's name goes when the thing they sent is out of sight: pure
## maths, no nodes, so the tests can check it. ViewerNames draws the result.
## All positions are in HUD units; `area` is the part of the screen that no
## panel covers (see StreamDef, "Names at the edge of the screen").


## The clear part of the screen, under the % plaque (it ends at `ceiling`).
## With very big text little is left, so then it goes on down to the hotbar
## (`lowest`).
static func clear_area(view: Vector2, ceiling: float, lowest: float, d: StreamDef) -> Rect2:
	var side: float = view.x * d.name_edge_side
	var top: float = maxf(view.y * d.name_edge_top, ceiling)
	var bottom: float = view.y * (1.0 - d.name_edge_bottom)
	if bottom - top < view.y * d.name_edge_tight:
		bottom = maxf(bottom, lowest)
	return Rect2(side, top, maxf(view.x - side * 2.0, 1.0), maxf(bottom - top, 1.0))


## `area` made smaller so a name of this half size fits inside it completely.
static func room_for(half: Vector2, area: Rect2) -> Rect2:
	var fit: Vector2 = half.min(area.size * 0.5)
	return Rect2(area.position + fit, area.size - fit * 2.0)


## Can a name of this half size be at `at` without touching the first `count`
## of these blocks (panels and other names, with the space to leave included)?
static func is_clear(at: Vector2, half: Vector2, blocks: Array[Rect2], count: int) -> bool:
	for k: int in count:
		var b: Rect2 = blocks[k].grow_individual(half.x - 0.01, half.y - 0.01, half.x - 0.01, half.y - 0.01)
		if b.has_point(at):
			return false
	return true


## The clear spot nearest to `at`, or Vector2.INF if there is none in `room`.
## The nearest clear spot always lines up with an edge of a block (or with
## `at` itself), so only those places need trying.
static func nearest_clear(at: Vector2, half: Vector2, blocks: Array[Rect2], count: int, room: Rect2) -> Vector2:
	if is_clear(at, half, blocks, count):
		return at
	var inside: Rect2 = room.grow(0.5)
	var place := Vector2.INF
	var best: float = INF
	for i: int in range(-1, count * 2):
		var x: float = at.x
		if i >= 0:
			var bx: Rect2 = blocks[i >> 1]
			x = bx.position.x - half.x if i & 1 == 0 else bx.end.x + half.x
		if absf(x - at.x) >= best or x < inside.position.x or x > inside.end.x:
			continue
		for j: int in range(-1, count * 2):
			var y: float = at.y
			if j >= 0:
				var by: Rect2 = blocks[j >> 1]
				y = by.position.y - half.y if j & 1 == 0 else by.end.y + half.y
			var spot := Vector2(x, y)
			var far: float = spot.distance_to(at)
			if far < best and inside.has_point(spot) and is_clear(spot, half, blocks, count):
				best = far
				place = spot
	return place


## Which way to turn for something behind you: -1 = left, 1 = right. It only
## changes its mind once the thing is clearly on the other side, so a name
## doesn't jump from edge to edge. `local` = the spot as the camera sees it
## (+X right, -Z ahead); `was` = the last answer (0 = none yet).
static func turn_side(local: Vector3, was: float) -> float:
	if was != 0.0 and absf(local.x) < absf(local.z) * 0.2:
		return was
	return 1.0 if local.x >= 0.0 else -1.0
