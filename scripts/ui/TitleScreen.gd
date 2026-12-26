class_name TitleScreen
extends CanvasLayer
## The title screen (spec section 5): the logo and a few big buttons over your
## own ocean, with the camera circling your boat. If there's a saved game the
## first button carries on with it. The version number is in the corner.

signal continue_wanted
signal new_game_wanted
signal settings_wanted
signal credits_wanted
signal quit_wanted

const LOGO_SIZE: int = 104
const SLIDE_SECONDS: float = 0.45
const BUTTON_SIZE := Vector2(340, 66)

var choices := MenuChoices.new()
var _root: Control
var _logo: TitleLogo
var _items: Array[Control] = []
var _t: float = 0.0


## `summary` = the saved game in one line ("" = there isn't one).
func setup(summary: String) -> void:
	name = "TitleScreen"
	layer = 48
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# A soft shade down the left side, so the buttons stand out from the sea.
	var shade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0, Color(0.03, 0.09, 0.28, 0.62))
	ramp.gradient.set_color(1, Color(0.03, 0.09, 0.28, 0.0))
	shade.texture = ramp
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 900.0
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var col := VBoxContainer.new()
	col.position.x = 64.0
	col.custom_minimum_size.x = float(LOGO_SIZE) * 5.6
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 13)
	_root.add_child(col)
	_root.resized.connect(_fit.bind(col))
	col.minimum_size_changed.connect(_fit.bind(col))
	_logo = TitleLogo.new()
	_logo.letter_size = LOGO_SIZE
	_logo.pop = 0.0
	col.add_child(_logo)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	col.add_child(gap)
	if summary != "":
		_button(col, "Continue", continue_wanted)
		var info: Label = UiTheme.big_label(summary, 21, UiTheme.CREAM, 7)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(info)
		_items.append(info)
		_button(col, "New Game", new_game_wanted)
	else:
		_button(col, "Set Sail!", new_game_wanted)
	_button(col, "Settings", settings_wanted)
	_button(col, "Credits", credits_wanted)
	_button(col, "Quit", quit_wanted)
	var version: Label = UiTheme.big_label("v%s" % ProjectSettings.get_setting("application/config/version", "?"),
			20, UiTheme.CREAM, 7)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -240.0
	version.offset_top = -48.0
	version.offset_right = -24.0
	version.offset_bottom = -16.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(version)
	var prompt: Label = UiTheme.big_label("", 23, UiTheme.CREAM, 7)
	prompt.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	prompt.offset_left = 64.0
	prompt.offset_top = -52.0
	_root.add_child(prompt)
	EventBus.controls_changed.connect(_name_keys.bind(prompt))
	_name_keys(prompt)


## Leave room for the hints, even with Continue and large text enabled.
func _fit(col: VBoxContainer) -> void:
	var height: float = maxf(1.0, _root.size.y - 84.0)
	col.reset_size()
	col.scale = Vector2.ONE * minf(1.0, height / maxf(col.size.y, 1.0))
	col.position.y = roundf(clampf((_root.size.y - col.size.y * col.scale.y) * 0.5, 12.0,
			12.0 + height - col.size.y * col.scale.y))


func _name_keys(prompt: Label) -> void:
	prompt.visible = InputDefaults.using_pad
	prompt.text = "Left stick or D-pad: move   ·   %s: select" % PadGlyphs.button_text(JOY_BUTTON_A)


func _button(col: Control, text: String, wanted: Signal) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override(&"font_size", 30)
	choices.add(b)
	b.pressed.connect(func() -> void:
		if can_choose():
			choices.reset_input()
			wanted.emit())
	col.add_child(b)
	_items.append(b)


func _ready() -> void:
	add_to_group(&"title_screen")
	choices.focus_first()


func can_choose() -> bool:
	if not _root.is_visible_in_tree() or is_queued_for_deletion() or GameState.state != GameState.State.TITLE:
		return false
	var curtain := SaveSystem.get_node_or_null(^"Curtain") as Curtain
	return (curtain == null or not curtain.is_up()) and StoryDialog.active == null


## Hidden while the settings or credits are on top.
func set_shown(on: bool) -> void:
	_root.visible = on
	if on:
		choices.focus_first()


# Esc on the title does nothing (the pause menu belongs to the game).
func _input(event: InputEvent) -> void:
	if _root.visible and event.is_action_pressed(&"pause") \
			and StoryDialog.active == null:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	_logo.pop = clampf(_t / 0.9, 0.0, 1.0)
	# The buttons fade in one after another.
	for i: int in _items.size():
		_items[i].modulate.a = clampf((_t - 0.35 - float(i) * 0.09) / SLIDE_SECONDS, 0.0, 1.0)
