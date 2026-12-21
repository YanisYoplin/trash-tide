class_name ButtonSquash
extends Node
## "Buttons squash when pressed" (spec 14.6). Watches the whole game for new
## buttons and gives each one a cartoon squash: pressed = squished flat and
## wide, let go = it springs back taller, wobbles and settles.
## One of these lives in the World; it hooks buttons made at any time.
## Phase 7: every button also clicks (and ticks softly when the mouse rolls
## over it), a greyed-out button (can't afford it) answers "nuh-uh", and
## switching tabs turns a page.

const DOWN_SCALE := Vector2(1.07, 0.88)
const DOWN_SECONDS: float = 0.06
const UP_SCALE := Vector2(0.95, 1.07)
const UP_SECONDS: float = 0.07
const SETTLE_SECONDS: float = 0.22
const TWEEN_META: StringName = &"squash_tween"


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_hook_all(get_tree().root)


func _hook_all(n: Node) -> void:
	_on_node_added(n)
	for c: Node in n.get_children():
		_hook_all(c)


func _on_node_added(n: Node) -> void:
	if n is TabContainer:
		var tabs := n as TabContainer
		if not tabs.tab_changed.is_connected(_on_tab_changed):
			tabs.tab_changed.connect(_on_tab_changed)
		return
	if not (n is BaseButton):
		return
	var any := n as BaseButton
	if not any.pressed.is_connected(_on_pressed):
		any.pressed.connect(_on_pressed)
		any.mouse_entered.connect(_on_hover.bind(any))
		any.gui_input.connect(_on_button_input.bind(any))
	# Check boxes are toggles drawn as ticks: squashing them looks odd.
	if not (n is Button) or n is CheckBox or n is CheckButton:
		return
	var b := n as Button
	if b.button_down.is_connected(_on_down):
		return
	b.button_down.connect(_on_down.bind(b))
	b.button_up.connect(_on_up.bind(b))


func _on_pressed() -> void:
	AudioBus.play(&"ui_click")


func _on_hover(b: BaseButton) -> void:
	if not b.disabled:
		AudioBus.play(&"ui_hover")


## A click on a greyed-out button: "nuh-uh".
func _on_button_input(event: InputEvent, b: BaseButton) -> void:
	var mb := event as InputEventMouseButton
	if b.disabled and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		AudioBus.play(&"cant_afford")


func _on_tab_changed(_tab: int) -> void:
	AudioBus.play(&"page_turn")


func _on_down(b: Button) -> void:
	var tw: Tween = _fresh_tween(b)
	tw.tween_property(b, "scale", DOWN_SCALE, DOWN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_up(b: Button) -> void:
	var tw: Tween = _fresh_tween(b)
	tw.tween_property(b, "scale", UP_SCALE, UP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, SETTLE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Stops the button's last squash and starts a new one around its middle.
func _fresh_tween(b: Button) -> Tween:
	if b.has_meta(TWEEN_META):
		var old: Tween = b.get_meta(TWEEN_META) as Tween
		if old != null and old.is_valid():
			old.kill()
	b.pivot_offset = b.size * 0.5
	var tw: Tween = b.create_tween()
	# Menus work while the game is paused, so the squash must too.
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	b.set_meta(TWEEN_META, tw)
	return tw
