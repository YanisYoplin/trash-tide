class_name WinScreen
extends CanvasLayer
## The results stay under the credits and the New Ocean+ question. WinSequence
## owns the camera and game state; WinSummary lays out the captain's log.

signal credits_wanted
signal keep_sailing
signal new_ocean_wanted

var world: World
var next_ocean: BalanceDef
var _book: WinSummary
var choices: MenuChoices


func setup(the_world: World) -> void:
	world = the_world
	name = "WinScreen"
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return _book != null


func open() -> void:
	if is_open():
		return
	world.view.release_mouse()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_book = WinSummary.new()
	add_child(_book)
	# Both the log and the confirmation should describe the same map,
	# even when an imported save used a different growth rule.
	next_ocean = GameState.ocean_balance(world.first_balance, GameState.ocean_number + 1,
			GameState.OCEANS.next_seed(GameState.ocean_seed), GameState.next_grid_override())
	_book.setup(world, next_ocean)
	choices = MenuChoices.new()
	choices.horizontal = true
	choices.buttons.assign([_book.credits, _book.stay])
	if _book.sail != null:
		choices.buttons.append(_book.sail)
	_book.credits.pressed.connect(_choose.bind(credits_wanted))
	_book.stay.pressed.connect(_choose.bind(keep_sailing))
	if _book.sail != null:
		_book.sail.pressed.connect(_choose.bind(new_ocean_wanted))
	AudioBus.play(&"banner_slam")


func close() -> void:
	if not is_open():
		return
	visible = false
	_book.queue_free()
	_book = null
	choices = null


## A question or a credits crawl takes priority over the focused button
## underneath it, even if the player holds Enter or presses Esc twice.
func can_choose() -> bool:
	if not is_open() or get_tree().get_first_node_in_group(&"story_dialog") != null:
		return false
	var credits := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	return credits == null or not credits.is_open()


func _choose(choice: Signal) -> void:
	if can_choose():
		choice.emit()


func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed(&"pause") and can_choose():
		get_viewport().set_input_as_handled()
		keep_sailing.emit()


## Short version for Continue on the title screen.
static func long_time(seconds: float) -> String:
	var s: int = int(seconds)
	@warning_ignore("integer_division")
	var hours: int = s / 3600
	@warning_ignore("integer_division")
	var minutes: int = (s / 60) % 60
	if hours > 0:
		return "%d h %d min" % [hours, minutes]
	return "%d min %d s" % [minutes, s % 60]
