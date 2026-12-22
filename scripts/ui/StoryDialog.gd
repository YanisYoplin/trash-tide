class_name StoryDialog
extends CanvasLayer
## A little storybook box that asks a question ("Start over?") or tells you
## something ("While you were away..."). It appears over everything, answers
## once with `answered(yes)`, and then removes itself.
##
##     var box := StoryDialog.ask(self, "Start over?", "...", "Yes!", "No, keep it")
##     box.answered.connect(func(yes: bool) -> void: ...)

signal answered(yes: bool)

const POP_SECONDS: float = 0.28
const WIDTH: float = 620.0

var _panel: PanelContainer
var _no: Button
var _done: bool = false


## `no` = "" makes it a one-button message. `icon` = a ShopIcons picture.
static func ask(parent: Node, title: String, text: String, yes: String, no: String = "",
		icon: StringName = &"") -> StoryDialog:
	var d := StoryDialog.new()
	d._build(title, text, yes, no, icon)
	parent.add_child(d)
	return d


func _build(title: String, text: String, yes: String, no: String, icon: StringName) -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "StoryDialog"
	add_to_group(&"story_dialog")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.2, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(WIDTH, 0.0)
	_panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD, 7, 18))
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 16)
	_panel.add_child(col)
	var head := Label.new()
	head.theme_type_variation = &"TitleLabel"
	head.add_theme_font_size_override(&"font_size", 46)
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(head)
	if icon != &"":
		var row := CenterContainer.new()
		col.add_child(row)
		var pic := IconView.new()
		pic.icon = icon
		pic.bob = 4.0
		pic.custom_minimum_size = Vector2(110, 110)
		row.add_child(pic)
	var body := Label.new()
	body.text = text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override(&"font_size", 22)
	col.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 18)
	col.add_child(buttons)
	if no != "":
		_no = _button(no, false)
		buttons.add_child(_no)
	buttons.add_child(_button(yes, true))


func _button(text: String, value: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 0)
	b.pressed.connect(_answer.bind(value))
	return b


func _ready() -> void:
	AudioBus.play(&"ui_open")
	_panel.pivot_offset = Vector2(WIDTH * 0.5, 150.0)
	_panel.scale = Vector2(0.85, 0.85)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Esc = the safe answer (or closes a message). Nothing behind it sees keys.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_answer(_no == null)
	if event is InputEventKey or event is InputEventJoypadButton:
		if not event.is_action(&"ui_accept"):
			get_viewport().set_input_as_handled()


func _answer(yes: bool) -> void:
	if _done:
		return
	_done = true
	answered.emit(yes)
	queue_free()
