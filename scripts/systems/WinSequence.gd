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
	_skip = UiTheme.big_label("Esc to skip", 24, UiTheme.CREAM, 8)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -240.0
	_skip.offset_top = -64.0
	_skip.offset_right = -28.0
	_skip.offset_bottom = -20.0
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_layer.add_child(_skip)
	set_process(false)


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
	GameState.set_state(GameState.State.WIN_SEQUENCE)
	if _first_person_before:
		world.set_first_person(false, true)
	world.hud.visible = false
	world.stream_panel.visible = false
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
	if _dancing and event.is_action_pressed(&"pause"):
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
	if GameState.percent_cleaned >= 100.0 and not GameState.won:
		GameState.won = true
		GameState.oceans_cleaned += 1
		SaveSystem.save_now()
	open_screen()


## The stats screen (also from the pause menu, once you've won).
func open_screen() -> void:
	if screen.is_open():
		return
	if GameState.state != GameState.State.WIN_SEQUENCE:
		# Opened later from the menu: bring the camera out and the sky along.
		_first_person_before = world.is_first_person()
		if _first_person_before:
			world.set_first_person(false, true)
		world.hud.visible = false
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
	screen.close()
	fireworks.stop()
	world.stop_orbit()
	world.day_cycle.end_show()
	world.hud.visible = true
	GameState.set_state(GameState.State.PLAYING)
	world.set_first_person(_first_person_before)
	SaveSystem.save_now()


func _on_new_ocean() -> void:
	var next: int = GameState.ocean_number + 1
	var plan: BalanceDef = SaveSystem.new_ocean.balance_for(world.first_balance, next)
	var box := StoryDialog.ask(self, "Sail to ocean %d?" % next,
			("It has %s pieces of trash, and every coin is worth x%s there, for good.\n\n" \
			+ "You start again in a leaky dinghy: coins, tools, boats and the Sea Chart begin fresh.") % [
			Economy.group_digits(plan.total_trash), _plain(SaveSystem.new_ocean.coin_multiplier(next))],
			"Set sail!", "Not yet", &"sail")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			SaveSystem.curtain.cover("A whole new ocean...", SaveSystem.start_new_ocean))


static func _plain(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x
