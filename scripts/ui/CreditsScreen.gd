class_name CreditsScreen
extends CanvasLayer
## The credits (Phase 9). A long page of names slides up the screen and tilts
## away over a moonlit sea toward the horizon, while the whole band plays.
##
##   * hold Space, the mouse button or Down to speed it up; Esc goes back
##   * the page is laid out once from data/credits.tres (CreditsDef): every
##     job goes to everybody, in a random order that is new every time
##   * your own numbers and your chat's top helpers and dumpers get a mention
##
## How it works: the names are ordinary labels on a long page. A SubViewport
## (a hidden little screen) photographs the part you can see each frame, and
## credits_crawl.gdshader lays that picture down in perspective.

signal closed

const DEF_PATH: String = "res://data/credits.tres"
const CRAWL_SHADER: Shader = preload("res://shaders/ui/credits_crawl.gdshader")
const SKY_SHADER: Shader = preload("res://shaders/ui/credits_sky.gdshader")
## The hidden screen's size: this much of the page is visible at once.
const PAGE := Vector2i(1200, 2600)
const FADE_SECONDS: float = 0.6
const HEADING := Color("ffd23f")
const JOB := Color("8fe3d6")
const NAMES := Color("fff4d8")
const QUIET := Color("c3cbf5")

var def: CreditsDef
var ending: EndingDef

var _root: Control
var _sky_mat: ShaderMaterial
var _crawl_mat: ShaderMaterial
var _crawl: ColorRect
var _view: SubViewport
var _page: VBoxContainer
var _hint: Label
var _the_end: Label
var _open: bool = false
var _leaving: bool = false
var _y: float = 0.0
var _time: float = 0.0
var _done_for: float = 0.0
var _job: int = 0
var _music: MusicDirector
var _fast_button: bool = false
var pad_input: GamepadInput


func setup(credits: CreditsDef, ending_def: EndingDef) -> void:
	def = credits if credits != null else CreditsDef.new()
	ending = ending_def if ending_def != null else EndingDef.new()
	name = "CreditsScreen"
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"credits")
	EventBus.controls_changed.connect(_refresh_hint)
	visible = false
	set_process(false)


func is_open() -> bool:
	return _open


## 0 = just started, 1 = the last line has scrolled by.
func progress() -> float:
	if _page == null or _page.size.y <= 0.0:
		return 0.0
	return clampf(_y / (_page.size.y + float(PAGE.y) * 0.35), 0.0, 1.0)


## Rolls the credits from the top. `stats` = this session's chat (or null).
func open(stats: StreamStats = null, music: MusicDirector = null) -> void:
	if _open:
		return
	_open = true
	_fast_button = false
	_leaving = false
	_build(stats)
	_y = 0.0
	_time = 0.0
	_done_for = 0.0
	_music = music
	if _music != null:
		_music.full_band = true
	visible = true
	set_process(true)
	_root.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_root, "modulate:a", 1.0, FADE_SECONDS)
	AudioBus.play(&"chart_open")


func close() -> void:
	if not _open or _leaving:
		return
	_leaving = true
	if _music != null:
		_music.full_band = false
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_root, "modulate:a", 0.0, FADE_SECONDS * 0.7)
	tw.tween_callback(_gone)
	closed.emit()


func _gone() -> void:
	_open = false
	visible = false
	set_process(false)
	# The page is big: only keep it while it's on screen.
	_root.queue_free()
	_root = null
	_page = null


## Jumps ahead (dev screenshots): 0..1 through the page.
func jump_to(share: float) -> void:
	_y = share * (_page.size.y + float(PAGE.y) * 0.35)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	# Credits consume input before GamepadInput can turn Back into pause.
	if pad_input != null:
		pad_input.track_device(event)
	var pad := event as InputEventJoypadButton
	if pad != null and pad.button_index == JOY_BUTTON_A:
		_fast_button = pad.pressed
	if event.is_action_pressed(&"pause") or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B):
		close()
	# Nothing behind the credits hears the keyboard, mouse or controller.
	if not event.is_action(&"toggle_fullscreen"):
		get_viewport().set_input_as_handled()


func _refresh_hint() -> void:
	if not is_instance_valid(_hint):
		return
	var back: String = PadGlyphs.button_text(JOY_BUTTON_B) if InputDefaults.using_pad else InputDefaults.hint(&"pause")
	var fast: String = PadGlyphs.button_text(JOY_BUTTON_A) if InputDefaults.using_pad else InputDefaults.hint(&"jump")
	_hint.text = "Hold %s to go faster  ·  %s to go back." % [fast, back]


func _is_fast() -> bool:
	if InputDefaults.using_pad:
		return _fast_button or Input.is_action_pressed(&"sail_back")
	return Input.is_action_pressed(&"jump") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			or Input.is_action_pressed(&"sail_back") or Input.is_action_pressed(&"ui_accept")


func _process(delta: float) -> void:
	var real: float = minf(delta / maxf(Engine.time_scale, 0.01), 0.1)
	_time += real
	var screen: Vector2 = _root.size
	_sky_mat.set_shader_parameter(&"now", _time)
	_sky_mat.set_shader_parameter(&"screen_size", screen)
	_crawl_mat.set_shader_parameter(&"screen_size", screen)
	var end: float = _page.size.y + float(PAGE.y) * 0.35
	if _y < end:
		_y += real * ending.crawl_speed * (ending.crawl_fast if _is_fast() and _time > 0.8 else 1.0)
	else:
		_done_for += real
		# The last names fade, then the goodbye bounces in.
		_crawl_mat.set_shader_parameter(&"alpha", clampf(1.0 - _done_for / 0.9, 0.0, 1.0))
		var t: float = maxf(_done_for - 0.7, 0.0)
		_the_end.modulate.a = clampf(t / 0.3, 0.0, 1.0)
		var s: float = 1.0 + 0.4 * exp(-t * 5.0) * cos(t * 14.0)
		_the_end.pivot_offset = _the_end.size * 0.5
		_the_end.scale = Vector2(s, s)
		if _done_for > ending.hold_end_seconds:
			close()
	_page.position.y = float(PAGE.y) - _y
	_hint.modulate.a = clampf(6.0 - _time, 0.0, 1.0) * 0.85


# =============================================================================
# Laying out the page
# =============================================================================

func _build(stats: StreamStats) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_root.add_child(_full_rect(_sky_mat))
	# The hidden screen the page is drawn on.
	_view = SubViewport.new()
	_view.size = PAGE
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_root.add_child(_view)
	_page = VBoxContainer.new()
	_page.custom_minimum_size = Vector2(PAGE.x, 0)
	_page.size = Vector2(PAGE.x, 0)
	_page.position = Vector2(0.0, PAGE.y)
	_page.add_theme_constant_override(&"separation", 0)
	_page.theme = UiTheme.get_theme()
	_view.add_child(_page)
	_crawl_mat = ShaderMaterial.new()
	_crawl_mat.shader = CRAWL_SHADER
	_crawl_mat.set_shader_parameter(&"page", _view.get_texture())
	_crawl_mat.set_shader_parameter(&"page_size", Vector2(PAGE))
	_crawl = _full_rect(_crawl_mat)
	_root.add_child(_crawl)
	_the_end = UiTheme.big_label(def.goodbye, 150, HEADING, 34)
	_the_end.set_anchors_preset(Control.PRESET_FULL_RECT)
	_the_end.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_the_end.modulate.a = 0.0
	_root.add_child(_the_end)
	_hint = UiTheme.big_label("", 24, NAMES, 8)
	_refresh_hint()
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 18.0
	_hint.offset_right = -28.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_hint)
	_fill_page(stats)


func _full_rect(mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.material = mat
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _fill_page(stats: StreamStats) -> void:
	_job = 0
	def.shuffle_again()
	var logo := TitleLogo.new()
	logo.letter_size = 190
	var row := CenterContainer.new()
	row.add_child(logo)
	_page.add_child(row)
	_gap(90)
	for p: String in def.opening:
		_paragraph(p, 52)
		_gap(46)
	_gap(120)
	for s: CreditsSection in def.sections:
		_section(s)
	_your_part()
	if stats != null:
		_chat_part(stats)
	_made_with()
	for p: String in def.closing:
		_paragraph(p, 46)
		_gap(40)
	_gap(120)
	_line("A game by", 46, QUIET, 10)
	_line(def.names_line(_job), 92, HEADING, 22)
	_line("(in whichever order you like)", 38, QUIET, 9)


func _section(s: CreditsSection) -> void:
	if s.picture != &"":
		_picture(s.picture)
	_line(s.title.to_upper(), 88, HEADING, 22)
	if s.note != "":
		_line(s.note, 38, QUIET, 9)
	_gap(56)
	for job: String in s.jobs:
		_line(job, 48, JOB, 12)
		_line(def.names_line(_job), 78, NAMES, 18)
		_gap(40)
		_job += 1
	_gap(130)


## The player gets a credit too.
func _your_part() -> void:
	_picture(&"captain")
	_line("AND STARRING", 88, HEADING, 22)
	_gap(50)
	_line("The Deckhand", 44, JOB, 11)
	_line("YOU", 110, NAMES, 24)
	_gap(40)
	if GameState.pieces_collected > 0:
		_line("Pieces of trash personally picked up", 44, JOB, 11)
		_line(Economy.group_digits(GameState.pieces_collected), 74, NAMES, 17)
		_gap(40)
	if GameState.golden_ducks > 0:
		_line("Golden ducks rescued", 44, JOB, 11)
		_line(str(GameState.golden_ducks), 74, NAMES, 17)
		_gap(40)
	_line("The Ocean", 44, JOB, 11)
	_line("Itself", 74, NAMES, 17)
	_gap(130)


## Spec 18: your chat's top helpers and saboteurs are in the credits.
func _chat_part(stats: StreamStats) -> void:
	for k: int in 2:
		var kind: StringName = &"help" if k == 0 else &"sabotage"
		var top: Array = stats.top(kind, 8)
		if top.is_empty():
			continue
		_picture(&"heart" if k == 0 else &"chat")
		_line("CHAT'S TOP HELPERS" if k == 0 else "CHAT'S MOST WANTED", 88, HEADING, 22)
		_line("They cleaned. We cried." if k == 0 else "They dumped trash in the sea. On purpose.", 38, QUIET, 9)
		_gap(50)
		for e: Array in top:
			_line(String(e[0]), 70, NAMES, 17)
			_line("%s pieces" % Economy.group_digits(int(e[1])), 40, JOB, 10)
			_gap(26)
		_gap(120)


func _made_with() -> void:
	_picture(&"gears")
	_line("MADE WITH", 88, HEADING, 22)
	_gap(50)
	_line("Godot Engine", 74, NAMES, 17)
	_line("free and open source, under the MIT license  ·  godotengine.org", 38, JOB, 9)
	_gap(40)
	_line("Lilita One  and  Nunito", 74, NAMES, 17)
	_line("fonts by Juan Montoreano and The Nunito Project Authors (OFL)", 38, JOB, 9)
	_gap(130)


func _line(text: String, font_size: int, color: Color, outline: int) -> void:
	var l: Label = UiTheme.big_label(text, font_size, color, outline)
	# A very long name (thanks, chat) shrinks to fit the page.
	var wide: float = UiTheme.display_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if wide > float(PAGE.x) - 60.0:
		l.add_theme_font_size_override(&"font_size", int(float(font_size) * (float(PAGE.x) - 60.0) / wide))
	_page.add_child(l)


func _paragraph(text: String, font_size: int) -> void:
	var l: Label = UiTheme.big_label(text, font_size, NAMES, 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var side := MarginContainer.new()
	side.add_theme_constant_override(&"margin_left", 70)
	side.add_theme_constant_override(&"margin_right", 70)
	side.add_child(l)
	_page.add_child(side)


func _picture(icon: StringName) -> void:
	var row := CenterContainer.new()
	var pic := IconView.new()
	pic.icon = icon
	pic.custom_minimum_size = Vector2(190, 190)
	row.add_child(pic)
	_page.add_child(row)
	_gap(24)


func _gap(pixels: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0.0, pixels)
	_page.add_child(c)
