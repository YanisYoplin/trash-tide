class_name Recycler
extends Node3D
## The chunky machine on deck that turns trash into coins (spec section 8.1).
##
## Deposited pieces drop into its hopper and wait in a queue. It crunches
## process_speed() pieces per second; each one pays
##   Economy.coins_for_piece(type, value_multiplier(), skills, combo)
## where combo is the multiplier the piece was grabbed at. Shop upgrades
## (Recycler Overclock, Premium Sorting, Bigger Hopper) make it faster,
## pay more, and hold more for the conveyor.
## and coins pop out of the chute (EventBus.piece_recycled). Two sea-chart
## tricks live here: Coin Fountain (a lucky crunch pays extra) and Golden
## Grinder (every 50th crunch pays a jackpot). It squashes, pulses and hums
## while it works. Squash/hum run on the 60 Hz physics tick,
## so physics interpolation keeps the machine glued to the bobbing boat.

const CORE_SHADER: Shader = preload("res://shaders/recycler_core.gdshader")
## How springy the squash is (wobbles per second) and how fast it settles.
const SQUASH_FREQUENCY: float = 3.2
const SQUASH_DAMPING: float = 0.32
## Gentle idle "breathing" and the faster working rumble (fraction of size).
const HUM_IDLE: float = 0.006
const HUM_BUSY: float = 0.014

var def: RecyclerDef
var feel: FeelDef
var types: Array[TrashType] = []
## The numbers behind Coin Fountain and Golden Grinder.
var perks: PerksDef
## Crunches since the last Golden Grinder payout.
var grinder_count: int = 0
var _rng := RandomNumberGenerator.new()
## Pieces waiting to be crunched (trash type indices).
var queue := PackedInt32Array()
## The combo multiplier each waiting piece was grabbed at.
var queue_combo := PackedFloat32Array()

var _body: MeshInstance3D
var _core: MeshInstance3D
var _core_mat: ShaderMaterial
var _timer: float = 0.0
var _squash: float = 0.0
var _squash_vel: float = 0.0
var _pulse: float = 0.0
var _hum_phase: float = 0.0
var _highlight: float = 0.0
var _highlight_goal: float = 0.0
var _highlight_color := Vector3.ONE


func setup(recycler_def: RecyclerDef, game_feel: FeelDef, trash_types: Array[TrashType],
		perks_def: PerksDef = null) -> void:
	def = recycler_def
	perks = perks_def if perks_def != null else PerksDef.new()
	_rng.randomize()
	feel = game_feel
	types = trash_types
	add_to_group(&"recycler")
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.mesh = RecyclerModels.build_body(def.model_builder)
	_body.material_override = ToonMaterials.toon_outlined()
	add_child(_body)
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = CORE_SHADER
	_core_mat.set_shader_parameter(&"pulse_boost", feel.recycler_glow_boost)
	_core = MeshInstance3D.new()
	_core.name = "Core"
	_core.mesh = RecyclerModels.build_core(def.model_builder)
	_core.material_override = _core_mat
	_core.position = RecyclerModels.RUSTY_CORE_CENTER
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	var hc: Color = feel.hover_outline_color.srgb_to_linear()
	_highlight_color = Vector3(hc.r, hc.g, hc.b)


## A piece dropped into the hopper (`combo` = its grab-time multiplier).
func accept(type_index: int, combo: float = 1.0) -> void:
	queue.append(type_index)
	queue_combo.append(combo)
	_kick(feel.recycler_squash)
	_pulse = 1.0


func is_busy() -> bool:
	return not queue.is_empty()


## Pieces crunched per second (with Recycler Overclock).
func process_speed() -> float:
	return def.process_speed * _stat(Progress.RECYCLER_SPEED, 1.0)


## Coins per piece are multiplied by this (with Premium Sorting).
func value_multiplier() -> float:
	return def.value_multiplier * _stat(Progress.RECYCLER_VALUE, 1.0)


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
	return get_global_transform_interpolated() * RecyclerModels.RUSTY_HOPPER_TOP


## Where coins pop out, right now.
func chute_world_position() -> Vector3:
	return get_global_transform_interpolated() * RecyclerModels.RUSTY_CHUTE_MOUTH


## Is the mouse ray pointing at the machine?
func hit_test(ray_from: Vector3, ray_dir: Vector3) -> bool:
	var c: Vector3 = get_global_transform_interpolated() * RecyclerModels.RUSTY_PICK_CENTER
	var v: Vector3 = c - ray_from
	var along: float = v.dot(ray_dir)
	if along <= 0.0:
		return false
	return (v - ray_dir * along).length() < RecyclerModels.RUSTY_PICK_RADIUS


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
	# Crunch queued pieces at process_speed per second.
	if queue.is_empty():
		_timer = 0.0
	else:
		_timer += delta
		var step: float = 1.0 / maxf(process_speed(), 0.01)
		# (The tiny tolerance stops float rounding from delaying a piece by a tick.)
		while _timer >= step - 1e-5 and not queue.is_empty():
			_timer -= step
			_crunch_one()
	# Squash spring (it overshoots a little: that's the cartoon bounce).
	var omega: float = TAU * SQUASH_FREQUENCY
	var accel: float = -omega * omega * _squash - 2.0 * SQUASH_DAMPING * omega * _squash_vel
	_squash_vel += accel * delta
	_squash += _squash_vel * delta
	var busy: bool = is_busy()
	_hum_phase = fposmod(_hum_phase + delta * (18.0 if busy else 2.4), TAU)
	var sq: float = _squash + sin(_hum_phase) * (HUM_BUSY if busy else HUM_IDLE)
	scale = Vector3(1.0 + sq * 0.6, 1.0 - sq, 1.0 + sq * 0.6)


func _process(delta: float) -> void:
	if def == null:
		return
	_pulse = move_toward(_pulse, 0.0, delta / maxf(feel.recycler_squash_time, 0.05))
	_core_mat.set_shader_parameter(&"pulse", _pulse)
	_core_mat.set_shader_parameter(&"swirl_speed", 7.0 if is_busy() else 2.0)
	if not is_equal_approx(_highlight, _highlight_goal):
		_highlight = move_toward(_highlight, _highlight_goal, delta * 6.0)
		var h: float = _highlight * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.012))
		_body.set_instance_shader_parameter(&"outline_override",
				Vector4(_highlight_color.x, _highlight_color.y, _highlight_color.z, h))


func _crunch_one() -> void:
	var ty: int = queue[0]
	var combo: float = queue_combo[0] if queue_combo.size() > 0 else 1.0
	queue.remove_at(0)
	if queue_combo.size() > 0:
		queue_combo.remove_at(0)
	var coins: float = Economy.coins_for_piece(types[ty], value_multiplier(), _lucky_bonus(), combo)
	GameState.pieces_recycled += 1
	GameState.add_coins(coins)
	EventBus.piece_recycled.emit(ty, coins, chute_world_position(), combo)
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


func _kick(amount: float) -> void:
	_squash_vel += amount * TAU * SQUASH_FREQUENCY
