class_name UiTheme
extends RefCounted
## The game's UI look, built in code: storybook parchment panels with chunky
## wooden borders and thick dark outlines (spec section 14.6).
## Phase 6 adds rope borders, brass accents and textures on top of this base.

const PARCHMENT := Color("f6e6bd")
const PARCHMENT_DARK := Color("e7cf98")
const WOOD := Color("8e5a2e")
const WOOD_LIGHT := Color("a96d38")
const WOOD_DARK := Color("6a3f1d")
const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const TEAL := Color("2fa79a")
const SHADOW := Color(0.05, 0.03, 0.1, 0.35)

const DISPLAY_FONT_PATH: String = "res://fonts/LilitaOne-Regular.ttf"
const BODY_FONT_PATH: String = "res://fonts/Nunito-Variable.ttf"

static var _theme: Theme
static var _display_font: Font
static var _body_fonts: Dictionary[int, Font] = {}


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Lilita One: chunky rounded display font for titles and big numbers.
static func display_font() -> Font:
	if _display_font == null:
		_display_font = _load_font(DISPLAY_FONT_PATH)
	return _display_font


## Nunito at a given weight (400 = regular, 700 = bold, 900 = black).
static func body_font(weight: int = 600) -> Font:
	if not _body_fonts.has(weight):
		var base: Font = _load_font(BODY_FONT_PATH)
		var fv := FontVariation.new()
		fv.base_font = base
		var ts: TextServer = TextServerManager.get_primary_interface()
		fv.variation_opentype = {ts.name_to_tag("wght"): weight}
		_body_fonts[weight] = fv
	return _body_fonts[weight]


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path) as Font
		if f != null:
			return f
	push_warning("UiTheme: font missing at %s, using the default font." % path)
	return ThemeDB.fallback_font


## A big cartoon label: display font, thick ink outline, soft shadow.
static func big_label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", display_font())
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", INK)
	l.add_theme_constant_override(&"outline_size", outline)
	l.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.03, 0.1, 0.4))
	l.add_theme_constant_override(&"shadow_offset_y", maxi(floori(font_size * 0.06), 2))
	return l


static func panel_box(bg: Color = PARCHMENT, border: Color = WOOD, border_w: int = 6, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = SHADOW
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	sb.set_content_margin_all(18.0)
	sb.anti_aliasing = true
	return sb


static func _button_box(bg: Color, border: Color, offset_y: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.border_width_bottom = 6
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0 + offset_y
	sb.content_margin_bottom = 8.0 - offset_y
	sb.anti_aliasing = true
	return sb


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = body_font(700)
	t.default_font_size = 20

	# Panels.
	t.set_stylebox(&"panel", &"PanelContainer", panel_box())
	t.set_stylebox(&"panel", &"Panel", panel_box())

	# Labels: dark ink on parchment.
	t.set_color(&"font_color", &"Label", INK)

	# Title label: big display font, cream with a thick ink outline.
	t.add_type(&"TitleLabel")
	t.set_type_variation(&"TitleLabel", &"Label")
	t.set_font(&"font", &"TitleLabel", display_font())
	t.set_font_size(&"font_size", &"TitleLabel", 54)
	t.set_color(&"font_color", &"TitleLabel", CREAM)
	t.set_color(&"font_outline_color", &"TitleLabel", INK)
	t.set_constant(&"outline_size", &"TitleLabel", 14)

	# Section header label.
	t.add_type(&"HeaderLabel")
	t.set_type_variation(&"HeaderLabel", &"Label")
	t.set_font(&"font", &"HeaderLabel", display_font())
	t.set_font_size(&"font_size", &"HeaderLabel", 26)
	t.set_color(&"font_color", &"HeaderLabel", WOOD_DARK)

	# Small print.
	t.add_type(&"SmallLabel")
	t.set_type_variation(&"SmallLabel", &"Label")
	t.set_font_size(&"font_size", &"SmallLabel", 15)
	t.set_color(&"font_color", &"SmallLabel", WOOD)

	# Buttons: chunky wooden blocks that "press down".
	for type_name: StringName in [&"Button", &"OptionButton"]:
		t.set_stylebox(&"normal", type_name, _button_box(WOOD, INK, 0.0))
		t.set_stylebox(&"hover", type_name, _button_box(WOOD_LIGHT, INK, 0.0))
		t.set_stylebox(&"pressed", type_name, _button_box(WOOD_DARK, INK, 2.0))
		t.set_stylebox(&"disabled", type_name, _button_box(WOOD.darkened(0.3), INK, 0.0))
		t.set_stylebox(&"focus", type_name, StyleBoxEmpty.new())
		t.set_color(&"font_color", type_name, CREAM)
		t.set_color(&"font_hover_color", type_name, Color.WHITE)
		t.set_color(&"font_pressed_color", type_name, PARCHMENT_DARK)
		t.set_color(&"font_focus_color", type_name, CREAM)
		t.set_color(&"font_outline_color", type_name, INK)
		t.set_constant(&"outline_size", type_name, 4)
	t.set_font(&"font", &"Button", display_font())
	t.set_font_size(&"font_size", &"Button", 24)

	# Check boxes: no wooden block behind them.
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		t.set_stylebox(state, &"CheckBox", StyleBoxEmpty.new())
	t.set_color(&"font_color", &"CheckBox", INK)
	t.set_color(&"font_hover_color", &"CheckBox", WOOD_DARK)
	t.set_color(&"font_pressed_color", &"CheckBox", INK)
	t.set_color(&"font_hover_pressed_color", &"CheckBox", WOOD_DARK)
	t.set_color(&"font_focus_color", &"CheckBox", INK)

	# Dropdown lists.
	var popup := panel_box(PARCHMENT, WOOD_DARK, 4, 10)
	popup.set_content_margin_all(8.0)
	t.set_stylebox(&"panel", &"PopupMenu", popup)
	var hover := StyleBoxFlat.new()
	hover.bg_color = PARCHMENT_DARK
	hover.set_corner_radius_all(6)
	t.set_stylebox(&"hover", &"PopupMenu", hover)
	t.set_color(&"font_color", &"PopupMenu", INK)
	t.set_color(&"font_hover_color", &"PopupMenu", INK)

	# Sliders: a carved groove with a brass-ish fill.
	var groove := StyleBoxFlat.new()
	groove.bg_color = PARCHMENT_DARK
	groove.border_color = WOOD
	groove.set_border_width_all(2)
	groove.set_corner_radius_all(6)
	groove.content_margin_top = 5.0
	groove.content_margin_bottom = 5.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = TEAL
	fill.border_color = WOOD
	fill.set_border_width_all(2)
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 5.0
	fill.content_margin_bottom = 5.0
	t.set_stylebox(&"slider", &"HSlider", groove)
	t.set_stylebox(&"grabber_area", &"HSlider", fill)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)

	# Tabs.
	var tab_on := _button_box(PARCHMENT, WOOD, 0.0)
	tab_on.border_width_bottom = 0
	tab_on.corner_radius_bottom_left = 0
	tab_on.corner_radius_bottom_right = 0
	var tab_off := _button_box(PARCHMENT_DARK, WOOD, 2.0)
	tab_off.border_width_bottom = 0
	tab_off.corner_radius_bottom_left = 0
	tab_off.corner_radius_bottom_right = 0
	t.set_stylebox(&"tab_selected", &"TabContainer", tab_on)
	t.set_stylebox(&"tab_unselected", &"TabContainer", tab_off)
	t.set_stylebox(&"tab_hovered", &"TabContainer", tab_off)
	var tab_panel := panel_box(PARCHMENT, WOOD, 4, 10)
	tab_panel.shadow_size = 0
	t.set_stylebox(&"panel", &"TabContainer", tab_panel)
	t.set_font(&"font", &"TabContainer", display_font())
	t.set_font_size(&"font_size", &"TabContainer", 22)
	t.set_color(&"font_selected_color", &"TabContainer", WOOD_DARK)
	t.set_color(&"font_unselected_color", &"TabContainer", WOOD)
	t.set_color(&"font_hovered_color", &"TabContainer", WOOD_DARK)
	# Phase 6: scroll bars as a wooden peg in a parchment groove.
	var groove_v := StyleBoxFlat.new()
	groove_v.bg_color = PARCHMENT_DARK
	groove_v.set_corner_radius_all(6)
	groove_v.content_margin_left = 5.0
	groove_v.content_margin_right = 5.0
	var peg := StyleBoxFlat.new()
	peg.bg_color = WOOD
	peg.border_color = INK
	peg.set_border_width_all(2)
	peg.set_corner_radius_all(6)
	peg.content_margin_left = 5.0
	peg.content_margin_right = 5.0
	var peg_hot := peg.duplicate() as StyleBoxFlat
	peg_hot.bg_color = WOOD_LIGHT
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", bar, groove_v)
		t.set_stylebox(&"scroll_focus", bar, groove_v)
		t.set_stylebox(&"grabber", bar, peg)
		t.set_stylebox(&"grabber_highlight", bar, peg_hot)
		t.set_stylebox(&"grabber_pressed", bar, peg_hot)
	return t
