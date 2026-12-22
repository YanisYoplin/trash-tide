class_name DumpPlanner
extends RefCounted
## "Never trapped" (spec section 13.3, critical): before chat dumps trash,
## this checks that your boat can still get around.
##
## It flood-fills the sea from your boat's cell (a BFS: spread to every open
## neighbour, then theirs, and so on) and counts the open water you can reach,
## stopping once it has counted `cap` cells (StreamDef.min_escape_area: that's
## "plenty of room"). Then it does the same with the dump's trash added.
##   - If you can still reach as much as before (or `cap`), the dump is fine.
##   - If not, it tries the dump moved farther away (the caller made those
##     plans: `plans` 1, 2, 3...).
##   - If every spot fails, it keeps the first plan but leaves out every cell
##     of the water you could reach: then nothing you can reach gets blocked,
##     so you always have at least as much room as before. Guaranteed.
##
## A plan = the cells it lands on (`cells`) and how many pieces each gets
## (`adds`). A cell is "open" if it holds at most `pass_limit` pieces (your
## boat can plough through that many).
##
## Runs on a worker thread (Job): the game keeps going while it thinks.
## Pure: no nodes, no autoloads.

## The answer.
class Result:
	## Which plan was picked (0 = the first), or -1 = trimmed (see above).
	var choice: int = 0
	var cells := PackedInt32Array()
	var adds := PackedInt32Array()
	## Open cells reachable before / after (each counted up to the cap).
	var before: int = 0
	var after: int = 0
	## Milliseconds the check took.
	var ms: float = 0.0


## Checks `plans` in order (see the top of the file). `counts` = pieces per
## cell (TrashField.count), `size` = cells per side, `start` = the boat's cell.
static func check(counts: PackedByteArray, size: int, start: int, pass_limit: int, cap: int,
		plans_cells: Array[PackedInt32Array], plans_adds: Array[PackedInt32Array]) -> Result:
	var t0: int = Time.get_ticks_usec()
	var r := Result.new()
	var visited := PackedByteArray()
	r.before = reach(counts, size, start, pass_limit, cap, visited, true)
	for k: int in plans_cells.size():
		var with_dump: PackedByteArray = counts.duplicate()
		reserve(with_dump, plans_cells[k], plans_adds[k])
		var area: int = reach(with_dump, size, start, pass_limit, cap)
		if area >= r.before:
			r.choice = k
			r.cells = plans_cells[k]
			r.adds = plans_adds[k]
			r.after = area
			r.ms = float(Time.get_ticks_usec() - t0) / 1000.0
			return r
	# Every spot would squeeze you: keep the dump out of the water you reach.
	r.choice = -1
	if not plans_cells.is_empty():
		var cells: PackedInt32Array = plans_cells[0]
		var adds: PackedInt32Array = plans_adds[0]
		for k: int in cells.size():
			var i: int = cells[k]
			if i >= 0 and i < visited.size() and visited[i] == 0:
				r.cells.append(i)
				r.adds.append(adds[k])
	var trimmed: PackedByteArray = counts.duplicate()
	reserve(trimmed, r.cells, r.adds)
	r.after = reach(trimmed, size, start, pass_limit, cap)
	r.ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return r


## How many open cells the boat at `start` can reach, counting at most `cap`.
## With `mark` on, `visited_out` gets 1 for each cell counted.
static func reach(counts: PackedByteArray, size: int, start: int, pass_limit: int, cap: int,
		visited_out: PackedByteArray = PackedByteArray(), mark: bool = false) -> int:
	var n: int = size * size
	if start < 0 or start >= n:
		return 0
	var seen := PackedByteArray()
	seen.resize(n)
	var line := PackedInt32Array()
	line.resize(mini(cap + 8, n))
	var head: int = 0
	var tail: int = 0
	line[tail] = start
	tail += 1
	seen[start] = 1
	var area: int = 0
	while head < tail and area < cap:
		var i: int = line[head]
		head += 1
		area += 1
		var x: int = i % size
		@warning_ignore("integer_division")
		var z: int = i / size
		for d: int in 4:
			var nx: int = x + (1 if d == 0 else (-1 if d == 1 else 0))
			var nz: int = z + (1 if d == 2 else (-1 if d == 3 else 0))
			if nx < 0 or nz < 0 or nx >= size or nz >= size:
				continue
			var j: int = nz * size + nx
			if seen[j] == 1 or counts[j] > pass_limit:
				continue
			seen[j] = 1
			if tail >= line.size():
				line.resize(mini(line.size() * 2, n))
			line[tail] = j
			tail += 1
	if mark:
		visited_out.resize(n)
		# Only the cells actually counted (the line's first `area` entries).
		for k: int in area:
			visited_out[line[k]] = 1
	return area


## Include the unlanded part of an approved dump in a private planning map.
static func reserve(counts: PackedByteArray, cells: PackedInt32Array, adds: PackedInt32Array, first: int = 0) -> void:
	for k: int in range(first, cells.size()):
		var i: int = cells[k]
		if i >= 0 and i < counts.size():
			counts[i] = mini(counts[i] + adds[k], TrashField.SLOTS)


## The check, run on a worker thread. Start it with start(); poll done().
class Job:
	var counts: PackedByteArray
	var size: int = 0
	var start_cell: int = 0
	var pass_limit: int = 0
	var cap: int = 0
	var plans_cells: Array[PackedInt32Array] = []
	var plans_adds: Array[PackedInt32Array] = []
	var result: Result
	var _task: int = -1

	func start() -> void:
		_task = WorkerThreadPool.add_task(_run, false, "Dump check")

	## A world can close while a check is still in flight. Join it once.
	func join() -> void:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1

	## True once the answer is in `result` (call every frame until then).
	func done() -> bool:
		if _task < 0:
			return result != null
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		join()
		return true

	func _run() -> void:
		result = DumpPlanner.check(counts, size, start_cell, pass_limit, cap, plans_cells, plans_adds)
