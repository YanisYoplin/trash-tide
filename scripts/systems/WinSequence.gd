class_name WinSequence
extends Node
## The ending (spec section 18), in order:
##   1. the last piece is gone: the banner slams down (MilestoneShow), you
##      can't steer or grab any more, and the camera rises into a slow orbit
##   2. every animal dances round the boat (Wildlife), the sky glides into
##      the golden hour and fireworks go up all around
##   3. the stats screen (WinScreen): roll the credits, keep sailing, or
##      set off for New Ocean+
## World starts it from the 100% milestone; the pause menu can reopen the
## stats screen later.

var def: EndingDef
var world: World
var fireworks: Fireworks
var screen: WinScreen

var _dancing: bool = false
var _earned: bool = false
var _t: float = 0.0
var _first_person_before: bool = false
var _skip_layer: CanvasLayer
var _skip: Label


func setup(ending: EndingDef, the_world: World) -> void:
	def = ending
	world = the_world
	name = "WinSequence"
	process_mode = Node.PROCESS_MODE_ALWAYS
	fireworks = Fireworks.new()
	fireworks.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fireworks)
	fireworks.setup(def, world.boat_node())
	screen = WinScreen.new()
	add_child(screen)
	screen.setup(world)
	screen.credits_wanted.connect(_on_credits)
	screen.keep_sailing.connect(keep_sailing)
	screen.new_ocean_wanted.connect(_on_new_ocean)
	_skip_layer = CanvasLayer.new()
	_skip_layer.layer = 32
	_skip_layer.visible = false
	add_child(_skip_layer)
	_skip = UiTheme.big_label("", 24, UiTheme.CREAM, 8)
	EventBus.controls_changed.connect(_refresh_hint)
	_refresh_hint()
	_skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skip.offset_left = -160.0
	_skip.offset_top = -64.0
	_skip.offset_right = 160.0
	_skip.offset_bottom = -20.0
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_layer.add_child(_skip)
	set_process(false)


func _refresh_hint() -> void:
	_skip.text = InputDefaults.words("{key:pause} to skip")


## The dance, the stats screen or the credits are on.
func is_on() -> bool:
	return _dancing or screen.is_open()


## The 100% banner just slammed down.
func start() -> void:
	if is_on():
		return
	_dancing = true
	_t = 0.0
	_first_person_before = world.is_first_person()
	_earned = not GameState.won and world.field.remaining == 0 and GameState.ocean_complete()
	GameState.set_state(GameState.State.WIN_SEQUENCE)
	if _earned:
		# Settle the last catch before changing views or recording the win.
		world._hide_panels()
		world._finish_cargo()
	else:
		# A staged DevShip ending should never change the voyage.
		world.hud.visible = false
		world.stream_panel.visible = false
	if _first_person_before:
		world.set_first_person(false, true)
	var life: Wildlife = world.wildlife
	life.start_dance()
	world.deckhand.dance(life.dance_seconds(), life.def.dance_bpm, life.def.dance_lead_in)
	world.day_cycle.show_time(def.sky_time, def.sky_glide_seconds)
	fireworks.start(def.rocket_every, def.rockets_from)
	set_process(true)


func _process(delta: float) -> void:
	if not _dancing:
		return
	_t += delta
	_skip_layer.visible = _t >= def.skip_after and not get_tree().paused
	_skip.modulate.a = clampf((_t - def.skip_after) * 2.0, 0.0, 0.8)


# While the animals dance, Esc skips to the stats instead of opening the menu.
func _input(event: InputEvent) -> void:
	if is_on() and (event.is_action_pressed(&"toggle_cheats") or event.is_action_pressed(&"toggle_stream_sim")):
		get_viewport().set_input_as_handled()
	elif _dancing and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _t >= def.skip_after:
			world.wildlife.stop_dance()


## The dance is over (or skipped): show how you did.
func on_dance_finished() -> void:
	if not _dancing:
		return
	_dancing = false
	_skip_layer.visible = false
	set_process(false)
	if world.milestone_show.is_playing():
		world.milestone_show.skip_all()
	if _earned and not GameState.won:
		GameState.won = true
		if SaveSystem.enabled():
			SaveSystem.save_now()
	open_screen()


## Also called by the results key and pause menu after Keep sailing.
func open_screen() -> void:
	if is_on():
		return
	if GameState.state != GameState.State.WIN_SEQUENCE:
		if get_tree().paused:
			return
		if not GameState.won or not GameState.ocean_complete() or world.field.remaining != 0:
			return
		if not GameState.is_playing() or world.wildlife.is_dancing():
			return
		_first_person_before = world.is_first_person()
		if _first_person_before:
			world.set_first_person(false, true)
		world._hide_panels()
		world.day_cycle.show_time(def.sky_time, def.sky_glide_seconds)
	GameState.set_state(GameState.State.POST_GAME)
	world.start_orbit(false)
	fireworks.start(def.rocket_every_calm)
	screen.open()


func _on_credits() -> void:
	var credits := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	if credits != null:
		credits.open(world.stream.stats, world.music)


## Back to the clean sea, for as long as you like.
func keep_sailing() -> void:
	if not screen.can_choose():
		return
	screen.close()
	fireworks.stop()
	world.stop_orbit()
	world.day_cycle.end_show()
	world.hud.visible = true
	GameState.set_state(GameState.State.PLAYING)
	world.set_first_person(_first_person_before)
	if GameState.won and GameState.ocean_complete():
		EventBus.toast_requested.emit(InputDefaults.words("Press {key:voyage_summary} for your stats and New Ocean+."), &"info")


func _on_new_ocean() -> void:
	if not GameState.won or not GameState.ocean_complete() or world.field.remaining != 0 or not screen.can_choose():
		return
	var next: int = GameState.ocean_number + 1
	var plan: BalanceDef = screen.next_ocean
	var rental: UpgradeDef = GameState.progress.active_charter()
	var expiry: String = " Your %s ends here." % rental.display_name if rental != null else ""
	var box := StoryDialog.ask(self, "Sail to ocean %d?" % next,
			("Start at 0%% clean with %s pieces of trash. Recycler earnings rise from %.2fx to %.2fx permanently.\n\n" \
			+ "Keep your boat, fleet, gear, upgrades, skills, coins, Eco Points and lifetime records. " \
			+ "The map and milestones start fresh." + expiry) % [
			Economy.group_digits(plan.total_trash), GameState.ocean_multiplier(), GameState.next_ocean_multiplier()],
			"Set sail!", "Not yet", &"sail")
	box.answered.connect(_on_answer)


func _on_answer(yes: bool) -> void:
	if yes and screen.is_open() and GameState.won and GameState.ocean_complete() and world.field.remaining == 0:
		# Close first: a second input can't queue another world change.
		screen.close()
		world.new_ocean_requested.emit()
