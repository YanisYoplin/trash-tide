extends SceneTree
## The pace simulator (spec section 12): a bot "average player" plays the
## start of the game, headless and in fast-forward, with the REAL trash field,
## shop, prices and tools. It prints when each pacing milestone happens, next
## to its target, so the prices in data/upgrades/ can be tuned to the table.
##
## Run from the project folder:
##   godot --headless --path . --script res://tools/pace_sim.gd
## Options (after "--"): --minutes=60  --pace=1.0  --verbose  --json
## (--verbose lists every purchase; --json prints one machine-readable line.)
##
## The bot: it saves up for the big goals in data/pace.tres (goal_ids, in
## order) and buys cheap upgrades on the way when they cost less than
## spend_share of the goal's price. It grabs with its best tool, deposits when
## the hold is full, and sails to the nearest reachable trash when nothing is
## in reach. Timings come from the PaceDef "average player" numbers.
##
## Uses only autoload-free classes (TrashField, Progress, Combo, CleanupTool,
## HullShape, Economy), so it runs as a plain script.

## Background things (Recycler, conveyor, combo timer) move in steps this long (s).
const STEP: float = 0.05
## How far the bot looks for somewhere new to sail (cells).
const SAIL_SEARCH: int = 90
## Candidate aim spots tried for an area tool (the bot aims at the densest).
const AIM_SPOTS: int = 24
## A few headings tried when parking the boat next to new trash.
const PARK_HEADINGS: int = 8
## A sail is worth it when it brings at least this many pieces into reach (more if the hold is big).
const MIN_SAIL_PIECES: int = 4
const MAX_SAIL_PIECES: int = 30

var field := TrashField.new()
var balance: BalanceDef
var shop: ShopDef
var pace_def: PaceDef
var recycler: RecyclerDef
var progress: Progress
var combo: Combo
var global_pace: float = 1.0
var verbose: bool = false

## Seconds played.
var t: float = 0.0
var coins: float = 0.0
## What's in the hold / on the deck pile: coin value of each piece (type value x combo).
var hold := PackedFloat32Array()
## Waiting inside the Recycler.
var queue := PackedFloat32Array()
var crunch_timer: float = 0.0
var belt_timer: float = 0.0
var pos := Vector2.ZERO
var heading: float = 0.0
var start := Vector2.ZERO
var sailed: float = 0.0
var pieces: int = 0
var trips: int = 0
var sails: int = 0
var tool_in_hand: StringName = &""
## Milestone id -> minute it happened.
var happened: Dictionary[StringName, float] = {}
var goal_index: int = 0
var _out: Array[Vector2i] = []


func _initialize() -> void:
	var minutes: float = -1.0
	var as_json: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			minutes = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--pace="):
			global_pace = arg.get_slice("=", 1).to_float()
		elif arg == "--verbose":
			verbose = true
		elif arg == "--json":
			as_json = true
	balance = load("res://data/balance.tres") as BalanceDef
	shop = load("res://data/shop.tres") as ShopDef
	pace_def = load("res://data/pace.tres") as PaceDef
	recycler = load("res://data/recyclers/rusty_compactor.tres") as RecyclerDef
	if balance == null or shop == null or pace_def == null or recycler == null:
		push_error("pace_sim: data files missing (run tools/make_default_data.gd).")
		quit(1)
		return
	if minutes <= 0.0:
		minutes = pace_def.sim_minutes
	global_pace *= balance.global_pace
	var started: int = Time.get_ticks_msec()
	field.generate(balance)
	progress = Progress.new(shop)
	combo = Combo.new(balance)
	_play(minutes * 60.0)
	_report(as_json, Time.get_ticks_msec() - started)
	quit()


# =============================================================================
# The bot
# =============================================================================

func _play(limit: float) -> void:
	while t < limit:
		_shop()
		if _collect():
			continue
		if not hold.is_empty() and not _has_conveyor():
			_deposit()
			continue
		if not hold.is_empty() and _has_conveyor() and not queue.is_empty():
			_advance(0.25) # let the belt catch up
			continue
		if not _sail():
			_advance(1.0) # nothing reachable: wait for coins
	# Pieces still waiting are not counted.


## Shopping: the next goal if affordable, else cheap upgrades on the way.
func _shop() -> void:
	var bought_any: bool = false
	while true:
		var goal: UpgradeDef = _current_goal()
		if goal != null and _try_buy(goal):
			bought_any = true
			continue
		var goal_price: float = Progress.price(goal, progress.level(goal.id), 1, global_pace) if goal != null else INF
		var cheapest: UpgradeDef = null
		var cheapest_price: float = INF
		for u: UpgradeDef in shop.upgrades:
			if u == goal or progress.is_maxed(u) or u.is_one_time():
				continue
			if not progress.is_unlocked(u, field.percent_cleaned()):
				continue
			if u.stat == Progress.BELT_SPEED and not _has_conveyor():
				continue
			var p: float = Progress.price(u, progress.level(u.id), 1, global_pace)
			if p < cheapest_price:
				cheapest_price = p
				cheapest = u
		if cheapest == null or cheapest_price > coins:
			break
		if goal != null and cheapest_price > goal_price * pace_def.spend_share:
			break
		if not _try_buy(cheapest):
			break
		bought_any = true
	if bought_any:
		_advance(pace_def.shop_time)


func _current_goal() -> UpgradeDef:
	while goal_index < pace_def.goal_ids.size():
		var u: UpgradeDef = shop.find(pace_def.goal_ids[goal_index])
		if u != null and progress.level(u.id) == 0:
			return u
		goal_index += 1
	return null


func _try_buy(u: UpgradeDef) -> bool:
	if not progress.is_unlocked(u, field.percent_cleaned()):
		return false
	var plan: Vector2 = progress.plan(u, 1, coins, global_pace)
	if int(plan.x) <= 0:
		return false
	coins -= plan.y
	var boat_before: BoatDef = progress.boat
	progress.apply(u, int(plan.x))
	if progress.boat != boat_before:
		_park_new_boat()
	if not happened.has(u.id):
		happened[u.id] = t / 60.0
	if verbose:
		print("  %6.2f min  bought %-20s lv %2d  for %s" % [t / 60.0, u.display_name,
				progress.level(u.id), Economy.format_big(plan.y)])
	return true


## Grab something with the best tool that can. False if nothing is in reach.
func _collect() -> bool:
	var tools: Array[ToolDef] = []
	for s: ToolDef in progress.slots:
		if s != null:
			tools.append(s)
	tools.sort_custom(func(a: ToolDef, b: ToolDef) -> bool: return a.tier > b.tier)
	for def: ToolDef in tools:
		var tool := CleanupTool.create(def, progress)
		var room: int = tool.max_pieces() if def.auto_deposit else _hold_space()
		if room <= 0:
			continue
		var n: int = _use(tool, room)
		if n > 0:
			return true
	return false


## One use of `tool`: picks targets, takes them, spends the time. Returns pieces taken.
func _use(tool: CleanupTool, room: int) -> int:
	var seg: Vector4 = HullShape.reach_segment(progress.boat, Vector3(pos.x, 0.0, pos.y), heading)
	var radius: float = HullShape.reach_radius(progress.boat, tool.reach())
	var def: ToolDef = tool.def
	var mask: int = tool.type_mask(field)
	_out.clear()
	match def.area:
		ToolDef.Area.SINGLE:
			field.gather_capsule(seg, radius, 1, mask, _out)
		ToolDef.Area.CIRCLE:
			_best_circle(tool, seg, radius, mini(room, tool.max_pieces()), mask)
		ToolDef.Area.CONE:
			_best_cone(tool, mini(room, 24), mask)
	if _out.is_empty():
		return 0
	var switch_time: float = 0.0
	if def.id != tool_in_hand:
		tool_in_hand = def.id
		switch_time = 0.3
	var weight_each: float = def.combo_weight
	var m: float = combo.add(weight_each * float(_out.size()))
	var taken: int = 0
	for p: Vector2i in _out:
		var ty: int = field.remove_piece(p.x, p.y)
		if ty < 0:
			continue
		var v: float = field.types[ty].value * m
		if def.auto_deposit:
			queue.append(v)
		else:
			hold.append(v)
		taken += 1
	pieces += taken
	var time: float = pace_def.aim_time + switch_time
	if def.area == ToolDef.Area.CONE:
		time += tool.cooldown() * float(taken)
	else:
		var anim: float = (def.strike_time + def.recover_time) * _stat(Progress.COOLDOWN_MULT, 1.0)
		time += maxf(tool.cooldown(), anim)
	_advance(time)
	return taken


## The densest circle the tool can land in (the bot aims well).
func _best_circle(tool: CleanupTool, seg: Vector4, radius: float, limit: int, mask: int) -> void:
	# Like a player: aim at the clumps. Try a circle on each of the nearest
	# pieces (pulled back inside the reach line, as the game does) and keep
	# the one that catches the most.
	var r: float = tool.area_radius()
	var candidates: Array[Vector2i] = []
	field.gather_capsule(seg, radius + r, AIM_SPOTS, mask, candidates)
	var best: int = 0
	var best_spot := Vector2.INF
	var probe: Array[Vector2i] = []
	for c: Vector2i in candidates:
		var spot: Vector2 = HullShape.clamp_to_reach(field.slot_position(c.x, c.y), seg, radius)
		var n: int = field.gather_capsule(Vector4(spot.x, spot.y, spot.x, spot.y), r, limit, mask, probe)
		if n > best:
			best = n
			best_spot = spot
	if best > 0:
		field.gather_capsule(Vector4(best_spot.x, best_spot.y, best_spot.x, best_spot.y), r, limit, mask, _out)


## The best direction to point the vacuum.
func _best_cone(tool: CleanupTool, limit: int, mask: int) -> void:
	var stand: Vector3 = progress.boat.stand_position
	var apex: Vector2 = HullShape.to_world(Vector2(stand.x, stand.z), pos.x, pos.y, heading)
	var best: int = 0
	var best_dir := Vector2.ZERO
	var probe: Array[Vector2i] = []
	var half: float = deg_to_rad(tool.def.cone_half_angle_deg)
	for i: int in 12:
		var ang: float = TAU * float(i) / 12.0
		var dir := Vector2(cos(ang), sin(ang))
		var n: int = field.gather_cone(apex, dir, tool.area_radius(), half, limit, mask, probe)
		if n > best:
			best = n
			best_dir = dir
	if best > 0:
		field.gather_cone(apex, best_dir, tool.area_radius(), half, limit, mask, _out)


## Empty the hold into the Recycler by hand.
func _deposit() -> void:
	_advance(pace_def.deposit_trip_time)
	queue.append_array(hold)
	hold.clear()
	trips += 1


## Sail to the nearest spot with trash in reach. False if there's none nearby.
func _sail() -> bool:
	var boat: BoatDef = progress.boat
	var foot: PackedVector2Array = HullShape.footprint(boat)
	var start_cell: Vector2i = field.world_to_cell(pos.x, pos.y)
	var seen: Dictionary[Vector2i, int] = {start_cell: 0}
	var frontier: Array[Vector2i] = [start_cell]
	var best_reach: float = 0.0
	for s: ToolDef in progress.slots:
		if s != null:
			best_reach = maxf(best_reach, CleanupTool.create(s, progress).reach())
	var radius: float = HullShape.reach_radius(boat, best_reach) * 0.9
	# Worth the trip: enough to fill the hold (or a few tool uses), not one piece.
	var want: int = clampi(_hold_space() if not _has_conveyor() else 30, MIN_SAIL_PIECES, MAX_SAIL_PIECES)
	var best_count: int = 0
	var best_spot := Vector2.ZERO
	var best_heading: float = 0.0
	var best_steps: int = 0
	var steps: int = 0
	while not frontier.is_empty() and steps < SAIL_SEARCH:
		var next: Array[Vector2i] = []
		steps += 1
		for c: Vector2i in frontier:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if seen.has(n) or not field.in_bounds(n) or not field.is_navigable(n):
					continue
				seen[n] = steps
				next.append(n)
				var spot: Vector2 = field.cell_center(n)
				for h: int in PARK_HEADINGS:
					var hd: float = TAU * float(h) / float(PARK_HEADINGS)
					if not _fits(foot, spot, hd):
						continue
					var seg: Vector4 = HullShape.reach_segment(boat, Vector3(spot.x, 0.0, spot.y), hd)
					if not field.has_any_capsule(seg, radius, -1):
						continue
					var got: int = field.gather_capsule(seg, radius, want, -1, _out)
					if got > best_count:
						best_count = got
						best_spot = spot
						best_heading = hd
						best_steps = steps
					if got >= want:
						_move_to(spot, hd, float(steps) * field.cell_size)
						return true
		frontier = next
	if best_count > 0:
		_move_to(best_spot, best_heading, float(best_steps) * field.cell_size)
		return true
	return false


func _fits(foot: PackedVector2Array, spot: Vector2, hd: float) -> bool:
	for p: Vector2 in foot:
		var w: Vector2 = HullShape.to_world(p, spot.x, spot.y, hd)
		if not field.is_navigable(field.world_to_cell(w.x, w.y)):
			return false
	return true


func _move_to(spot: Vector2, hd: float, distance: float) -> void:
	var speed: float = progress.boat.max_speed * _stat(Progress.SAIL_SPEED, 1.0) * pace_def.sail_speed_share
	_advance(pace_def.sail_think_time + distance / maxf(speed, 0.1))
	pos = spot
	heading = hd
	sailed += distance
	sails += 1
	if not happened.has(&"first_sail") and pos.distance_to(start) >= pace_def.first_sail_distance:
		happened[&"first_sail"] = t / 60.0
		if verbose:
			print("  %6.2f min  first sail (%.1f m out)" % [t / 60.0, pos.distance_to(start)])


## A new, bigger boat: trash under the new hull is cleared and paid for (like in the game).
func _park_new_boat() -> void:
	var probe: Array[Vector2i] = []
	field.gather_capsule(HullShape.hull_segment(progress.boat, Vector3(pos.x, 0.0, pos.y), heading),
			HullShape.hull_clear_radius(progress.boat), 100000, -1, probe)
	for q: Vector2i in probe:
		var ty: int = field.remove_piece(q.x, q.y)
		if ty >= 0:
			queue.append(field.types[ty].value)


# =============================================================================
# Time passing: the Recycler crunches, the belt carries, the combo runs down
# =============================================================================

func _advance(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		var dt: float = minf(left, STEP)
		left -= dt
		t += dt
		if combo.is_active():
			combo.tick(dt)
		# The belt: deck pile -> Recycler while there's room.
		if _has_conveyor() and not hold.is_empty():
			belt_timer += dt * _stat(Progress.BELT_SPEED, 1.0)
			var cap: int = recycler.queue_capacity + int(_stat(Progress.HOPPER_BONUS, 0.0))
			while belt_timer >= 1.0 and not hold.is_empty() and queue.size() < cap:
				belt_timer -= 1.0
				queue.append(hold[0])
				hold.remove_at(0)
			belt_timer = minf(belt_timer, 1.0)
		# The Recycler.
		if queue.is_empty():
			crunch_timer = 0.0
			continue
		crunch_timer += dt
		var step: float = 1.0 / maxf(recycler.process_speed * _stat(Progress.RECYCLER_SPEED, 1.0), 0.01)
		var mult: float = recycler.value_multiplier * _stat(Progress.RECYCLER_VALUE, 1.0)
		while crunch_timer >= step and not queue.is_empty():
			crunch_timer -= step
			coins += queue[0] * mult
			queue.remove_at(0)


func _hold_space() -> int:
	var cap: int = maxi(int(_stat(Progress.HOLD_CAPACITY, float(balance.starting_hold_capacity))), 1)
	return maxi(cap - hold.size(), 0)


func _has_conveyor() -> bool:
	return _stat(Progress.CONVEYOR, 0.0) >= 1.0


func _stat(stat_name: StringName, fallback: float) -> float:
	return progress.stat(stat_name, fallback)


# =============================================================================
# The report
# =============================================================================

func _report(as_json: bool, ms: int) -> void:
	if as_json:
		var row: Dictionary = {}
		for id: StringName in happened:
			row[str(id)] = snappedf(happened[id], 0.01)
		print("PACE_JSON " + JSON.stringify(row))
		return
	print("")
	print("Pace simulator: %.0f minutes played in %.1f s (global pace %.2f)" % [t / 60.0, ms / 1000.0, global_pace])
	print("  %-18s %8s %8s %8s" % ["milestone", "target", "bot", "off by"])
	for i: int in pace_def.target_ids.size():
		var id: StringName = pace_def.target_ids[i]
		var want: float = pace_def.target_minutes[i] if i < pace_def.target_minutes.size() else 0.0
		var label: String = pace_def.target_labels[i] if i < pace_def.target_labels.size() else str(id)
		if happened.has(id):
			var got: float = happened[id]
			print("  %-18s %8s %8s %+7.0f%%" % [label, _clock(want), _clock(got), (got / maxf(want, 0.01) - 1.0) * 100.0])
		else:
			print("  %-18s %8s %8s" % [label, _clock(want), "never"])
	print("  other buys: " + ", ".join(_other_buys()))
	print("  pieces %d (%.3f%% of the ocean), trips %d, sails %d (%.0f m), coins left %s, hold %d" % [
			pieces, field.percent_cleaned(), trips, sails, sailed, Economy.format_big(coins),
			int(_stat(Progress.HOLD_CAPACITY, 1.0))])


func _other_buys() -> PackedStringArray:
	var out := PackedStringArray()
	for u: UpgradeDef in shop.upgrades:
		var lv: int = progress.level(u.id)
		if lv > 0 and not pace_def.target_ids.has(u.id):
			out.append("%s %s" % [u.display_name, "" if u.is_one_time() else str(lv)])
	return out


static func _clock(minutes: float) -> String:
	var s: int = roundi(minutes * 60.0)
	return "%d:%02d" % [floori(float(s) / 60.0), s % 60]
