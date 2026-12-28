extends SceneTree
## The pace simulator (spec section 12): a bot "average player" plays the
## game, headless and in fast-forward, with the REAL trash field, shop,
## prices and tools. It prints when each pacing milestone happens, next to its
## target, so the prices in data/upgrades/ can be tuned to the table.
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
## The late game (Phase 5) works like in the game, a bit simplified:
## - the Whirlpool and the Laser fire whenever they're recharged (the bot does
##   other things while they recharge), each at the densest spot in reach;
## - the drones fly rounds on their own while time passes;
## - with Sweeper Booms the bot "ploughs": it sails into trash a second at a
##   time while the booms clear a V in front of the bow;
## - big hauls wait in the Recycler's backlog and are paid as it crunches.
##
## Phase 5.5 adds:
## - walking: the bot walks the deck to the rail nearest each grab (hand
##   tools reach from where you stand), to the Recycler to drop trash in and
##   to the tiller before it sails (unless the Trash Seeker Autopilot sails);
## - ploughing: on the way to trash it pushes through cells thin enough for
##   its hull (BoatDef plough_max_cell), slowed to plough_speed_keep;
## - Depth Charge Racks fire both sides every reload (ChargeAim);
## - Extra Cranes share the Claw Crane's work.
##
## Uses only autoload-free classes (TrashField, Progress, Combo, CleanupTool,
## HullShape, Economy, ClearJob), so it runs as a plain script.

## Background things (Recycler, conveyor, combo timer, drones) move in steps this long (s).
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
## One vacuum use = holding the button this long on the best direction (s).
const VACUUM_BURST: float = 1.0
## Ploughing with the booms: seconds per step, headings tried, and the fewest
## pieces ahead that make it worth it.
const PLOUGH_SECONDS: float = 1.0
const PLOUGH_HEADINGS: int = 8
const PLOUGH_MIN_PIECES: int = 40
## Share of top speed while ploughing (the booms drag a bit).
const PLOUGH_SPEED_SHARE: float = 0.8
## A drone flies on average this share of its range out to a clump.
const DRONE_TRIP_SHARE: float = 0.55
## Seconds a drone spends climbing off its pad and settling back on.
const DRONE_PAD_SECONDS: float = 1.2
## A Whirlpool / Laser shot is only worth it when it would take at least
## this share of its most pieces (else the bot sails somewhere fuller).
const BIG_WORTH_SHARE: float = 0.25
## ...or this share of all the trash left, if that's less (the sea is emptying).
const BIG_WORTH_OF_LEFT: float = 0.002
## Fullest chunks in reach the bot tries aiming a big tool at.
const BIG_CANDIDATES: int = 4
## How often --verbose prints income and progress (minutes).
const REPORT_EVERY: float = 10.0
## Stop if nothing gets cleaned for this long (a bot bug, not a pacing result).
const STUCK_SECONDS: float = 1200.0
## The clean-percent milestones the report follows.
const CLEAN_MARKS: Array[float] = [90.0, 100.0]

var field := TrashField.new()
var balance: BalanceDef
var shop: ShopDef
var pace_def: PaceDef
var late: LateGameDef
var progress: Progress
var combo: Combo
var global_pace: float = 1.0
var verbose: bool = false

## Seconds played.
var t: float = 0.0
var coins: float = 0.0
## What's in the hold / on the deck pile: coin value of each piece (type value x combo).
var hold := PackedFloat32Array()
## Waiting inside the Recycler (one value per piece, oldest at q_head).
var queue := PackedFloat32Array()
var q_head: int = 0
## Big hauls waiting in the Recycler (like Recycler.bulk_pieces / bulk_value).
var bulk_pieces: int = 0
var bulk_value: float = 0.0
var crunch_timer: float = 0.0
var bulk_timer: float = 0.0
## How fast each lane hurries (like Recycler._queue_rush / _bulk_rush).
var queue_rush: float = 0.0
var bulk_rush: float = 0.0
var belt_timer: float = 0.0
var drone_timer: float = 0.0
## Seconds the drones' next round trip takes (set after each round).
var drone_trip: float = 0.0
## When each big tool (whirlpool, laser) is ready again (seconds).
var big_ready: Dictionary[StringName, float] = {}
var pos := Vector2.ZERO
var heading: float = 0.0
var start := Vector2.ZERO
var sailed: float = 0.0
var pieces: int = 0
## Pieces each hotbar tool took (tool id -> pieces), for the report.
var tool_pieces: Dictionary[StringName, int] = {}
var trips: int = 0
var sails: int = 0
var big_shots: int = 0
var drone_pieces: int = 0
var boom_pieces: int = 0
## Seconds spent ploughing with the booms, and metres sailed while doing it.
var plough_time: float = 0.0
var plough_dist: float = 0.0
# Phase 5.5: walking the deck, depth charges.
var deck_def: DeckDef
var deck_map: DeckMap
var on_deck := Vector2.ZERO  # where the player stands, boat space (x, z)
var walked: float = 0.0
var walk_seconds: float = 0.0
var charge_timer: float = 0.0
var charge_booms: int = 0
var charge_pieces: int = 0
var ploughed_sails: int = 0
var _chosen := PackedVector2Array()
var _stat_spent: float = 0.0
var tool_in_hand: StringName = &""
## Milestone id -> minute it happened.
var happened: Dictionary[StringName, float] = {}
var goal_index: int = 0
var _out: Array[Vector2i] = []
var _cells := PackedInt32Array()
var _types := PackedInt32Array()
## Pieces the circle at the last _best_big_spot holds.
var _big_spot_count: int = 0
## Set after sailing somewhere for a big tool: the next shot goes off
## whatever it would take (so the bot never sails in circles).
var _big_patience: bool = false
var _next_report: float = 0.0
var _coins_earned: float = 0.0
var _earned_at_report: float = 0.0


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
	late = load("res://data/late_game.tres") as LateGameDef
	deck_def = load("res://data/deck.tres") as DeckDef
	if balance == null or shop == null or pace_def == null or late == null or shop.starting_recycler == null \
			or deck_def == null:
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
	_board(progress.boat)
	_play(minutes * 60.0)
	_report(as_json, Time.get_ticks_msec() - started)
	quit()


# =============================================================================
# The bot
# =============================================================================

func _play(limit: float) -> void:
	var last_remaining: int = field.remaining
	var last_change: float = 0.0
	while t < limit and field.remaining > 0:
		if verbose and t >= _next_report:
			_progress_line()
		if field.remaining != last_remaining:
			last_remaining = field.remaining
			last_change = t
		elif t - last_change > STUCK_SECONDS:
			print("  (the bot is stuck at %.3f%% clean with %d pieces left: stopping)" % [field.percent_cleaned(), field.remaining])
			break
		_shop()
		_note_clean()
		if _collect(true): # the Whirlpool / Laser, whenever they're recharged
			continue
		if _sail_big(): # a big tool with nothing worth it in reach: go where it's full
			continue
		# A strong vacuum out-sucks the booms: then hose down what's in reach first.
		if _vacuum_beats_booms() and _collect(false):
			continue
		if _plough():
			continue
		if _collect(false):
			continue
		if not hold.is_empty() and not _has_conveyor():
			_deposit()
			continue
		if not hold.is_empty() and _has_conveyor() and _queue_size() > 0:
			_advance(0.25) # let the belt catch up
			continue
		if _waiting_for_big_tool():
			_advance(0.25)
			continue
		if not _sail() and not _sail_far():
			_advance(1.0) # nothing reachable: wait for coins
	_note_clean()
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
		var budget: float = _coins_earned * pace_def.stat_budget_share - _stat_spent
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
		if goal != null and (cheapest_price > goal_price * pace_def.spend_share or cheapest_price > budget):
			break
		var before: float = coins
		if not _try_buy(cheapest):
			break
		_stat_spent += before - coins
		bought_any = true
	if bought_any:
		_advance(pace_def.shop_time)


func _current_goal() -> UpgradeDef:
	while goal_index < pace_def.goal_ids.size():
		# "autopilot:2" = level 2 of the Autopilot.
		var parts: PackedStringArray = str(pace_def.goal_ids[goal_index]).split(":")
		var want: int = int(parts[1]) if parts.size() > 1 else 1
		var u: UpgradeDef = shop.find(StringName(parts[0]))
		if u != null and progress.level(u.id) < want:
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
		_board(progress.boat)
	if not happened.has(u.id):
		happened[u.id] = t / 60.0
	if verbose:
		print("  %6.2f min  bought %-22s lv %2d  for %-8s (%.2f%% clean)" % [t / 60.0, u.display_name,
				progress.level(u.id), Economy.format_big(plan.y), field.percent_cleaned()])
	return true


## Records the 90% / 100% clean marks (same ids the game uses: clean_90.0...).
func _note_clean() -> void:
	var pct: float = field.percent_cleaned()
	for m: float in CLEAN_MARKS:
		var id := StringName("clean_%s" % m)
		if happened.has(id):
			continue
		if pct >= m - 1e-9 and (m < 100.0 or field.remaining == 0):
			happened[id] = t / 60.0
			if verbose:
				print("  %6.2f min  %s%% CLEAN" % [t / 60.0, m])


## Grab something with the best tool that can. False if nothing is in reach.
## `big` = only the Whirlpool / Laser (when recharged); else only the others.
func _collect(big: bool) -> bool:
	var tools: Array[ToolDef] = []
	for s: ToolDef in progress.slots:
		if s != null and _is_big(s.kind) == big:
			tools.append(s)
	tools.sort_custom(func(a: ToolDef, b: ToolDef) -> bool: return a.tier > b.tier)
	for def: ToolDef in tools:
		var tool := CleanupTool.create(def, progress)
		if big:
			if t >= big_ready.get(def.kind, 0.0) and _big_ready_to_fire(tool) and _fire_big(tool):
				return true
			continue
		var room: int = tool.max_pieces() if def.auto_deposit else _hold_space()
		if room <= 0:
			continue
		var n: int = _use(tool, room)
		if n > 0:
			return true
	return false


static func _is_big(kind: StringName) -> bool:
	return kind == &"whirlpool" or kind == &"laser"


## True when a big tool is recharging and has trash in reach (worth waiting for).
func _waiting_for_big_tool() -> bool:
	for s: ToolDef in progress.slots:
		if s != null and _is_big(s.kind) and big_ready.get(s.kind, 0.0) > t:
			var tool := CleanupTool.create(s, progress)
			return _best_big_spot(tool) != Vector2.INF and _big_spot_count >= _big_worth(tool)
	return false


## One use of `tool`: picks targets, takes them, spends the time. Returns pieces taken.
func _use(tool: CleanupTool, room: int) -> int:
	var seg: Vector4 = HullShape.reach_segment(progress.boat, Vector3(pos.x, 0.0, pos.y), heading)
	var radius: float = HullShape.reach_radius(progress.boat, tool.reach())
	var def: ToolDef = tool.def
	var mask: int = tool.type_mask(field)
	_out.clear()
	# Hand tools reach from where you stand: grab what's in reach right here
	# first; only walk (to the rail nearest the trash) when nothing is.
	var walks: bool = not tool.reaches_from_boat() and def.area != ToolDef.Area.CONE
	if walks:
		var me: Vector2 = HullShape.to_world(on_deck, pos.x, pos.y, heading)
		_gather_with(tool, Vector4(me.x, me.y, me.x, me.y), tool.reach() + deck_def.body_radius, room, mask)
		walks = _out.is_empty()
	if _out.is_empty():
		_gather_with(tool, seg, radius, room, mask)
	if _out.is_empty() and def.area == ToolDef.Area.CONE:
		# The vacuum points from where you stand: walk to the rail nearest the
		# closest trash, then aim again.
		var near: Array[Vector2i] = []
		if field.gather_capsule(seg, radius + tool.area_radius(), 1, mask, near) > 0:
			_walk_to(_deck_spot_near(field.slot_position(near[0].x, near[0].y)))
			_gather_with(tool, seg, radius, room, mask)
	if _out.is_empty():
		return 0
	if walks:
		_walk_to(_deck_spot_near(field.slot_position(_out[0].x, _out[0].y)))
	var switch_time: float = 0.0
	if def.id != tool_in_hand:
		tool_in_hand = def.id
		switch_time = 0.3
	var weight_each: float = def.combo_weight
	var taken: int = 0
	# The vacuum and magnet fling their catch straight into the Recycler as one
	# haul (Phase 6.5), like PlayerControl._suck / _haul_pending.
	if def.kind == &"vacuum" or def.kind == &"magnet":
		var types := PackedInt32Array()
		for p: Vector2i in _out:
			var ty: int = field.remove_piece(p.x, p.y)
			if ty >= 0:
				types.append(ty)
		taken = types.size()
		_haul(types, weight_each)
		tool_pieces[def.id] = tool_pieces.get(def.id, 0) + taken
		var busy_time: float = float(taken) / maxf(tool.suction_rate(), 0.01) if def.kind == &"vacuum" \
				else maxf(tool.cooldown(), (def.strike_time + def.recover_time) * _stat(Progress.COOLDOWN_MULT, 1.0))
		_advance(pace_def.aim_time + switch_time + busy_time)
		return taken
	var m: float = combo.add(weight_each * float(_out.size()))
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
	tool_pieces[def.id] = tool_pieces.get(def.id, 0) + taken
	var time: float = pace_def.aim_time + switch_time
	if def.area == ToolDef.Area.CONE:
		time += float(taken) / maxf(tool.suction_rate(), 0.01)
	else:
		var anim: float = (def.strike_time + def.recover_time) * _stat(Progress.COOLDOWN_MULT, 1.0)
		var busy: float = maxf(tool.cooldown(), anim)
		if def.kind == &"crane":
			# Extra Cranes: the next click sends the next idle crane.
			var cranes: int = clampi(1 + int(_stat(Progress.EXTRA_CRANES, 0.0)), 1,
					maxi(progress.boat.crane_mounts.size(), 1))
			busy /= float(cranes)
		time += busy
	_advance(time)
	return taken


## Fills _out with what `tool` would take inside the capsule `seg` / `radius`.
func _gather_with(tool: CleanupTool, seg: Vector4, radius: float, room: int, mask: int) -> void:
	match tool.def.area:
		ToolDef.Area.SINGLE:
			field.gather_capsule(seg, radius, 1, mask, _out)
		ToolDef.Area.CIRCLE:
			_best_circle(tool, seg, radius, mini(room, tool.max_pieces()), mask)
		ToolDef.Area.CONE:
			_best_cone(tool, maxi(int(tool.suction_rate() * VACUUM_BURST), 1), mask)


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


## The best direction to point the vacuum from where you stand.
func _best_cone(tool: CleanupTool, limit: int, mask: int) -> void:
	var apex: Vector2 = HullShape.to_world(on_deck, pos.x, pos.y, heading)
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


# =============================================================================
# The late game (Phase 5)
# =============================================================================

## Fires the Whirlpool / Laser at the densest spot in reach. False if nothing's there.
func _fire_big(tool: CleanupTool) -> bool:
	var spot: Vector2 = _best_big_spot(tool)
	if spot == Vector2.INF:
		return false
	var job := ClearJob.new(field, spot, tool.area_radius(), tool.max_pieces(), tool.def.kind)
	_types.clear()
	while not job.is_done():
		if job.step(field, 1 << 20, _types) == 0:
			break
	if _types.is_empty():
		return false
	_haul(_types, tool.def.combo_weight)
	_big_patience = false
	big_shots += 1
	big_ready[tool.def.kind] = t + tool.cooldown()
	_advance(pace_def.aim_time + (tool.def.strike_time + tool.def.recover_time))
	return true


## Where to aim a big tool: of the few fullest 16 m chunks it can reach,
## the one whose circle (aimed at its trash's centre, pulled inside the
## reach) holds the most. Sets _big_spot_count; Vector2.INF if nothing's in reach.
func _best_big_spot(tool: CleanupTool) -> Vector2:
	var reach: float = tool.reach() + progress.boat.hull_half_length
	var half_diag: float = float(field.chunk_size) * field.cell_size * 0.71
	# The BIG_CANDIDATES fullest chunks in reach (a tiny insertion sort).
	var top_n := PackedInt32Array()
	var top_c := PackedInt32Array()
	for c: int in field.chunk_counts.size():
		var n: int = field.chunk_counts[c]
		if n == 0 or (top_n.size() == BIG_CANDIDATES and n <= top_n[top_n.size() - 1]):
			continue
		var rect: Rect2i = field.chunk_rect(c)
		if _chunk_mid(rect).distance_to(pos) > reach + half_diag:
			continue
		var at: int = top_n.size()
		while at > 0 and top_n[at - 1] < n:
			at -= 1
		top_n.insert(at, n)
		top_c.insert(at, c)
		if top_n.size() > BIG_CANDIDATES:
			top_n.resize(BIG_CANDIDATES)
			top_c.resize(BIG_CANDIDATES)
	_big_spot_count = 0
	var best_spot := Vector2.INF
	for c2: int in top_c:
		# Aim at the trash's centre of mass, and at the chunk's fullest cell
		# (scattered trash can have nothing at its centre).
		for spot: Vector2 in [_chunk_centroid(c2), _fullest_cell(c2)]:
			var off: Vector2 = spot - pos
			if off.length() > reach:
				spot = pos + off.normalized() * reach
			var got: int = _pieces_in_circle(spot, tool.area_radius())
			if got > _big_spot_count:
				_big_spot_count = got
				best_spot = spot
	return best_spot


## The middle of the cell holding the most trash in a chunk.
func _fullest_cell(chunk: int) -> Vector2:
	var rect: Rect2i = field.chunk_rect(chunk)
	var best: int = -1
	var at := Vector2i.ZERO
	for z: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var k: int = field.count[z * field.size + x]
			if k > best:
				best = k
				at = Vector2i(x, z)
	return field.cell_center(at)


## The middle of a chunk's rectangle of cells.
func _chunk_mid(rect: Rect2i) -> Vector2:
	return field.cell_center(rect.position) + Vector2(rect.size) * field.cell_size * 0.5 - Vector2.ONE * field.cell_size * 0.5


## The centre of mass of the trash in a chunk.
func _chunk_centroid(chunk: int) -> Vector2:
	var rect: Rect2i = field.chunk_rect(chunk)
	var sum := Vector2.ZERO
	var total: int = 0
	for z: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var k: int = field.count[z * field.size + x]
			if k > 0:
				sum += field.cell_center(Vector2i(x, z)) * float(k)
				total += k
	return sum / float(maxi(total, 1))


## How many pieces a circle surely holds: only cells that lie wholly inside
## are counted (cells_in_circle adds 0.71 of a cell of slack, so ask for less).
func _pieces_in_circle(at: Vector2, r: float) -> int:
	if r <= field.cell_size * 1.42:
		return 0
	field.cells_in_circle(at, r - field.cell_size * 1.42, _cells)
	var n: int = 0
	for i: int in _cells:
		n += field.count[i]
	return n


## The fewest pieces a big shot should take before the bot would rather sail
## somewhere fuller: a share of its most, less as the sea empties.
func _big_worth(tool: CleanupTool) -> int:
	return maxi(mini(int(float(tool.max_pieces()) * BIG_WORTH_SHARE), int(float(field.remaining) * BIG_WORTH_OF_LEFT)), 1)


## True when a big tool should fire now at what's in reach.
func _big_ready_to_fire(tool: CleanupTool) -> bool:
	if _best_big_spot(tool) == Vector2.INF:
		return false
	return _big_spot_count >= _big_worth(tool) or _big_patience


## With a Whirlpool / Laser and nothing worth a shot in reach: sail to the
## fullest chunk around (full and close is best) and park within reach of it.
## After that the bot fires at whatever it finds there (_big_patience).
func _sail_big() -> bool:
	var tool: CleanupTool = null
	for s: ToolDef in progress.slots:
		if s != null and _is_big(s.kind):
			var c := CleanupTool.create(s, progress)
			if tool == null or c.reach() > tool.reach():
				tool = c
	if tool == null or _big_patience:
		return false
	if _best_big_spot(tool) != Vector2.INF and _big_spot_count >= _big_worth(tool):
		return false
	var best_score: float = 0.0
	var best_chunk: int = -1
	for c2: int in field.chunk_counts.size():
		var n: int = field.chunk_counts[c2]
		if n == 0:
			continue
		var rect: Rect2i = field.chunk_rect(c2)
		var d: float = _chunk_mid(rect).distance_to(pos)
		var score: float = float(n) / (1.0 + d / 40.0)
		if score > best_score:
			best_score = score
			best_chunk = c2
	if best_chunk < 0:
		return false
	_big_patience = true
	return _park_near(_chunk_centroid(best_chunk), (tool.reach() + progress.boat.hull_half_length) * 0.6)


## Puts a big haul in the Recycler's backlog (pieces x value x combo), like BigTools.haul.
func _haul(types: PackedInt32Array, weight_each: float) -> void:
	if types.is_empty():
		return
	var m: float = combo.add(weight_each * float(types.size()))
	var value: float = 0.0
	for ty: int in types:
		value += field.types[ty].value
	bulk_pieces += types.size()
	bulk_value += value * m
	pieces += types.size()


## Sweeper Booms: sail into the trash for a second while the booms clear a V
## ahead of the bow. False when there are no booms or no trash ahead.
## True when the Vacuum Hose (if on the hotbar) pulls more pieces a second
## than the Sweeper Booms would.
func _vacuum_beats_booms() -> bool:
	var vac: ToolDef = progress.tool_of_kind(&"vacuum")
	if vac == null or not progress.slots.has(vac):
		return false
	var booms: ToolDef = progress.tool_of_kind(&"booms")
	var boom_rate: float = 0.0
	if booms != null and progress.boat.has_boom_mounts:
		boom_rate = late.boom_rate * CleanupTool.create(booms, progress).size_multiplier()
	return CleanupTool.create(vac, progress).suction_rate() > boom_rate


func _plough() -> bool:
	var def: ToolDef = progress.tool_of_kind(&"booms")
	var boat: BoatDef = progress.boat
	if def == null or not boat.has_boom_mounts:
		return false
	var tool := CleanupTool.create(def, progress)
	var ang: float = deg_to_rad(late.boom_angle_deg)
	var back: float = boat.boom_mount.x / maxf(tan(ang), 0.05)
	var reach: float = tool.reach() * tool.size_multiplier() * cos(ang) + back
	var best: int = 0
	var best_hd: float = heading
	for h: int in PLOUGH_HEADINGS:
		var hd: float = heading + TAU * float(h) / float(PLOUGH_HEADINGS)
		var apex: Vector2 = HullShape.to_world(Vector2(0.0, boat.boom_mount.z + back), pos.x, pos.y, hd)
		var fwd := Vector2(-sin(hd), -cos(hd))
		field.cells_in_cone(apex, fwd, reach, ang, _cells)
		var n: int = 0
		for i: int in _cells:
			n += field.count[i]
		if n > best:
			best = n
			best_hd = hd
	if best < PLOUGH_MIN_PIECES:
		return false
	var turn: float = absf(wrapf(best_hd - heading, -PI, PI))
	heading = best_hd
	var apex2: Vector2 = HullShape.to_world(Vector2(0.0, boat.boom_mount.z + back), pos.x, pos.y, heading)
	var fwd2 := Vector2(-sin(heading), -cos(heading))
	field.cells_in_cone(apex2, fwd2, reach, ang, _cells)
	var want: int = int(late.boom_rate * tool.size_multiplier() * PLOUGH_SECONDS)
	_types.clear()
	for i: int in _cells:
		if _types.size() >= want:
			break
		field.take_from_cell(i, apex2, INF, want - _types.size(), _types)
	boom_pieces += _types.size()
	_haul(_types, def.combo_weight)
	# Creep forward into the lane the booms just opened.
	var speed: float = boat.max_speed * _stat(Progress.SAIL_SPEED, 1.0) * pace_def.sail_speed_share * PLOUGH_SPEED_SHARE
	var foot: PackedVector2Array = HullShape.footprint(boat)
	for share: float in [1.0, 0.5, 0.25]:
		var next: Vector2 = pos + fwd2 * speed * PLOUGH_SECONDS * share
		if _fits(foot, next, heading):
			sailed += pos.distance_to(next)
			plough_dist += pos.distance_to(next)
			pos = next
			break
	plough_time += PLOUGH_SECONDS
	_advance(PLOUGH_SECONDS + turn / PI * pace_def.sail_think_time)
	return true


## Cleaner Drones: every round trip, each drone scoops a clump near the boat
## into the Recycler's backlog. Called from _advance.
func _drones(dt: float) -> void:
	var def: ToolDef = progress.tool_of_kind(&"drones")
	if def == null:
		return
	var tool := CleanupTool.create(def, progress)
	var reach: float = (tool.reach() + progress.boat.hull_half_length) * _stat(Progress.DRONE_RANGE, 1.0)
	var speed: float = late.drone_speed * _stat(Progress.DRONE_SPEED, 1.0)
	drone_timer += dt
	if drone_timer < drone_trip:
		return
	drone_timer -= drone_trip
	var count: int = clampi(roundi(_stat(Progress.DRONE_COUNT, float(late.drone_count))), 0, late.max_drones)
	var each: int = tool.max_pieces()
	field.cells_in_circle(pos, reach, _cells)
	_types.clear()
	var next: int = 0
	for _d: int in count:
		var got: int = 0
		while next < _cells.size() and got < each:
			got += field.take_from_cell(_cells[next], pos, INF, each - got, _types)
			if field.count[_cells[next]] == 0:
				next += 1
	drone_pieces += _types.size()
	# Like the real drones, they go to the nearest trash first: the next
	# round takes as long as flying out to where this one ended up and back.
	var far: float = reach * DRONE_TRIP_SHARE
	if next < _cells.size():
		far = minf(pos.distance_to(field.cell_center(field.cell_of_index(_cells[next]))), reach)
	drone_trip = 2.0 * far / maxf(speed, 0.1) + late.drone_dip_seconds + (late.drone_drop_seconds + DRONE_PAD_SECONDS) * _stat(&"drone_dispatch", 1.0)
	_haul(_types, def.combo_weight)


## Depth Charge Racks: every reload, each side lobs its barrels at the
## thickest trash on that side (ChargeAim); the blasts go to the Recycler.
## Called from _advance.
func _charges(dt: float) -> void:
	var def: ToolDef = progress.tool_of_kind(&"charges")
	var boat: BoatDef = progress.boat
	if def == null or boat.charge_mounts.is_empty():
		return
	charge_timer += dt
	var reload: float = late.charge_reload * maxf(_stat(Progress.CHARGE_RELOAD, 1.0), 0.05)
	if charge_timer < reload:
		return
	charge_timer -= reload
	var tool := CleanupTool.create(def, progress)
	var radius: float = tool.area_radius()
	var near: float = boat.waterline_half_width + late.charge_range_min + radius * 0.5
	var far: float = maxf(tool.reach(), near + 1.0)
	var barrels: int = clampi(1 + int(_stat(Progress.CHARGE_RACKS, 0.0)), 1, boat.charge_mounts.size())
	_chosen.clear()
	_types.clear()
	for s: float in [1.0, -1.0]:
		for _b: int in barrels:
			var at: Vector2 = ChargeAim.find_target(field, late, pos, heading, s, near, far, radius, _chosen)
			if at == Vector2.INF:
				break
			_chosen.append(at)
			var job := ClearJob.new(field, at, radius, tool.max_pieces(), def.kind)
			while not job.is_done():
				if job.step(field, 1 << 20, _types) == 0:
					break
			charge_booms += 1
	charge_pieces += _types.size()
	_haul(_types, def.combo_weight)


## Walk the deck to `spot` (boat space x, z).
func _walk_to(spot: Vector2) -> void:
	var d: float = on_deck.distance_to(spot)
	on_deck = spot
	if d < 0.01:
		return
	var seconds: float = d / maxf(deck_def.walk_speed * pace_def.walk_speed_share, 0.1)
	walked += d
	walk_seconds += seconds
	_advance(seconds)


## The spot on deck nearest a world point (where you'd stand to reach it).
func _deck_spot_near(world: Vector2) -> Vector2:
	var dx: float = world.x - pos.x
	var dz: float = world.y - pos.y
	var c: float = cos(heading)
	var s: float = sin(heading)
	var local := Vector2(c * dx - s * dz, s * dx + c * dz)
	var r: float = deck_def.body_radius
	var zr: Vector2 = deck_map.deck_z_range()
	var z: float = clampf(local.y, zr.x + r, zr.y - r)
	var hw: float = maxf(deck_map.deck_half_width(z) - r, 0.0)
	return Vector2(clampf(local.x, -hw, hw), z)


## A new boat: its deck map, and you start at its tiller.
func _board(boat: BoatDef) -> void:
	deck_map = BoatModels.deck_map(boat.model_builder)
	on_deck = Vector2(boat.stand_position.x, boat.stand_position.z)


## Empty the hold into the Recycler by hand (walk over, drop it in).
func _deposit() -> void:
	var r: Vector3 = progress.boat.recycler_mount
	var spot := Vector2(r.x, r.z)
	_walk_to(spot + (Vector2.ZERO - spot).limit_length(pace_def.recycler_stand_off))
	_advance(pace_def.deposit_time)
	queue.append_array(hold)
	hold.clear()
	trips += 1


## Sail to the nearest spot with trash in reach. False if there's none nearby.
func _sail() -> bool:
	var boat: BoatDef = progress.boat
	var foot: PackedVector2Array = HullShape.footprint(boat)
	var start_cell: Vector2i = field.world_to_cell(pos.x, pos.y)
	var seen: Dictionary[Vector2i, int] = {start_cell: 0}
	# Did the way here push through trash? (The hull shoves thin trash aside.)
	var trashy: Dictionary[Vector2i, bool] = {start_cell: false}
	var thin: int = maxi(field.navigable_threshold, boat.plough_max_cell)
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
	var best_trashy: bool = false
	var steps: int = 0
	while not frontier.is_empty() and steps < SAIL_SEARCH:
		var next: Array[Vector2i] = []
		steps += 1
		for c: Vector2i in frontier:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if seen.has(n) or not field.in_bounds(n) or field.count[field.index_of(n)] > thin:
					continue
				seen[n] = steps
				trashy[n] = trashy[c] or not field.is_navigable(n)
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
						best_trashy = trashy[n]
					if got >= want:
						_move_to(spot, hd, float(steps) * field.cell_size, trashy[n])
						return true
		frontier = next
	if best_count > 0:
		_move_to(best_spot, best_heading, float(best_steps) * field.cell_size, best_trashy)
		return true
	return false


## Nothing near: head for the biggest clump left (what the Sonar Ping is for),
## parking where the hull fits. False if there's nowhere to go.
func _sail_far() -> bool:
	var top: PackedVector3Array = field.clumps(1, 1)
	if top.is_empty():
		return false
	return _park_near(Vector2(top[0].x, top[0].z), 0.0)


## Sails to a spot near `goal` where the hull fits, trying rings from
## `near` m out. False if there's nowhere to park.
func _park_near(goal: Vector2, near: float) -> bool:
	var foot: PackedVector2Array = HullShape.footprint(progress.boat)
	for r: float in [near, near + 6.0, near + 12.0, near + 20.0, near + 30.0, near + 45.0, near + 60.0]:
		for k: int in 12:
			var a: float = TAU * float(k) / 12.0
			var spot: Vector2 = goal + Vector2(cos(a), sin(a)) * r
			if not field.in_bounds(field.world_to_cell(spot.x, spot.y)):
				continue
			var hd: float = atan2(-(goal - spot).x, -(goal - spot).y) if r > 0.0 else heading
			if _fits(foot, spot, hd):
				# Around the trash, not through it: a bit longer than a straight line.
				_move_to(spot, hd, pos.distance_to(spot) * 1.3)
				return true
	return false


func _fits(foot: PackedVector2Array, spot: Vector2, hd: float) -> bool:
	for p: Vector2 in foot:
		var w: Vector2 = HullShape.to_world(p, spot.x, spot.y, hd)
		if not field.is_navigable(field.world_to_cell(w.x, w.y)):
			return false
	return true


func _move_to(spot: Vector2, hd: float, distance: float, through_trash: bool = false) -> void:
	# Walk to the tiller first (the Trash Seeker Autopilot sails by itself).
	if _stat(Progress.AUTOPILOT, 0.0) < 2.0:
		var tiller: Vector3 = progress.boat.stand_position
		_walk_to(Vector2(tiller.x, tiller.z))
	var speed: float = progress.boat.max_speed * _stat(Progress.SAIL_SPEED, 1.0) * pace_def.sail_speed_share
	if through_trash:
		speed *= progress.boat.plough_speed_keep
		ploughed_sails += 1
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
	_types.clear()
	for q: Vector2i in probe:
		var ty: int = field.remove_piece(q.x, q.y)
		if ty >= 0:
			_types.append(ty)
	_haul(_types, 0.0)


# =============================================================================
# Time passing: the Recycler crunches, the belt carries, the combo runs down,
# the drones fly
# =============================================================================

func _advance(seconds: float) -> void:
	var left: float = seconds
	var rec: RecyclerDef = progress.recycler
	while left > 0.0:
		var dt: float = minf(left, STEP)
		left -= dt
		t += dt
		if combo.is_active():
			combo.tick(dt)
		_drones(dt)
		_charges(dt)
		# The belt: deck pile -> Recycler while there's room.
		if _has_conveyor() and not hold.is_empty():
			belt_timer += dt * _stat(Progress.BELT_SPEED, 1.0)
			var cap: int = rec.queue_capacity + int(_stat(Progress.HOPPER_BONUS, 0.0))
			while belt_timer >= 1.0 and not hold.is_empty() and _queue_size() < cap:
				belt_timer -= 1.0
				queue.append(hold[0])
				hold.remove_at(0)
			belt_timer = minf(belt_timer, 1.0)
		# The Recycler: two lanes side by side, and a full one hurries.
		var overclock: float = _stat(Progress.RECYCLER_SPEED, 1.0)
		var mult: float = rec.value_multiplier * _stat(Progress.RECYCLER_VALUE, 1.0)
		var rush: float = overclock / maxf(late.pay_within_seconds, 0.1)
		queue_rush = maxf(queue_rush, float(_queue_size()) * rush) if _queue_size() > 0 else 0.0
		bulk_rush = maxf(bulk_rush, float(bulk_pieces) * rush) if bulk_pieces > 0 else 0.0
		crunch_timer = crunch_timer + dt if _queue_size() > 0 else 0.0
		bulk_timer = bulk_timer + dt if bulk_pieces > 0 else 0.0
		var step: float = 1.0 / maxf(maxf(rec.process_speed * overclock, queue_rush), 0.01)
		while crunch_timer >= step and q_head < queue.size():
			crunch_timer -= step
			coins += queue[q_head] * mult
			_coins_earned += queue[q_head] * mult
			q_head += 1
		step = 1.0 / maxf(maxf(rec.process_speed * overclock, bulk_rush), 0.01)
		if bulk_pieces > 0 and bulk_timer >= step:
			var k: int = mini(int(bulk_timer / step), bulk_pieces)
			bulk_timer -= step * float(k)
			var share: float = bulk_value * float(k) / float(bulk_pieces)
			bulk_value = maxf(bulk_value - share, 0.0)
			bulk_pieces -= k
			coins += share * mult
			_coins_earned += share * mult
		if q_head > 4096:
			queue = queue.slice(q_head)
			q_head = 0


## --verbose: income and progress every REPORT_EVERY minutes.
func _progress_line() -> void:
	var per_min: float = (_coins_earned - _earned_at_report) / REPORT_EVERY
	print("  %6.2f min  ...... earning %s/min, %.2f%% clean, %s in the bank" % [t / 60.0,
			Economy.format_big(per_min), field.percent_cleaned(), Economy.format_big(coins)])
	_earned_at_report = _coins_earned
	_next_report += REPORT_EVERY * 60.0


func _queue_size() -> int:
	return queue.size() - q_head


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
	print("  late game: %d whirlpool/laser shots, drones took %d, booms took %d, %d left" % [
			big_shots, drone_pieces, boom_pieces, field.remaining])
	print("  booms: ploughed %.0f s, average %.2f m/s, %.0f pieces/s" % [plough_time,
			plough_dist / maxf(plough_time, 0.001), float(boom_pieces) / maxf(plough_time, 0.001)])
	print("  walking: %.0f m in %.0f s (%.1f%% of the game); %d sails pushed through trash" % [walked, walk_seconds,
			walk_seconds / maxf(t, 1.0) * 100.0, ploughed_sails])
	print("  depth charges: %d blasts took %d pieces" % [charge_booms, charge_pieces])
	var by_tool: PackedStringArray = []
	for id: StringName in tool_pieces:
		by_tool.append("%s %d" % [id, tool_pieces[id]])
	print("  hotbar tools took: " + ", ".join(by_tool))
	print("  coins: earned %s, %s of it on levelled stats" % [Economy.format_big(_coins_earned),
			Economy.format_big(_stat_spent)])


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
