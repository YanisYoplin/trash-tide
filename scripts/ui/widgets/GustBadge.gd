class_name GustBadge
extends Control
## Bottom right, once you own Nitro Gust (sea chart): a round wind button
## with its control underneath. A shadow sweeps round it while the gust recharges;
## when it's ready the rim turns gold and the button gives a little hop.

const SIZE: float = 78.0
const HINT_WIDTH: float = SIZE + 32.0
const PIE_STEPS: int = 28
const INK := Color("2b1a0e")
const PARCHMENT := Color("f6e6bd")
const WOOD := Color("8e5a2e")
const GOLD := Color("ffd23f")
const RECHARGE := Color(0.1, 0.06, 0.12, 0.45)

## Reads how ready the gust is (0..1). Set by the HUD.
var charge_source: Callable
var _drawn: float = -1.0
var _pop: float = 0.0
var _pie := PackedVector2Array()
var _font: Font
var _hint: String
var _hint_size: int


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE + 26.0)
	size = custom_minimum_size
	_pie.resize(PIE_STEPS + 2)
	_font = UiTheme.display_font()


func _ready() -> void:
	visible = false
	EventBus.skills_changed.connect(_on_skills_changed)
	EventBus.controls_changed.connect(_name_keys)
	_name_keys()
	_on_skills_changed()


func _name_keys() -> void:
	_hint = InputDefaults.hint(&"dash").replace("Left stick click", "LS click")
	_hint_size = 20
	while _hint_size > 13 and _font.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, _hint_size).x > HINT_WIDTH:
		_hint_size -= 1
	queue_redraw()


func _on_skills_changed() -> void:
	visible = GameState.progress != null and GameState.progress.perk(Progress.PERK_NITRO)


func _process(delta: float) -> void:
	if not visible or not charge_source.is_valid():
		return
	var charge: float = charge_source.call()
	if charge >= 1.0 and _drawn < 1.0 and _drawn >= 0.0:
		_pop = 1.0
	if _pop > 0.0 or charge != _drawn:
		_pop = move_toward(_pop, 0.0, delta * 3.0)
		_drawn = charge
		queue_redraw()


func _draw() -> void:
	var charge: float = maxf(_drawn, 0.0)
	var ready_now: bool = charge >= 1.0
	var r: float = SIZE * 0.5 * (1.0 + _pop * 0.14)
	var c := Vector2(SIZE * 0.5, SIZE * 0.5 - sin(_pop * PI) * 8.0)
	draw_circle(c + Vector2(0.0, 4.0), r, Color(0.05, 0.03, 0.1, 0.35), true, -1.0, true)
	draw_circle(c, r, GOLD if ready_now else WOOD, true, -1.0, true)
	draw_circle(c, r - 5.0, PARCHMENT, true, -1.0, true)
	var icon: float = r * 1.2
	ShopIcons.paint(self, &"wind", Rect2(c - Vector2(icon, icon) * 0.5, Vector2(icon, icon)), 0.0 if ready_now else 0.35)
	if not ready_now:
		_pie[0] = c
		for k: int in PIE_STEPS + 1:
			var a: float = -PI * 0.5 + TAU * (1.0 - charge) * float(k) / float(PIE_STEPS)
			_pie[k + 1] = c + Vector2(cos(a), sin(a)) * (r - 5.0)
		if charge < 0.985:
			draw_colored_polygon(_pie, RECHARGE)
	var at := Vector2((SIZE - HINT_WIDTH) * 0.5, SIZE + 18.0)
	draw_string_outline(_font, at, _hint, HORIZONTAL_ALIGNMENT_CENTER, HINT_WIDTH, _hint_size, 7, INK)
	draw_string(_font, at, _hint, HORIZONTAL_ALIGNMENT_CENTER, HINT_WIDTH, _hint_size, GOLD if ready_now else Color("fff4d8"))
