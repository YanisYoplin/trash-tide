class_name Toasts
extends CanvasLayer
## Little messages that fade in near the top of the screen and leave again
## ("Your save was damaged, so we loaded a backup. Phew!"). Anything can ask
## for one with EventBus.toast_requested. Kinds: &"info", &"good", &"warning".

const SHOW_SECONDS: float = 5.5
const SLIDE_SECONDS: float = 0.3
const MAX_SHOWN: int = 3
## From the top of the screen: under the % sign while playing, else at the top.
const TOP_PLAYING: float = 214.0
const TOP: float = 24.0
const EDGES: Dictionary[StringName, Color] = {
	&"info": UiTheme.WOOD, &"good": Color("2f7a2a"), &"warning": Color("b5432a"),
}

var _col: VBoxContainer


func _ready() -> void:
	name = "Toasts"
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_col = VBoxContainer.new()
	_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_theme_constant_override(&"separation", 10)
	root.add_child(_col)
	EventBus.toast_requested.connect(show_toast)


func count() -> int:
	return _col.get_child_count()


func show_toast(text: String, kind: StringName) -> void:
	while _col.get_child_count() >= MAX_SHOWN:
		var oldest: Node = _col.get_child(0)
		_col.remove_child(oldest)
		oldest.queue_free()
	_col.offset_top = TOP_PLAYING if GameState.is_playing() else TOP
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = UiTheme.panel_box(UiTheme.PARCHMENT, EDGES.get(kind, UiTheme.WOOD), 5, 16)
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	p.add_theme_stylebox_override(&"panel", box)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", 22)
	p.add_child(l)
	row.add_child(p)
	_col.add_child(row)
	p.modulate.a = 0.0
	var tw: Tween = row.create_tween().set_ignore_time_scale(true)
	tw.tween_property(p, "modulate:a", 1.0, SLIDE_SECONDS)
	tw.tween_interval(SHOW_SECONDS)
	tw.tween_property(p, "modulate:a", 0.0, SLIDE_SECONDS * 2.0)
	tw.tween_callback(row.queue_free)
