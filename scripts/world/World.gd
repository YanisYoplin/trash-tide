class_name World
extends Node3D
## The 3D world: environment, sun, sky, ocean, boat and cameras.
##
## World also owns the shared ocean clock. Every physics tick it advances
## WaveMath.sim_time; every rendered frame it hands the GPU the wave phases
## for the exact moment the (physics-interpolated) boat is being drawn at,
## so the boat and the water it floats on can never disagree.

## Main replaces only the world, not the player records or the UI settings.
@warning_ignore("unused_signal") # WinSequence emits this after confirmation.
signal new_ocean_requested

const WakeNet = preload("res://scripts/entities/WakeNet.gd")
const Fleet = preload("res://scripts/entities/Fleet.gd")
## The world_time shader global wraps after this many seconds (keeps float precision).
const WORLD_TIME_WRAP: float = 3600.0
## Cloud-shadow noise repeats every this many pattern units (see noise.gdshaderinc).
const CLOUD_PATTERN_PERIOD: float = 256.0

@export var world_look: WorldLook
@export var ocean_def: OceanDef
## Phase 1: the trash field, its look, game feel, and the starting gear.
@export var balance: BalanceDef
@export var feel: FeelDef
@export var trash_look: TrashLookDef
@export var starting_recycler: RecyclerDef
## Phase 1.5: standing on deck in first person, and your two hands.
@export var first_person_def: FirstPersonDef
@export var hands_def: HandsDef
## Phase 2: the wind, and how sailing looks and feels (wake, spray, bumps).
@export var wind_def: WindDef
@export var sailing_def: SailingDef
## Phase 3: everything for sale (tools, boats, upgrades) and the pacing targets.
@export var shop: ShopDef
@export var pace_def: PaceDef
## Phase 4: the sea-chart skill tree and its tricks, the % milestones, the
## animals that come back, and the Deckhand you play.
@export var skill_tree: SkillTreeDef
@export var milestones_def: MilestonesDef
@export var perks_def: PerksDef
@export var wildlife_def: WildlifeDef
@export var deckhand_def: DeckhandDef
@export_group("Phase 5")
@export var late_game: LateGameDef
@export_group("Phase 5.5")
## Walking the deck, the tiller, the Autopilot.
@export var deck_def: DeckDef
@export_group("Phase 6")
## The toon effects kit: smoke, booms, flashes, wind streaks.
@export var fx_def: FxDef
## Day and night: sunsets, stars, the moon, deck lanterns.
@export var day_def: DayCycleDef
@export_group("Phase 8")
## Chat events: tiers, sizes, queue, never-trapped rules (data/stream_events.tres).
@export var stream_def: StreamDef
@export_group("Phase 9")
## The ending: fireworks, stats, the title's camera, how the credits scroll.
@export var ending_def: EndingDef

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _sky: SkyDome = $Sky
@onready var _ocean: Ocean = $Ocean
@onready var _boat: Boat = $Boat
@onready var _camera_rig: CameraRig = $CameraRig

## The million pieces of trash (pure data) and the systems built around them.
var field: TrashField
var trash_renderer: TrashRenderer
var recycler: Recycler
var hold_pile: HoldPile
var hud: HUD
var juice: Juice
var player_control: PlayerControl
## Your eyes on deck (first person) and the hands you see in front of you.
var view: FirstPersonCamera
## You walking around the deck (Phase 5.5).
var walker: DeckWalker
var hands: DeckhandHands
## The one breeze for the whole ocean.
var wind: Wind
## Wake, bow spray, bumps and clean-water stars.
var sailing_fx: SailingFx
## Puffy smoke, explosions, impact flashes and wind streaks (Phase 6).
var fx: ToonFx
## Sunrise, sunset, night and dawn (Phase 6).
var day_cycle: DayCycle
## Phase 3: the tool in your hands, the shop, the NEW BOAT! show, and deck
## gear you buy (a conveyor belt into the Recycler, a claw crane).
var tool_hands: ToolHands
var shop_screen: ShopScreen
var showcase: BoatShowcase
var conveyor: Conveyor
var cranes: Array[DeckCrane] = []
## Phase 4: the sea chart (K), its tricks, the milestone banner, the animals
## and the Deckhand (seen from the camera behind the boat).
var skill_screen: SkillTreeScreen
var perks: Perks
var milestone_show: MilestoneShow
var wildlife: Wildlife
var deckhand: Deckhand
## Phase 5: the whirlpool and laser (plus every big haul), the drones, the
## booms, the Sonar (with its buoys and light pillars) and the mini-map.
var big_tools: BigTools
var drones: CleanerDrones
var booms: SweeperBooms
var wake_net: WakeNet
var fleet: Fleet
var crew: DeckCrew
## The Depth Charge Racks (Phase 5.5).
var charges: DepthCharges
var sonar: Sonar
var minimap: MiniMap
var sounds: SoundDirector
var music: MusicDirector
## Phase 8: chat events in the world, and the manager that queues them.
var chat_events: ChatEvents
var stream: StreamManager
var stream_hud: StreamHud
var stream_panel: StreamPanel
## Phase 9: the ending. `first_balance` = the rules of ocean 1 (New Ocean+
## grows from them; `balance` is this ocean's own copy).
var win: WinSequence
var first_balance: BalanceDef
var _orbit_on: bool = false
var _orbit_yaw: float = 0.0
var _recycler_confetti: ConfettiBurst
var _wildlife_amount: float = -1.0
## F3 can preview the dance without actually winning.
var _dance_from_first_person: bool = false
## Main sets this before adding a replacement world for New Ocean+.
var fresh_ocean: bool = false
var _counted_removed: int = -1
var _counted_total: int = -1
## Where the boat started (the "first sail" milestone counts from here).
var _start_xz := Vector2.ZERO
var _crane_boat: BoatDef
var _at_port: bool = false

var _environment: Environment
var _last_tick_dt: float = 1.0 / 60.0
var _cloud_drift_x: float = 0.0
var _cloud_drift_z: float = 0.0


func _enter_tree() -> void:
	# Runs before the children's _ready(), so the boat sees real waves from frame one.
	if world_look == null:
		world_look = WorldLook.new()
	if ocean_def == null:
		ocean_def = OceanDef.new()
	if sailing_def == null:
		sailing_def = SailingDef.new()
	wind = Wind.new(wind_def)
	WaveMath.configure(ocean_def)
	WaveMath.sim_time = 0.0
	WaveMath.push_shader_globals(0.0)


func _ready() -> void:
	add_to_group(&"world")
	# The world keeps breathing (waves, clouds, bobbing) behind the pause menu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Advance the wave clock before anything that floats on it.
	process_physics_priority = -100
	process_priority = -100
	var preset: QualityPreset = Settings.effective_preset()
	_sky.setup(world_look, preset.cloud_count)
	_build_environment()
	_setup_sun()
	_push_static_globals()
	_ocean.setup(ocean_def, preset.ocean_inner_spacing, preset.foam_detail)
	_setup_cleanup()
	_apply_graphics()
	# Phase 6: every button in the game squashes when pressed.
	add_child(ButtonSquash.new())
	# Day and night (Phase 6): moves the sun, recolors the sky, lights a lantern.
	if day_def == null:
		day_def = DayCycleDef.new()
	day_cycle = DayCycle.new()
	day_cycle.name = "DayCycle"
	day_cycle.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(day_cycle)
	day_cycle.setup(day_def, world_look, _sun, _environment, _sky, _boat)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.quality_preset_changed.connect(_on_quality_preset_changed)
	SaveSystem.attach_world(self)
	if SaveSystem.defer_until_play:
		_set_at_port(true)


## The title shows the live ocean and sky, but the crew waits for Continue.
func _set_at_port(at_port: bool) -> void:
	_at_port = at_port
	for machine: Node in [recycler, perks, drones, charges, booms, wake_net, big_tools, conveyor, crew, fleet]:
		if machine != null:
			machine.process_mode = Node.PROCESS_MODE_DISABLED if at_port else Node.PROCESS_MODE_PAUSABLE


func _physics_process(delta: float) -> void:
	WaveMath.sim_time += delta
	_last_tick_dt = delta
	if field != null and not _at_port:
		_physics_process_milestones()
		# A dump may still be falling, or a viewer may be about to get
		# credit for the last catch. Don't award 100% until both are done.
		if field.remaining == 0 and chat_events.running() > 0:
			return
		# Passing 0.1%, 1%, 5%... hands out Eco Points and starts the show.
		# Chat dumps (Phase 8) add trash, so the total can change too.
		if field.removed != _counted_removed or field.total_trash != _counted_total:
			_counted_removed = field.removed
			_counted_total = field.total_trash
			GameState.set_percent(field.percent_cleaned())


func _process(delta: float) -> void:
	# Physics interpolation draws things between the previous and the current
	# tick; use the same moment for the water.
	var frac: float = Engine.get_physics_interpolation_fraction()
	var t: float = WaveMath.sim_time - _last_tick_dt * (1.0 - frac)
	WaveMath.shader_time = t
	WaveMath.push_shader_globals(t)
	RenderingServer.global_shader_parameter_set(&"world_time", fposmod(t, WORLD_TIME_WRAP))
	var a: Vector2 = ocean_def.foam_scroll_a
	var b: Vector2 = ocean_def.foam_scroll_b
	RenderingServer.global_shader_parameter_set(&"ocean_scroll", Vector4(
			fposmod(t * a.x, 1.0), fposmod(t * a.y, 1.0), fposmod(t * b.x, 1.0), fposmod(t * b.y, 1.0)))
	# The wind: sails and flags read it from a shader global; it pushes the
	# cloud shadows and the sky's clouds along.
	wind.push_shader_globals(t)
	var wind_strength: float = wind.strength_at(t)
	var wind_velocity: Vector2 = wind.direction_at(t) * world_look.cloud_drift_speed * wind_strength
	var scale_per_m: float = world_look.cloud_shadow_scale
	_cloud_drift_x = fposmod(_cloud_drift_x - wind_velocity.x * delta * scale_per_m, CLOUD_PATTERN_PERIOD)
	_cloud_drift_z = fposmod(_cloud_drift_z - wind_velocity.y * delta * scale_per_m, CLOUD_PATTERN_PERIOD)
	RenderingServer.global_shader_parameter_set(&"cloud_drift", Vector2(_cloud_drift_x, _cloud_drift_z))
	_sky.advance(delta, wind_velocity, wind_strength)
	if _orbit_on and not get_tree().paused:
		_orbit_yaw = wrapf(_orbit_yaw + delta * TAU / maxf(ending_def.orbit_seconds, 1.0), -PI, PI)
		_camera_rig.show_orbit(_orbit_yaw, ending_def.orbit_pitch, _orbit_distance())


# =============================================================================
# Setup
# =============================================================================

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_res := Sky.new()
	sky_res.sky_material = _sky.sky_material
	sky_res.radiance_size = Sky.RADIANCE_SIZE_32
	sky_res.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky_res
	# Ambient + reflections OFF: the toon light() function controls all lighting.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Flat, saturated colors: no filmic curve.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = world_look.saturation
	# Storybook haze: the far sea melts into the horizon color.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = world_look.fog_color
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_density = 1.0
	env.fog_depth_begin = world_look.fog_begin
	env.fog_depth_end = world_look.fog_end
	env.fog_depth_curve = world_look.fog_curve
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	# Glow only on emissive things (anything brighter than white).
	env.glow_intensity = world_look.glow_intensity
	env.glow_hdr_threshold = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Realistic features that fight the art style stay off.
	env.ssao_enabled = false
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	_environment = env
	_world_env.environment = env


func _setup_sun() -> void:
	var el: float = deg_to_rad(world_look.sun_elevation_deg)
	var az: float = deg_to_rad(world_look.sun_azimuth_deg)
	var to_sun := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	_sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	_sun.light_color = world_look.sun_light_color
	_sun.light_energy = world_look.sun_energy
	_sun.light_angular_distance = 0.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = false
	_sun.shadow_bias = world_look.shadow_bias
	_sun.shadow_normal_bias = world_look.shadow_normal_bias
	RenderingServer.global_shader_parameter_set(&"sun_dir", to_sun)


## Builds the trash field and everything you clean it with (Phase 1).
func _setup_cleanup() -> void:
	if balance == null:
		balance = BalanceDef.new()
	if feel == null:
		feel = FeelDef.new()
	if trash_look == null:
		trash_look = TrashLookDef.new()
	if shop == null:
		shop = ShopDef.new()
	if shop.starting_tool == null:
		shop.starting_tool = ToolDef.new()
	if shop.starting_boat == null:
		shop.starting_boat = _boat.boat_def
	if pace_def == null:
		pace_def = PaceDef.new()
	if starting_recycler == null:
		starting_recycler = RecyclerDef.new()
	if first_person_def == null:
		first_person_def = FirstPersonDef.new()
	if hands_def == null:
		hands_def = HandsDef.new()
	if perks_def == null:
		perks_def = PerksDef.new()
	if late_game == null:
		late_game = LateGameDef.new()
	if ending_def == null:
		ending_def = EndingDef.new()
	var t0: int = Time.get_ticks_msec()
	first_balance = balance
	# A save tells us which ocean and ship to build. New Ocean+ already
	# has its captain aboard, so don't reset them or reload the old map.
	if not fresh_ocean:
		GameState.reset_progress(balance, shop, skill_tree, milestones_def)
		SaveSystem.prepare_run()
		# Build the real Ocean+ map and shop for reviews, without opening a save.
		if not Settings.persist:
			var args: PackedStringArray = OS.get_cmdline_user_args()
			if args.has("--fleet-test") or args.has("--fleet-demo"):
				_setup_fleet_test(args.has("--fleet-demo"))
			elif args.has("--ocean-test"):
				_setup_ocean_test()
	balance = GameState.ocean_balance(balance, GameState.ocean_number, GameState.ocean_seed, GameState.ocean_grid_size)
	field = TrashField.new()
	field.generate(balance)
	GameState.voyage_field = field
	if GameState.progress.boat != _boat.boat_def:
		_boat.change_def(GameState.progress.boat)
	# Restore before building the density texture, minimap or render chunks.
	if not fresh_ocean:
		SaveSystem.restore_field(field, _boat)
	_camera_rig.set_zoom_scale(_boat.boat_def.camera_zoom)
	_start_xz = Vector2(_boat.global_position.x, _boat.global_position.z)
	# The boat sails on this grid, in this wind.
	_boat.field = field
	_boat.wind = wind
	_boat.settle_rig()
	trash_renderer = TrashRenderer.new()
	trash_renderer.name = "Trash"
	add_child(trash_renderer)
	trash_renderer.setup(field, trash_look, feel, Settings.effective_preset(), _boat)
	_ocean.set_trash(trash_renderer.density_texture, field.size, field.types, balance.dominant_share)
	# The recycler and the deck pile ride on the boat.
	recycler = Recycler.new()
	recycler.name = "Recycler"
	recycler.process_mode = Node.PROCESS_MODE_PAUSABLE
	_boat.add_child(recycler)
	recycler.position = _boat.boat_def.recycler_mount
	var machine: RecyclerDef = GameState.progress.recycler if GameState.progress.recycler != null else starting_recycler
	recycler.setup(machine, feel, field.types, perks_def, late_game)
	hold_pile = HoldPile.new()
	hold_pile.name = "HoldPile"
	_boat.add_child(hold_pile)
	hold_pile.setup(trash_renderer, _boat.boat_def)
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(field, feel)
	juice = Juice.new()
	juice.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(juice)
	juice.setup(feel, trash_renderer, hold_pile, recycler, hud)
	# First person: your eyes ride the boat, your hands hang in front of them.
	view = FirstPersonCamera.new()
	add_child(view)
	view.setup(first_person_def, _boat)
	view.panels_changed.connect(_camera_rig.set_panel_open)
	view.panels_changed.connect(func(open: bool) -> void: _boat.panel_open = open)
	hands = DeckhandHands.new()
	hands.process_mode = Node.PROCESS_MODE_PAUSABLE
	view.camera.add_child(hands)
	hands.setup(hands_def, trash_renderer)
	view.hands = hands
	# The toon effects kit (Phase 6). Everything reaches it through juice.fx.
	if fx_def == null:
		fx_def = FxDef.new()
	fx = ToonFx.new()
	fx.name = "ToonFx"
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fx)
	fx.setup(fx_def, wind, _boat, view, _camera_rig)
	juice.fx = fx
	# You on deck: walk around (W A S D), jump (Space), take the tiller (F).
	if deck_def == null:
		deck_def = DeckDef.new()
	walker = DeckWalker.new()
	walker.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(walker)
	walker.setup(deck_def, _boat, BoatModels.deck_map(_boat.boat_def.model_builder))
	walker.fell_overboard.connect(_on_fell_overboard)
	view.walker = walker
	_boat.autopilot = Autopilot.new(deck_def, field)
	# Tools bigger than your bare hands (grabber stick, net, magnet, hose).
	tool_hands = ToolHands.new()
	tool_hands.process_mode = Node.PROCESS_MODE_PAUSABLE
	view.camera.add_child(tool_hands)
	tool_hands.setup(hands_def, hands)
	player_control = PlayerControl.new()
	player_control.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player_control)
	player_control.setup(field, trash_renderer, _boat, recycler, hold_pile, juice, _ocean,
			_camera_rig, view, hands, tool_hands, feel, perks_def)
	player_control.walker = walker
	# Sailing looks and feels: wake, spray, bumps, clean-water stars.
	sailing_fx = SailingFx.new()
	sailing_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sailing_fx)
	sailing_fx.setup(sailing_def, _boat, juice, trash_renderer, view, _camera_rig)
	hud.track_recycler(recycler)
	hud.track_player(player_control)
	hud.track_walker(walker)
	# The shop (Tab) and the NEW BOAT! show.
	shop_screen = ShopScreen.new()
	add_child(shop_screen)
	shop_screen.setup(shop, late_game, hud.live_rates())
	showcase = BoatShowcase.new()
	showcase.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(showcase)
	showcase.setup(feel, _boat)
	EventBus.upgrade_purchased.connect(_on_upgrade_purchased)
	EventBus.new_boat_show.connect(_on_new_boat_show)
	_setup_phase_4()
	_setup_phase_5()
	_refresh_deck_gear()
	# Phase 7: every sound effect and looping machine hum.
	sounds = SoundDirector.new()
	sounds.name = "SoundDirector"
	sounds.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sounds)
	sounds.setup(AudioBus.def, self)
	music = MusicDirector.new()
	music.name = "MusicDirector"
	add_child(music)
	music.setup(self)
	_setup_phase_8()
	# F3 cheats, for testing (debug builds only).
	if CheatPanel.allowed():
		var cheats := CheatPanel.new()
		add_child(cheats)
		cheats.setup(field, _boat, hud, sailing_fx, self)
		view.watch_panel(cheats)
	view.watch_panel(stream_panel)
	win = WinSequence.new()
	add_child(win)
	win.setup(ending_def, self)
	set_first_person(true)
	print("Trash Tide: %s pieces of trash ready in %d ms." % [
			Economy.group_digits(field.remaining), Time.get_ticks_msec() - t0])


func _exit_tree() -> void:
	if GameState.voyage_field == field:
		GameState.voyage_field = null
	AudioBus.free_all_loops()


## The sea chart, its tricks, milestones, wildlife and the Deckhand (Phase 4).
func _setup_phase_4() -> void:
	perks = Perks.new()
	perks.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(perks)
	perks.setup(perks_def, field, _boat, juice, player_control, trash_renderer, _ocean, view, _camera_rig)
	hud.track_perks(perks)
	skill_screen = SkillTreeScreen.new()
	add_child(skill_screen)
	skill_screen.setup(skill_tree, perks_def)
	milestone_show = MilestoneShow.new()
	add_child(milestone_show)
	milestone_show.setup(milestones_def, _boat, view, _camera_rig)
	# The Deckhand rides on the boat. In first person you ARE them.
	deckhand = Deckhand.new()
	deckhand.name = "Deckhand"
	deckhand.process_mode = Node.PROCESS_MODE_PAUSABLE
	_boat.add_child(deckhand)
	deckhand.setup(deckhand_def, _boat, field)
	_add_wildlife()
	EventBus.skills_changed.connect(_apply_boat_skills)
	EventBus.milestone_show.connect(_on_milestone_show)
	_apply_boat_skills()


## The late-game power fantasy (Phase 5).
func _setup_phase_5() -> void:
	big_tools = BigTools.new()
	big_tools.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(big_tools)
	big_tools.setup(late_game, field, trash_renderer, recycler, juice, _ocean, view, _camera_rig)
	player_control.big_tools = big_tools
	crew = DeckCrew.new()
	crew.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(crew)
	crew.setup(self)
	shop_screen.crew = crew
	drones = CleanerDrones.new()
	drones.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(drones)
	drones.setup(late_game, field, _boat, recycler, big_tools, juice, _ocean, trash_renderer)
	booms = SweeperBooms.new()
	booms.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(booms)
	booms.setup(late_game, field, _boat, big_tools, juice, _ocean)
	wake_net = WakeNet.new()
	add_child(wake_net)
	wake_net.setup(late_game, field, _boat, big_tools, juice)
	charges = DepthCharges.new()
	charges.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(charges)
	charges.setup(late_game, field, _boat, big_tools, juice, _ocean, sailing_fx)
	sonar = Sonar.new()
	sonar.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sonar)
	sonar.setup(late_game, field, _boat, juice)
	sonar.big_tools = big_tools
	minimap = MiniMap.new()
	minimap.name = "MiniMap"
	hud.add_top_right(minimap)
	minimap.setup(field, _boat, sonar, late_game, trash_renderer.density_texture)
	fleet = Fleet.new()
	fleet.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fleet)
	fleet.setup(_boat, field, big_tools, player_control)
	minimap.fleet = fleet
	_recycler_confetti = ConfettiBurst.new()
	_recycler_confetti.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_recycler_confetti)
	_recycler_confetti.setup(120)
	EventBus.recycler_changed.connect(_on_recycler_changed)
	EventBus.skills_changed.connect(_refresh_late_gear)


## Phase 8: chat can help or sabotage you (spec section 13). The F2 panel
## fakes chat; Settings > Stream connects a real one.
func _setup_phase_8() -> void:
	if stream_def == null:
		stream_def = StreamDef.new()
	chat_events = ChatEvents.new()
	add_child(chat_events)
	chat_events.setup(stream_def, self)
	if stream == null:
		stream = StreamManager.new()
	add_child(stream)
	stream.setup(stream_def, chat_events)
	# Keep the connections alive, but leave new gifts in the queue until
	# there's an ocean to act on. A finished ocean stays clean in free roam.
	stream._can_run = _can_start_chat_event
	stream_hud = StreamHud.new()
	add_child(stream_hud)
	stream_hud.setup(stream_def, stream, hud, minimap)
	milestone_show.stream_hud = stream_hud
	stream_panel = StreamPanel.new()
	add_child(stream_panel)
	stream_panel.setup(stream)


func _can_start_chat_event(event: Dictionary) -> bool:
	return field.remaining > 0 and chat_events.can_run(event)


## The boat and the sea, for systems built in code (chat events).
func boat_node() -> Boat:
	return _boat


func ocean_node() -> Ocean:
	return _ocean


## Passive gear matches what you own (and what your boat can carry).
func _refresh_late_gear() -> void:
	if drones != null:
		drones.refresh()
	if booms != null:
		booms.refresh()
	if wake_net != null:
		wake_net.refresh()
	if charges != null:
		charges.refresh()


## A new Recycler model! It pops in with smoke, confetti and a big popup.
func _on_recycler_changed(next: RecyclerDef) -> void:
	recycler.set_model(next)
	for c: DeckCrane in cranes:
		c.hopper_local = recycler.hopper_local()
	_refresh_walk_gear()
	var top: Vector3 = recycler.hopper_world_position()
	juice.splash(top + Vector3.DOWN * 0.4, 1.5)
	# Poof! The old machine vanishes in a cloud of toon smoke.
	fx.smoke(top, ToonFx.Smoke.SMOKE, 10, 0.7, 1.1, 2.2, 0.6, 0.6)
	fx.flash(top + Vector3.UP * 0.4, 1.4)
	juice.popup("NEW RECYCLER!", top + Vector3.UP * 0.8, Juice.POPUP_JACKPOT_COLOR, true)
	_recycler_confetti.throw(top + Vector3.UP * 1.5, 2.0, top.y - 0.5)
	if view.is_active():
		hands.cheer(1.2)


## (Re)builds the animals for the quality preset (Potato shows fewer) or the
## Graphics menu's Wildlife choice.
func _add_wildlife() -> void:
	var amount: float = Settings.effective_preset().wildlife_multiplier
	if is_equal_approx(amount, _wildlife_amount):
		return
	_wildlife_amount = amount
	if wildlife != null:
		remove_child(wildlife)
		wildlife.queue_free()
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	wildlife.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(wildlife)
	wildlife.setup(wildlife_def, field, _boat, juice, _camera_rig, view, amount)
	wildlife.dance_finished.connect(_on_dance_finished)


## --fleet-test is hands-on. --fleet-demo also launches the whole fleet for
## repeatable map, shop and benchmark shots. Neither reads a player's voyage.
func _setup_fleet_test(demo: bool) -> void:
	const FleetLog = preload("res://scripts/systems/FleetLog.gd")
	GameState.ocean_number = FleetLog.RULES.oceans[-1]
	for i: int in GameState.ocean_number - 1:
		GameState.ocean_seed = GameState.OCEANS.next_seed(GameState.ocean_seed)
	for id: StringName in [&"horizon", &"black_hole_recycler", &"vacuum_hose", &"channel_cutter", &"wake_net", &"sweeper_booms"]:
		GameState.grant(shop.find(id), 1)
	GameState.tips_seen[&"grab"] = true
	GameState.coins = 20000000000.0
	if demo:
		for i: int in FleetLog.IDS.size():
			GameState.fleet.purchase(i, FleetLog.Part.HULL, GameState.ocean_number,
					GameState.progress.boat_tier(), GameState.pace, GameState.coins)


## --ocean-test: unsaved review kit. Leave the new tools in the shop so a
## reviewer can compare the same ship before and after each purchase.
func _setup_ocean_test() -> void:
	GameState.ocean_number = 5
	for i: int in GameState.ocean_number - 1:
		GameState.ocean_seed = GameState.OCEANS.next_seed(GameState.ocean_seed)
	for id: StringName in [&"eco_clipper", &"black_hole_recycler", &"vacuum_hose", &"magnet_pulse",
			&"cleaner_drones", &"depth_charges", &"sweeper_booms", &"echo_salvage"]:
		GameState.grant(shop.find(id), 1)
	GameState.tips_seen[&"grab"] = true
	GameState.coins = 1500000000.0


## Sails, rudder, keel and wind tricks from the shop and the sea chart.
func _apply_boat_skills() -> void:
	var p: Progress = GameState.progress
	_boat.set_speed_multiplier(p.stat(Progress.SAIL_SPEED, 1.0))
	_boat.set_turn_multiplier(p.stat(Progress.TURN_MULT, 1.0))
	_boat.set_hull_scale(p.stat(Progress.HULL_SCALE, 1.0))
	_boat.set_wind_assist(perks_def.trade_winds if p.perk(Progress.PERK_TRADE_WINDS) else 0.0)


## Plays a milestone's banner and brings its animals without earning it
## (the cheat panel, screenshots).
func preview_milestone(i: int) -> void:
	var m: MilestoneDef = GameState.milestones.get_milestone(i)
	if m == null:
		return
	wildlife.preview(m.reward)
	milestone_show.play(i)


## A milestone! Your fists pump (first person) and the new animals show up.
func _on_milestone_show(index: int, started: bool) -> void:
	var m: MilestoneDef = GameState.milestones.get_milestone(index)
	hud.show_milestone(m if started else null, milestone_show.uses_plaque())
	if not started or m == null:
		return
	if index == GameState.milestones.count() - 1:
		# A preview can play the dance, but can't award an ocean or pay cargo.
		if field.remaining == 0 and GameState.ocean_complete() and not GameState.won:
			if wildlife.is_dancing():
				wildlife.stop_dance()
			win.start()
		else:
			_preview_dance()
		return
	if view.is_active():
		hands.cheer(milestones_def.banner_seconds * 0.6 if milestones_def != null else 2.0)
	wildlife.welcome(m.reward)


func _preview_dance() -> void:
	if wildlife.is_dancing():
		return
	_dance_from_first_person = view.is_active()
	if _dance_from_first_person:
		set_first_person(false, true)
	wildlife.start_dance()
	deckhand.dance(wildlife.dance_seconds(), wildlife_def.dance_bpm, wildlife_def.dance_lead_in)


func _on_dance_finished() -> void:
	if GameState.state == GameState.State.WIN_SEQUENCE:
		win.on_dance_finished()
	elif _dance_from_first_person and GameState.is_playing():
		_dance_from_first_person = false
		set_first_person(true)


# =============================================================================
# Phase 9: the title screen and the slow camera round the boat
# =============================================================================

## The camera circles the boat by itself (title, stats screen). `snap` = cut
## there instead of gliding.
func start_orbit(snap: bool) -> void:
	_orbit_yaw = _camera_rig.look_yaw()
	_orbit_on = true
	if snap:
		_orbit_yaw = deg_to_rad(ending_def.orbit_start)
		_camera_rig.snap_to(ending_def.orbit_start, ending_def.orbit_pitch, _orbit_distance())


func stop_orbit() -> void:
	if _orbit_on:
		_orbit_on = false
		_camera_rig.camera.h_offset = 0.0
		_camera_rig.end_show()


func _orbit_distance() -> float:
	return ending_def.orbit_distance * _boat.boat_def.camera_zoom


## The controller's right stick turned the view (radians).
func look_by(turn: Vector2) -> void:
	if view.is_active():
		view.look_by(turn)
	elif _camera_rig.is_active():
		_camera_rig.look_by(turn)


## Behind the title screen: your boat, seen from outside, with no HUD. The
## camera steps aside a little, so the boat sits right of the buttons.
func show_title_view() -> void:
	set_first_person(false)
	hud.visible = false
	start_orbit(true)
	_camera_rig.camera.h_offset = -_orbit_distance() * ending_def.title_shift


## Start (or go back to) playing, through your own eyes.
func start_playing(capture_mouse: bool = true) -> void:
	stop_orbit()
	hud.visible = true
	GameState.set_state(GameState.State.PLAYING)
	set_first_person(true)
	if capture_mouse:
		view.take_mouse()
	# You finished this ocean but never saw the ending (the game was closed
	# right then): play it now.
	if _at_port:
		_set_at_port(false)
	if field.remaining == 0 and GameState.ocean_complete():
		if GameState.won:
			EventBus.toast_requested.emit(InputDefaults.words("Press {key:voyage_summary} for your stats and New Ocean+."), &"info")
		else:
			milestone_show.play(GameState.milestones.count() - 1)


func _hide_panels() -> void:
	hud.visible = false
	stream_panel.visible = false
	var cheats := get_node_or_null(^"CheatPanel") as CheatPanel
	if cheats != null:
		cheats.visible = false
	# A held vacuum button may be released while the logbook owns input.
	player_control._grab_held = false


## A big backlog or a save made during the dance can still have cargo in
## transit. Pay it at THIS ocean's rate before taking the final tally.
func _finish_cargo() -> void:
	if not GameState.hold.is_empty():
		player_control.deposit()
	# Even if the dance was skipped, let the last hand grab touch the
	# piece (a duck may pay a jackpot), then release it into the hopper.
	for step: int in [DeckhandHands.Mode.REACH, DeckhandHands.Mode.CLOSE,
			DeckhandHands.Mode.PULL, DeckhandHands.Mode.DROP]:
		if hands._mode == step:
			hands.advance(hands._dur)
	for crane: DeckCrane in cranes:
		crane.unload_before_removal()
	for drone: CleanerDrones.Drone in drones._drones:
		if not drone.load_types.is_empty():
			drones._drop(drone)
	for flight: Juice.Flight in juice._flights:
		if flight.active and flight.goal == Juice.Goal.HOPPER:
			juice._arrive(flight)
	if recycler.is_busy():
		recycler._crunch(float(recycler.waiting() + 1) / recycler.process_speed())
	recycler._pay_lumps(late_game.payout_seconds)


## Reopen the same ending screen during free sailing. Never interrupt a menu.
func show_win_summary() -> void:
	if not GameState.is_playing() or get_tree().paused or wildlife.is_dancing():
		return
	if GameState.won and field.remaining == 0 and GameState.ocean_complete():
		win.open_screen()


## Switches between first person (standing at the tiller, hands out) and the
## camera behind the boat. `glide` = ease the camera out of your head (V key)
## instead of cutting.
func set_first_person(on: bool, glide: bool = false) -> void:
	if not on and glide and view.is_active():
		_camera_rig.glide_from(view.camera.global_transform)
	view.set_active(on)
	_camera_rig.set_active(not on)
	# The camera behind the boat is for sailing: it puts you at the tiller
	# (and F / Space do nothing there).
	if not on:
		walker.take_tiller(true)
	walker.read_input = on
	hands.visible = on
	tool_hands.visible = on
	player_control.first_person = on
	deckhand.visible = not on
	hud.set_first_person(on)


# =============================================================================
# Phase 3: shopping, deck gear and new boats
# =============================================================================

func _physics_process_milestones() -> void:
	if GameState.milestone_times.has(&"first_sail"):
		return
	var here := Vector2(_boat.global_position.x, _boat.global_position.z)
	if here.distance_to(_start_xz) >= pace_def.first_sail_distance:
		GameState.mark_milestone(&"first_sail")


func _on_upgrade_purchased(u: UpgradeDef, _levels: int, _cost: float) -> void:
	var p: Progress = GameState.progress
	_apply_boat_skills()
	_refresh_late_gear()
	if u.grants_boat != null and p.boat == u.grants_boat and _boat.boat_def != u.grants_boat:
		# Smoke, confetti, a camera orbit... and the boat swaps in under the smoke.
		showcase.play(u.grants_boat, swap_boat.bind(u.grants_boat))
		return
	_refresh_deck_gear()


## During the NEW BOAT! show the screen is all boat: no HUD, your hands
## (which hang in front of your eyes) are tucked away, and you see your own
## Deckhand cheering on deck.
func _on_new_boat_show(_boat_def: BoatDef, started: bool) -> void:
	var first: bool = view.is_active()
	hud.visible = not started
	deckhand.visible = started or not first
	hands.visible = first and not started
	tool_hands.visible = first and not started


## Puts a different boat under your feet. Trash where the new (bigger) hull
## lands gets scooped up and paid out, so the hull never sits inside a wall.
func swap_boat(next: BoatDef) -> void:
	_scoop_hull_area(next)
	_boat.change_def(next)
	walker.set_map(BoatModels.deck_map(next.model_builder))
	recycler.position = next.recycler_mount
	hold_pile.set_boat(next)
	_camera_rig.set_zoom_scale(next.camera_zoom)
	sailing_fx.reset_wake()
	_refresh_deck_gear()
	_refresh_late_gear()


func _scoop_hull_area(next: BoatDef) -> void:
	var found: Array[Vector2i] = []
	var seg: Vector4 = HullShape.hull_segment(next, _boat.global_position, _boat.heading)
	var n: int = field.gather_capsule(seg, HullShape.hull_clear_radius(next), 1 << 20, -1, found)
	if n == 0:
		return
	var coins: float = 0.0
	for t: Vector2i in found:
		var ty: int = field.remove_piece(t.x, t.y)
		if ty < 0:
			continue
		coins += Economy.coins_for_piece(field.types[ty], recycler.value_multiplier())
	GameState.count_collected(n)
	GameState.pieces_recycled += n
	GameState.add_coins(coins)
	var top: Vector3 = _boat.global_position + Vector3.UP * 1.5
	juice.flavor_popup("+%s" % Economy.format_big(coins), top, Juice.POPUP_COIN_COLOR, true)


## Adds deck gear you've bought (and moves it when the boat changes).
func _refresh_deck_gear() -> void:
	var p: Progress = GameState.progress
	var d: BoatDef = _boat.boat_def
	if p.stat(Progress.CONVEYOR, 0.0) >= 1.0:
		if conveyor == null:
			conveyor = Conveyor.new()
			conveyor.process_mode = Node.PROCESS_MODE_PAUSABLE
			_boat.add_child(conveyor)
			conveyor.setup(hold_pile, recycler, juice, feel, d)
		else:
			conveyor.set_boat(d)
	var claw: ToolDef = null
	for t: ToolDef in p.owned_tools:
		if t.kind == &"crane":
			claw = t
	# One crane with the Claw Crane, plus one per Extra Crane, up to the mounts.
	var want: int = 0
	if claw != null:
		want = mini(1 + int(p.stat(Progress.EXTRA_CRANES, 0.0)), d.crane_mounts.size())
	if _crane_boat != d:
		# A new boat: its cranes go on its own mounts.
		while not cranes.is_empty():
			var old: DeckCrane = cranes.pop_back()
			_boat.remove_child(old)
			old.queue_free()
		_crane_boat = d
	while cranes.size() > want:
		var extra: DeckCrane = cranes.pop_back()
		_boat.remove_child(extra)
		extra.queue_free()
	while cranes.size() < want:
		var c := DeckCrane.new()
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		_boat.add_child(c)
		c.position = d.crane_mounts[cranes.size()]
		c.scale = Vector3.ONE * d.crane_scale
		c.setup(claw, juice, trash_renderer, feel, recycler.hopper_local())
		cranes.append(c)
	player_control.set_cranes(cranes)
	_refresh_walk_gear()
	_boat.autopilot.level = int(p.stat(Progress.AUTOPILOT, 0.0))


## Things on deck you can't walk through that come and go with upgrades:
## the Recycler (it grows with each model) and the deck cranes' bases.
func _refresh_walk_gear() -> void:
	var map: DeckMap = walker.map
	map.clear_gear()
	var r: AABB = recycler.deck_box()
	# Tall blocks: you walk around the Recycler, you don't climb on it.
	# (Most of its outline: handles, pipes and the hopper's lip stick out over you.)
	map.add_block(Vector2(r.get_center().x, r.get_center().z), Vector2(r.size.x, r.size.z) * deck_def.gear_footprint, r.end.y + 1.5)
	for c: DeckCrane in cranes:
		var base: float = 0.5 * c.scale.y
		map.add_block(Vector2(c.position.x, c.position.z), Vector2(base, base), c.position.y + 1.2 * c.scale.y)


## Splash! You fell in. The walker puts you back on deck after a moment.
func _on_fell_overboard(where: Vector3) -> void:
	juice.splash(where, 2.2)
	_ocean.add_ripple(where, 1.5)
	hud.overboard_flash(deck_def.overboard_seconds)


## True while you look through your own eyes (not the camera behind the boat).
func is_first_person() -> bool:
	return view.is_active()


func _input(event: InputEvent) -> void:
	# The dance owns the camera. Don't let Esc, chat or a mouse drag take
	# it away halfway through (the logbook handles its own input later).
	if GameState.state == GameState.State.WIN_SEQUENCE and not event.is_action_pressed(&"toggle_fullscreen"):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if GameState.won and event.is_action_pressed(&"voyage_summary") and GameState.is_playing() and not get_tree().paused:
		show_win_summary()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"toggle_view") and GameState.is_playing() and not get_tree().paused:
		set_first_person(not view.is_active(), true)
		if view.is_active():
			view.take_mouse()
		EventBus.view_toggled.emit(view.is_active())
		get_viewport().set_input_as_handled()


func _push_static_globals() -> void:
	var look: WorldLook = world_look
	RenderingServer.global_shader_parameter_set(&"toon_shadow_tint", _linear3(look.toon_shadow_tint))
	RenderingServer.global_shader_parameter_set(&"outline_color", _linear3(look.outline_color))
	RenderingServer.global_shader_parameter_set(&"outline_params", Vector4(
			look.outline_thickness_px, look.outline_reference_distance, look.outline_min_scale, 0.0))
	RenderingServer.global_shader_parameter_set(&"cloud_shadow_params", Vector4(
			look.cloud_shadow_scale, look.cloud_shadow_coverage, look.cloud_shadow_strength,
			look.cloud_shadow_softness))


func _apply_graphics() -> void:
	var preset: QualityPreset = Settings.effective_preset()
	_sun.shadow_enabled = Settings.shadows
	_sun.directional_shadow_max_distance = preset.shadow_max_distance
	_sun.directional_shadow_split_1 = clampf(world_look.shadow_near_split_meters / maxf(preset.shadow_max_distance, 1.0), 0.05, 0.9)
	RenderingServer.directional_shadow_atlas_set_size(preset.shadow_atlas_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
			preset.shadow_filter as RenderingServer.ShadowQuality)
	_environment.glow_enabled = Settings.glow
	_ocean.set_quality(preset.ocean_inner_spacing, preset.foam_detail)
	_sky.set_cloud_count(preset.cloud_count)
	if trash_renderer != null:
		trash_renderer.apply_preset(preset)


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"graphics":
		_apply_graphics()
		if key == &"wildlife_amount" and wildlife != null:
			_add_wildlife()


func _on_quality_preset_changed(_preset: QualityPreset) -> void:
	_apply_graphics()
	if wildlife != null:
		_add_wildlife()


static func _linear3(c: Color) -> Vector3:
	var l: Color = c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
