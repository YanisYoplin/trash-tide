class_name Recycler
extends Node3D
## The chunky machine on deck that turns trash into coins (spec section 8.1).
##
## Deposited pieces drop into its hopper and wait in a queue. It crunches
## process_speed() pieces per second; each one pays
##   Economy.coins_for_piece(type, value_multiplier(), skills, combo)
## where combo is the multiplier the piece was grabbed at. Shop upgrades
## (Recycler Overclock, Premium Sorting, Bigger Hopper) make it faster,
## pay more, and hold more for the conveyor, and coins pop out of the chute
## (EventBus.piece_recycled). Two sea-chart tricks live here: Coin Fountain
## (a lucky crunch pays extra) and Golden Grinder (every 50th crunch pays a
## jackpot). It squashes, pulses and hums while it works. Squash/hum run on
## the 60 Hz physics tick, so physics interpolation keeps the machine glued
## to the bobbing boat.
##
## Phase 5: you can buy bigger models (set_model): Shredder, Steam Recycler,
## Plasma Recycler and the Black Hole Recycler. Each has its own look, a part
## that spins while it works and its own speed and value. Big tools (drones,
## booms, the whirlpool, the laser) hand over whole hauls at once
## (accept_bulk); when the machine runs that fast it pays in lumps a few
## times a second (EventBus.bulk_recycled) instead of one popup per piece.
##
## Two lanes: pieces from your hands, belt and cranes wait in `queue`, big
## hauls (vacuum, magnet, drones...) in `bulk_pieces`. Both are crunched at the
## same time, so neither can hold up the other, and a lane with too much in it
## hurries: everything is paid within about late.pay_within_seconds.

const CORE_SHADER: Shader = preload("res://shaders/recycler_core.gdshader")
const BLACK_HOLE_SHADER: Shader = preload("res://shaders/black_hole.gdshader")
## Both springs are tuned for the game's 60 Hz physics tick. A longer step
## can make a spring gain energy instead of settling.
const MAX_SPRING_STEP: float = 1.0 / 60.0
## How springy the squash is (wobbles per second) and how fast it settles.
const SQUASH_FREQUENCY: float = 3.2
const SQUASH_DAMPING: float = 0.32
## Gentle idle "breathing" and the faster working rumble (fraction of size).
const HUM_IDLE: float = 0.006
const HUM_BUSY: float = 0.014
## Steam puffs (Steam Recycler): size, how long each lives, how often.
const PUFF_SIZE: float = 0.36
const PUFF_LIFE: float = 1.1
const PUFF_GAP: float = 0.32
## A new model pops in: it grows from this size with a springy overshoot.
const POP_START: float = 0.2

var def: RecyclerDef
var feel: FeelDef
var types: Array[TrashType] = []
## The numbers behind Coin Fountain and Golden Grinder.
var perks: PerksDef
## Lump payouts and the bulk intake (Phase 5).
var late: LateGameDef
## Crunches since the last Golden Grinder payout.
var grinder_count: int = 0
var _rng := RandomNumberGenerator.new()
## Pieces waiting to be crunched (trash type indices).
var queue := PackedInt32Array()
## The combo multiplier each waiting piece was grabbed at.
var queue_combo := PackedFloat32Array()
## Big hauls waiting (counted, not listed): pieces and what they're worth
## before the machine's own multiplier.
var bulk_pieces: int = 0
var bulk_value: float = 0.0
# These are parts of the amounts above and below, NOT extra money. They're
# just for the meter. Saved bulk totals don't have a breakdown, so never
# guess a bonus for hauls that were already in the machine on Continue.
var _bulk_combo: float = 0.0
var _lump_combo: float = 0.0
# The deck stores combo x CRIT as one number. A plain x3.3 and a lucky
# x1.1 can look identical, so remember the lucky catches while in transit.
var _crit_factor: float = 1.0
var _crit_product: float = 1.0
var _crit_catches: Dictionary[Vector2, Vector2] = {}

var _layout: RecyclerModels.Layout
var _body: MeshInstance3D
var _core: MeshInstance3D
var _core_mat: ShaderMaterial
var _spinner: MeshInstance3D
var _spin_angle: float = 0.0
var _timer: float = 0.0
var _bulk_timer: float = 0.0
# The speed each lane hurries at (pieces/s; 0 = its normal speed is enough).
var _queue_rush: float = 0.0
var _bulk_rush: float = 0.0
var _squash: float = 0.0
var _squash_vel: float = 0.0
var _pulse: float = 0.0
var _hum_phase: float = 0.0
var _highlight: float = 0.0
var _highlight_goal: float = 0.0
var _highlight_color := Vector3.ONE
var _pop: float = 1.0
var _pop_vel: float = 0.0
# Lumps: pieces and coins crunched since the last payout.
var _lump_pieces: int = 0
var _lump_coins: float = 0.0
var _lump_timer: float = 0.0
var _lump_grinder: bool = false
# Steam puffs.
var _puff_timer: float = 0.0


func setup(recycler_def: RecyclerDef, game_feel: FeelDef, trash_types: Array[TrashType],
		perks_def: PerksDef = null, late_def: LateGameDef = null) -> void:
	perks = perks_def if perks_def != null else PerksDef.new()
	late = late_def if late_def != null else LateGameDef.new()
	_rng.randomize()
	feel = game_feel
	types = trash_types
	add_to_group(&"recycler")
	EventBus.perk_triggered.connect(_on_perk)
	EventBus.combo_changed.connect(_finish_crit)
	EventBus.trash_collected.connect(_remember_crit)
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.material_override = ToonMaterials.toon_outlined()
	add_child(_body)
	_core_mat = ShaderMaterial.new()
	_core = MeshInstance3D.new()
	_core.name = "Core"
	_core.material_override = _core_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_spinner = MeshInstance3D.new()
	_spinner.name = "Spinner"
	_spinner.material_override = ToonMaterials.toon_outlined()
	add_child(_spinner)
	var hc: Color = feel.hover_outline_color.srgb_to_linear()
	_highlight_color = Vector3(hc.r, hc.g, hc.b)
	_apply_model(recycler_def)


## Swaps in a different machine (a bigger model you bought). It pops into
## place with a springy bounce; anything waiting inside stays inside.
## The space the Recycler takes up on deck (boat space), so you walk around it.
func deck_box() -> AABB:
	var box := AABB(Vector3(-0.25, 0.0, -0.2), Vector3(0.5, 0.45, 0.4))
	if _body != null and _body.mesh != null:
		box = _body.transform * _body.mesh.get_aabb()
	return Transform3D(transform.basis.orthonormalized(), position) * box


func set_model(next: RecyclerDef) -> void:
	if next == null or next == def:
		return
	_apply_model(next)
	_pop = POP_START
	_pop_vel = 0.0
	_pulse = 1.0


func _apply_model(next: RecyclerDef) -> void:
	def = next
	_layout = RecyclerModels.layout(def.model_builder)
	_body.mesh = RecyclerModels.build_body(def.model_builder)
	_core.mesh = RecyclerModels.build_core(def.model_builder)
	_core.position = _layout.core_center
	_core_mat.shader = BLACK_HOLE_SHADER if _layout.spaghetti else CORE_SHADER
	_core_mat.set_shader_parameter(&"pulse_boost", feel.recycler_glow_boost)
	_core_mat.set_shader_parameter(&"core_color", _layout.core_color)
	_core_mat.set_shader_parameter(&"core_hot", _layout.core_hot)
	_spinner.mesh = RecyclerModels.build_spinner(def.model_builder)
	_spinner.visible = _spinner.mesh != null
	_spinner.position = _layout.spinner_center
	_spin_angle = 0.0


## True for the Black Hole: pieces stretch like spaghetti on the way in.
func is_black_hole() -> bool:
	return _layout != null and _layout.spaghetti


## A piece dropped into the hopper (`combo` = its grab-time multiplier).
func accept(type_index: int, combo: float = 1.0) -> void:
	queue.append(type_index)
	queue_combo.append(combo)
	_queue_rush = maxf(_queue_rush, _rush_for(queue.size()))
	_kick(feel.recycler_squash)
	_pulse = 1.0


## A whole haul at once (big tools): `pieces` worth `value` coins before the
## machine's multiplier (type values x their combo). Crunched in its own
## lane and paid in lumps.
func accept_bulk(pieces: int, value: float, combo_part: float = 0.0) -> void:
	if pieces <= 0:
		return
	bulk_pieces += pieces
	bulk_value += value
	_bulk_combo += combo_part
	_bulk_rush = maxf(_bulk_rush, _rush_for(bulk_pieces))
	_kick(feel.recycler_squash * 0.6)
	_pulse = 1.0


func is_busy() -> bool:
	return not queue.is_empty() or bulk_pieces > 0


## Pieces waiting inside (the queue plus big hauls).
func waiting() -> int:
	return queue.size() + bulk_pieces


## About how many coins those will pay (before lucky extras).
func waiting_coins() -> float:
	var value: float = bulk_value
	for i: int in queue.size():
		value += types[queue[i]].value * queue_combo[i]
	return value * value_multiplier()


## How fast a lane with `pieces` waiting must go to be done in time (pieces/s).
func _rush_for(pieces: int) -> float:
	return float(pieces) * _stat(Progress.RECYCLER_SPEED, 1.0) / maxf(late.pay_within_seconds, 0.1)


## Pieces crunched per second (with Recycler Overclock).
func process_speed() -> float:
	return def.process_speed * _stat(Progress.RECYCLER_SPEED, 1.0)


## Includes Premium Sorting and the current ocean's permanent coin bonus.
func value_multiplier() -> float:
	return def.value_multiplier * _stat(Progress.RECYCLER_VALUE, 1.0) * GameState.ocean_multiplier()


## How many pieces can wait inside (with Bigger Hopper). The conveyor only
## feeds it while there's room; your hands can always shove more in.
func capacity() -> int:
	return def.queue_capacity + int(_stat(Progress.HOPPER_BONUS, 0.0))


func has_room() -> bool:
	return queue.size() < capacity()


func _stat(stat_name: StringName, fallback: float) -> float:
	return GameState.progress.stat(stat_name, fallback) if GameState.progress != null else fallback


## Where pieces should fly to (top of the funnel), right now.
func hopper_world_position() -> Vector3:
	return get_global_transform_interpolated() * _layout.hopper_top


## The top of the funnel in the boat's own space (the crane aims here).
func hopper_local() -> Vector3:
	return position + _layout.hopper_top


## Where coins pop out, right now.
func chute_world_position() -> Vector3:
	return get_global_transform_interpolated() * _layout.chute_mouth


## Is the mouse ray pointing at the machine?
func hit_test(ray_from: Vector3, ray_dir: Vector3) -> bool:
	var c: Vector3 = get_global_transform_interpolated() * _layout.pick_center
	var v: Vector3 = c - ray_from
	var along: float = v.dot(ray_dir)
	if along <= 0.0:
		return false
	return (v - ray_dir * along).length() < _layout.pick_radius


## Yellow outline while the mouse is over it (or to hint "deposit here!").
func set_highlight(on: bool) -> void:
	_highlight_goal = 1.0 if on else 0.0


## A wiggle to draw the eye ("your hold is full, recycle!").
func nudge() -> void:
	_kick(feel.recycler_squash * 0.5)
	_pulse = maxf(_pulse, 0.6)


func _physics_process(delta: float) -> void:
	if def == null:
		return
	_crunch(delta)
	_pay_lumps(delta)
	# Only the animation needs small steps. Count and pay cargo once, above.
	var steps: int = maxi(1, ceili(delta / MAX_SPRING_STEP))
	for i: int in steps:
		_step_springs(delta / float(steps))
	var busy: bool = is_busy()
	_hum_phase = fposmod(_hum_phase + delta * (18.0 if busy else 2.4), TAU)
	var sq: float = _squash + sin(_hum_phase) * (HUM_BUSY if busy else HUM_IDLE)
	scale = Vector3(1.0 + sq * 0.6, 1.0 - sq, 1.0 + sq * 0.6) * _pop


func _step_springs(delta: float) -> void:
	# Squash spring (it overshoots a little: that's the cartoon bounce).
	var omega: float = TAU * SQUASH_FREQUENCY
	var accel: float = -omega * omega * _squash - 2.0 * SQUASH_DAMPING * omega * _squash_vel
	_squash_vel += accel * delta
	_squash += _squash_vel * delta
	# A new model pops in (springy grow).
	if _pop != 1.0 or _pop_vel != 0.0:
		var pop_omega: float = TAU * 2.2
		_pop_vel += (-pop_omega * pop_omega * (_pop - 1.0) - 2.0 * 0.35 * pop_omega * _pop_vel) * delta
		_pop += _pop_vel * delta
		if absf(_pop - 1.0) < 0.002 and absf(_pop_vel) < 0.01:
			_pop = 1.0
			_pop_vel = 0.0


## Crunches both lanes, each at process_speed() pieces per second or faster
## when it's in a hurry.
func _crunch(delta: float) -> void:
	# Loading a save restores both lanes directly, without calling accept().
	# Give a saved backlog the same quick payout as a brand-new haul.
	if _queue_rush == 0.0 and not queue.is_empty():
		_queue_rush = _rush_for(queue.size())
	if _bulk_rush == 0.0 and bulk_pieces > 0:
		_bulk_rush = _rush_for(bulk_pieces)
	_crunch_queue(delta)
	_crunch_bulk(delta)


func _crunch_queue(delta: float) -> void:
	if queue.is_empty():
		_timer = 0.0
		_queue_rush = 0.0
		return
	_timer += delta
	var speed: float = maxf(process_speed(), _queue_rush)
	var step: float = 1.0 / maxf(speed, 0.01)
	var lumping: bool = speed > late.lump_above_per_second
	# (The tiny tolerance stops float rounding from delaying a piece by a tick.)
	while _timer >= step - 1e-5 and not queue.is_empty():
		_timer -= step
		_crunch_one(lumping)


func _crunch_bulk(delta: float) -> void:
	if bulk_pieces <= 0:
		_bulk_timer = 0.0
		_bulk_rush = 0.0
		return
	_bulk_timer += delta
	var step: float = 1.0 / maxf(maxf(process_speed(), _bulk_rush), 0.01)
	if _bulk_timer >= step - 1e-5:
		var k: int = mini(int((_bulk_timer + 1e-5) / step), bulk_pieces)
		_bulk_timer -= step * float(k)
		var share: float = bulk_value * float(k) / float(bulk_pieces)
		# The same fraction of the bonus goes through the very same lucky roll.
		var bonus: float = _bulk_combo * float(k) / float(bulk_pieces)
		_bulk_combo = _bulk_combo - bonus if k < bulk_pieces else 0.0
		bulk_value = maxf(bulk_value - share, 0.0)
		bulk_pieces -= k
		var rate: float = value_multiplier()
		var luck: float = _bulk_luck(k)
		_add_lump(k, share * rate * luck, bonus * rate * luck)
		_kick(feel.recycler_squash * 0.25)
		_pulse = maxf(_pulse, 0.7)


func _crunch_one(lumping: bool) -> void:
	var ty: int = queue[0]
	var combo: float = queue_combo[0] if queue_combo.size() > 0 else 1.0
	queue.remove_at(0)
	if queue_combo.size() > 0:
		queue_combo.remove_at(0)
	# Fast machines pay ordinary pieces in lumps (golden ducks still get their show).
	var in_lump: bool = lumping and not types[ty].is_jackpot
	var rate: float = value_multiplier()
	var luck: float = _bulk_luck(1) if in_lump else _lucky_bonus()
	var coins: float = Economy.coins_for_piece(types[ty], rate, luck, combo)
	var baseline: float = Economy.coins_for_piece(types[ty], rate, luck, _without_combo(ty, combo))
	var bonus: float = maxf(coins - baseline, 0.0)
	if in_lump:
		_add_lump(1, coins, bonus)
		return
	GameState.pieces_recycled += 1
	GameState.add_coins(coins)
	if bonus > 0.0:
		EventBus.combo_bonus_paid.emit(bonus)
	EventBus.piece_recycled.emit(ty, coins, chute_world_position(), combo)
	_kick(feel.recycler_squash * 0.7)
	_pulse = 1.0


# A CRIT is announced just before the pieces in a single grab. It can be
# a whole net or crane, so remember how many of each type it caught. The
# Vector2 key uses the same float precision as the deck's PackedFloat32Array.
func _on_perk(perk: StringName, _where: Vector3) -> void:
	if perk != &"crit":
		return
	_crit_factor = perks.crit_multiplier + _stat(Progress.CRIT_BONUS, 0.0)
	_crit_product = GameState.combo.multiplier() * _crit_factor
	_finish_crit.call_deferred()


func _finish_crit(_multiplier: float = 1.0) -> void:
	_crit_factor = 1.0


func _remember_crit(_cell: Vector2i, ty: int, pieces: int) -> void:
	if _crit_factor <= 1.0:
		return
	var key := Vector2(ty, _crit_product)
	var batch: Vector2 = _crit_catches.get(key, Vector2.ZERO)
	_crit_catches[key] = Vector2(batch.x + pieces, _crit_factor)


func _without_combo(ty: int, combo: float) -> float:
	var key := Vector2(ty, combo)
	var batch: Vector2 = _crit_catches.get(key, Vector2.ZERO)
	if batch.x == 0.0:
		# A saved multiplier above the cap includes a CRIT, but the save
		# doesn't tell us its original strength. Don't invent a breakdown.
		if GameState.combo != null and combo > GameState.combo.max_multiplier:
			return combo
		return 1.0
	if batch.x == 1.0:
		_crit_catches.erase(key)
	else:
		_crit_catches[key] = Vector2(batch.x - 1.0, batch.y)
	return batch.y


func _add_lump(pieces: int, coins: float, bonus: float) -> void:
	_lump_pieces += pieces
	_lump_coins += coins
	_lump_combo += bonus


## Pays what was crunched in lumps, a few times a second.
func _pay_lumps(delta: float) -> void:
	if _lump_pieces <= 0:
		_lump_timer = 0.0
		return
	_lump_timer += delta
	if _lump_timer < late.payout_seconds:
		return
	_lump_timer = 0.0
	var where: Vector3 = chute_world_position()
	GameState.pieces_recycled += _lump_pieces
	GameState.add_coins(_lump_coins)
	if _lump_combo > 0.0:
		EventBus.combo_bonus_paid.emit(_lump_combo)
		_lump_combo = 0.0
	EventBus.bulk_recycled.emit(_lump_pieces, _lump_coins, where)
	if _lump_grinder:
		_lump_grinder = false
		EventBus.perk_triggered.emit(&"grinder", where)
	_lump_pieces = 0
	_lump_coins = 0.0
	_kick(feel.recycler_squash * 0.7)
	_pulse = 1.0


## Coin Fountain and Golden Grinder: what this crunch is multiplied by.
func _lucky_bonus() -> float:
	var p: Progress = GameState.progress
	if p == null:
		return 1.0
	var bonus: float = 1.0
	if p.perk(Progress.PERK_GRINDER):
		grinder_count += 1
		if grinder_count >= maxi(perks.grinder_every, 1):
			grinder_count = 0
			bonus *= perks.grinder_multiplier
			EventBus.perk_triggered.emit(&"grinder", chute_world_position())
	var luck: float = p.stat(Progress.BONUS_COIN_CHANCE, 0.0)
	if luck > 0.0 and _rng.randf() < luck:
		bonus *= perks.bonus_coin_multiplier
		EventBus.perk_triggered.emit(&"bonus_coins", chute_world_position())
	return bonus


## The same tricks for `pieces` crunched in a lump: what they pay on average
## (rolling dice for thousands of pieces would only add noise). The Golden
## Grinder still counts every piece and shouts when it comes round.
func _bulk_luck(pieces: int) -> float:
	var p: Progress = GameState.progress
	if p == null:
		return 1.0
	var bonus: float = 1.0
	if p.perk(Progress.PERK_GRINDER):
		var every: int = maxi(perks.grinder_every, 1)
		bonus *= 1.0 + (perks.grinder_multiplier - 1.0) / float(every)
		grinder_count += pieces
		if grinder_count >= every:
			grinder_count %= every
			_lump_grinder = true
	bonus *= 1.0 + p.stat(Progress.BONUS_COIN_CHANCE, 0.0) * (perks.bonus_coin_multiplier - 1.0)
	return bonus


func _process(delta: float) -> void:
	if def == null:
		return
	var busy: bool = is_busy()
	_pulse = move_toward(_pulse, 0.0, delta / maxf(feel.recycler_squash_time, 0.05))
	_core_mat.set_shader_parameter(&"pulse", _pulse)
	_core_mat.set_shader_parameter(&"swirl_speed", 7.0 if busy else 2.0)
	if _spinner.visible:
		var turns: float = _layout.spin_busy if busy else _layout.spin_idle
		_spin_angle = fposmod(_spin_angle + TAU * turns * delta, TAU)
		_spinner.basis = Basis(_layout.spinner_axis, _spin_angle)
	if _layout.puffs:
		_update_puffs(delta, busy)
	if not is_equal_approx(_highlight, _highlight_goal):
		_highlight = move_toward(_highlight, _highlight_goal, delta * 6.0)
		var h: float = _highlight * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.012))
		var o := Vector4(_highlight_color.x, _highlight_color.y, _highlight_color.z, h)
		_body.set_instance_shader_parameter(&"outline_override", o)
		_spinner.set_instance_shader_parameter(&"outline_override", o)


func _kick(amount: float) -> void:
	# A crane may drop hundreds of pieces in the same tick. Share one
	# bounce between them, leaving less room for a kick as the machine
	# compresses. Otherwise the spring can turn its height negative!
	var room: float = maxf(feel.recycler_squash - absf(_squash), 0.0)
	var omega: float = TAU * SQUASH_FREQUENCY
	_squash_vel = minf(_squash_vel + amount * omega, room * omega)


# =============================================================================
# Steam puffs (Steam Recycler): drawn by the toon effects kit (ToonFx), so
# they get the same round lobes and curly tails as every other smoke.
# =============================================================================

func _update_puffs(delta: float, busy: bool) -> void:
	_puff_timer -= delta
	if not busy or _puff_timer > 0.0 or ToonFx.current == null:
		return
	_puff_timer = PUFF_GAP * (0.8 + 0.4 * _rng.randf())
	var from: Vector3 = get_global_transform_interpolated() * _layout.puff_from
	var up := Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(0.5, 0.8), _rng.randf_range(-0.15, 0.15))
	ToonFx.current.puff(from, up, ToonFx.Smoke.STEAM, PUFF_SIZE * _rng.randf_range(0.8, 1.2),
			PUFF_LIFE * _rng.randf_range(0.85, 1.15), 0.35, 1.0, _rng.randf() < 0.3)
