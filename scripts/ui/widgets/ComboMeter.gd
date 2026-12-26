class_name ComboMeter
extends Control
## The combo meter (Phase 3), under the coin counter: "x1.8 COMBO" with a
## fuse that burns down. Grab again before it runs out and the number climbs
## (and changes color: cream, gold, orange, red, hot pink at x3). When it runs
## out it says how far you got, then fades away. A single grab isn't a combo:
## the meter shows up from the second quick grab (CHAIN_GRABS).

const FUSE := Vector2(190.0, 12.0)
const INK := Color("2b1a0e")
const FUSE_BACK := Color(0.17, 0.1, 0.06, 0.6)
const LINGER: float = 1.4
## Grabs in a row before the meter shows.
const CHAIN_GRABS: float = 2.0

var feel: FeelDef
# The Recycler can finish after the fuse runs out. The receipt has its own
# fade, and groups nearby payments instead of spawning a popup per piece.
var _bonus: Label
var _paid: float = 0.0
var _receipt_left: float = 0.0
var _receipt_dirty: bool = false
var _value: Label
var _word: Label
var _multiplier: float = 1.0
var _pop: float = 0.0
var _linger: float = 0.0
var _alpha: float = 0.0
var _share: float = 0.0


func setup(game_feel: FeelDef) -> void:
	feel = game_feel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(FUSE.x, 66.0)
	_value = _make_label(44, 11)
	_value.position = Vector2(0.0, -6.0)
	_word = _make_label(22, 7)
	_word.text = "COMBO"
	add_child(_value)
	add_child(_word)
	_bonus = _make_label(20, 7)
	_bonus.add_theme_color_override(&"font_color", Color("ffd23f"))
	_bonus.position = Vector2(0.0, custom_minimum_size.y + 4.0)
	_bonus.modulate.a = 0.0
	add_child(_bonus)
	_value.modulate.a = 0.0
	_word.modulate.a = 0.0
	self_modulate.a = 0.0
	EventBus.combo_bonus_paid.connect(_on_bonus_paid)
	EventBus.combo_changed.connect(_on_combo)
	EventBus.combo_ended.connect(_on_ended)


func _on_bonus_paid(coins: float) -> void:
	if _receipt_left <= 0.0:
		_paid = 0.0
	_paid += coins
	_receipt_left = LINGER
	_receipt_dirty = true


func _on_combo(multiplier: float) -> void:
	if GameState.combo == null or GameState.combo.count < CHAIN_GRABS:
		return
	var climbed: bool = multiplier > _multiplier + 0.001
	_multiplier = multiplier
	_value.text = "x%.1f" % multiplier
	_word.text = "COMBO"
	_place_word()
	if climbed:
		_pop = 1.0
	_linger = 0.0
	var c: Color = _color_for(multiplier)
	_value.add_theme_color_override(&"font_color", c)


func _on_ended(best: float) -> void:
	# Only a combo that was on screen gets a goodbye.
	if _alpha <= 0.0 or _multiplier <= 1.0001:
		return
	_multiplier = 1.0
	_word.text = "BEST x%.1f" % best if best >= 2.0 else "COMBO OVER"
	_place_word()
	_linger = LINGER


func _process(delta: float) -> void:
	var c: Combo = GameState.combo
	var active: bool = c != null and c.is_active() and c.count >= CHAIN_GRABS
	_share = c.remaining_share() if active else 0.0
	_linger = maxf(_linger - delta, 0.0)
	var want: float = 1.0 if active or _linger > 0.0 else 0.0
	_alpha = move_toward(_alpha, want, delta * (6.0 if want > 0.0 else 2.0))
	self_modulate.a = _alpha
	_value.modulate.a = _alpha
	_word.modulate.a = _alpha
	if _receipt_dirty:
		var amount: String = Economy.format_bonus(_paid)
		_bonus.text = "Combo: %s gold" % (amount if amount.begins_with("<") else "+" + amount)
		_receipt_dirty = false
	if _receipt_left > 0.0:
		_receipt_left = maxf(_receipt_left - delta, 0.0)
		_bonus.modulate.a = minf(1.0, _receipt_left * 2.0)
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	var s: float = 1.0 + _pop * 0.35
	_value.pivot_offset = _value.size * Vector2(0.0, 0.5)
	_value.scale = Vector2(s, s)
	if _alpha > 0.0:
		queue_redraw()


func _draw() -> void:
	var y: float = 52.0
	var back := Rect2(Vector2(0.0, y), FUSE)
	draw_rect(back.grow(2.0), INK)
	draw_rect(back, FUSE_BACK)
	if _share > 0.0:
		var c: Color = _color_for(_multiplier)
		draw_rect(Rect2(back.position, Vector2(FUSE.x * _share, FUSE.y)), c)
		# The spark at the burning end.
		var tip := Vector2(FUSE.x * _share, y + FUSE.y * 0.5)
		draw_circle(tip, 7.0 + sin(Time.get_ticks_msec() * 0.03) * 1.5, Color("fff4d8"))
		draw_circle(tip, 4.0, Color("ffd23f"))


func _color_for(m: float) -> Color:
	var cols: PackedColorArray = feel.combo_colors
	if cols.is_empty():
		return Color.WHITE
	var steps: float = float(cols.size() - 1)
	var u: float = clampf((m - 1.0) / 2.0, 0.0, 1.0) * steps
	var i: int = mini(int(floor(u)), cols.size() - 2) if cols.size() > 1 else 0
	if cols.size() == 1:
		return cols[0]
	return cols[i].lerp(cols[i + 1], u - float(i))


func _place_word() -> void:
	_word.position = Vector2(_value.get_minimum_size().x + 10.0, 10.0)


func _make_label(font_size: int, outline: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", UiTheme.display_font())
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", Color("fff4d8"))
	l.add_theme_color_override(&"font_outline_color", INK)
	l.add_theme_constant_override(&"outline_size", outline)
	return l
