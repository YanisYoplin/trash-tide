class_name TitleLogo
extends Control
## The game's logo (spec 19: "original, toon-styled wordmark built from
## fonts/shapes"). "TRASH" in wobbly letters, each painted a different trash
## color, bobbing on its own beat; "TIDE" below in big ocean blue riding a curly
## wave with foam. A little bottle floats beside it. All drawn in code with the
## bundled Lilita One font.

const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const TIDE_BLUE := Color("2f7fe0")
const TIDE_LIGHT := Color("6fc3ff")
const FOAM := Color("ffffff")
const WAVE_DEEP := Color("1f5fb8")
const BOTTLE := Color("8fd9c9")
const BOTTLE_CAP := Color("ef5a3c")
## One color per letter of "TRASH" (bottle-cap red, duck yellow, crate green,
## jug blue, bag pink).
const TRASH_COLORS: Array[Color] = [
	Color("ef5a3c"), Color("ffc93c"), Color("5cc45a"), Color("4aa3f0"), Color("f58fb8"),
]
const TOP_WORD: String = "TRASH"
const BOTTOM_WORD: String = "TIDE"
const WAVE_POINTS: int = 48

## Size of the top word's letters (the rest scales with it).
@export var letter_size: int = 150
## 0..1: how far the logo has "popped in" (the splash animates it).
var pop: float = 1.0

var _font: Font
var _time: float = 0.0
var _wave := PackedVector2Array()
var _foam := PackedVector2Array()
var _outline := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiTheme.display_font()
	# The wave is a closed blob: its wavy top edge, then its wavy bottom edge back.
	_wave.resize((WAVE_POINTS + 1) * 2)
	_foam.resize(WAVE_POINTS + 1)
	_outline.resize((WAVE_POINTS + 1) * 2 + 1)
	custom_minimum_size = Vector2(letter_size * 5.6, letter_size * 2.9)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	var w: float = size.x
	var big: int = letter_size
	var tide_size: int = int(big * 1.3)
	var outline: int = int(big * 0.2)
	# --- "TRASH": each letter on its own bob and tilt ---------------------------
	var total: float = _font.get_string_size(TOP_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 4.0 * big * 0.06
	var x: float = (w - total) * 0.5
	var base_y: float = big * 1.0
	for i: int in TOP_WORD.length():
		var ch: String = TOP_WORD[i]
		var cw: float = _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		var appear: float = clampf(pop * 1.6 - float(i) * 0.12, 0.0, 1.0)
		if appear > 0.0:
			var bob: float = sin(_time * 2.4 + float(i) * 1.1) * big * 0.035
			var tilt: float = sin(_time * 1.7 + float(i) * 0.9) * 0.06 + (float(i) - 2.0) * 0.025
			var s: float = _overshoot(appear)
			var center := Vector2(x + cw * 0.5, base_y - big * 0.35 + bob)
			draw_set_transform(center, tilt, Vector2(s, s))
			var at := Vector2(-cw * 0.5, big * 0.35)
			draw_string_outline(_font, at + Vector2(0.0, big * 0.05), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, outline, INK)
			draw_string_outline(_font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, outline, INK)
			draw_string(_font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, TRASH_COLORS[i % TRASH_COLORS.size()])
		x += cw + big * 0.06
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# --- The wave "TIDE" rides --------------------------------------------------
	var tide_appear: float = clampf(pop * 1.6 - 0.55, 0.0, 1.0)
	if tide_appear <= 0.0:
		return
	var ts: float = _overshoot(tide_appear)
	var tide_w: float = _font.get_string_size(BOTTOM_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, tide_size).x
	var tide_base: float = base_y + tide_size * 0.95
	var wave_top: float = tide_base - tide_size * 0.2
	var left: float = (w - tide_w) * 0.5 - big * 0.6
	var right: float = (w + tide_w) * 0.5 + big * 0.6
	for k: int in WAVE_POINTS + 1:
		var u: float = float(k) / float(WAVE_POINTS)
		var px: float = lerpf(left, right, u)
		var py: float = wave_top + sin(u * TAU * 2.0 + _time * 2.2) * big * 0.08 + sin(u * TAU * 3.3 - _time * 1.3) * big * 0.04
		_wave[k] = Vector2(px, py)
		_foam[k] = Vector2(px, py)
		# Bottom edge: thinner toward the ends, with its own gentle ripple.
		var depth: float = tide_size * 0.42 * sin(u * PI) + big * 0.04
		var by: float = py + depth + sin(u * TAU * 2.5 - _time * 1.7) * big * 0.03
		_wave[(WAVE_POINTS + 1) * 2 - 1 - k] = Vector2(px, by)
	for k: int in _wave.size():
		_outline[k] = _wave[k]
	_outline[_wave.size()] = _wave[0]
	# Scale the wave and word around their middle as they pop in.
	var pivot := Vector2(w * 0.5, tide_base)
	draw_set_transform(pivot * (1.0 - ts), 0.0, Vector2(ts, ts))
	draw_polyline(_outline, INK, big * 0.07, true)
	draw_colored_polygon(_wave, WAVE_DEEP)
	draw_polyline(_foam, INK, big * 0.09, true)
	draw_polyline(_foam, FOAM, big * 0.05, true)
	# Foam curls at both ends of the wave.
	_curl(Vector2(left + big * 0.05, wave_top - big * 0.02), big * 0.22, -1.0)
	_curl(Vector2(right - big * 0.05, wave_top - big * 0.02), big * 0.22, 1.0)
	# "TIDE" on top of the wave, blue with a white inner rim.
	var at2 := Vector2((w - tide_w) * 0.5, tide_base)
	var o2: int = int(tide_size * 0.2)
	draw_string_outline(_font, at2 + Vector2(0.0, tide_size * 0.05), BOTTOM_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, tide_size, o2, INK)
	draw_string_outline(_font, at2, BOTTOM_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, tide_size, o2, INK)
	draw_string_outline(_font, at2, BOTTOM_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, tide_size, int(o2 * 0.45), FOAM)
	draw_string(_font, at2, BOTTOM_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, tide_size, TIDE_BLUE)
	# A bottle bobbing on the wave, right of the word.
	_bottle(Vector2(right - big * 0.15, wave_top - big * 0.32 + sin(_time * 2.0) * big * 0.05),
			big * 0.5, 0.9 + sin(_time * 1.6) * 0.15)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A cartoon spiral of foam (spec: Wind Waker-style curls, our own shapes).
func _curl(c: Vector2, r: float, side: float) -> void:
	var pts := PackedVector2Array()
	for k: int in 22:
		var a: float = float(k) / 21.0 * TAU * 1.25
		var rr: float = r * (1.0 - float(k) / 21.0 * 0.75)
		pts.append(c + Vector2(cos(a + PI) * rr * side, sin(a + PI) * rr))
	draw_polyline(pts, INK, r * 0.42, true)
	draw_polyline(pts, FOAM, r * 0.24, true)


## A little plastic bottle on its side, tilted by `angle`.
func _bottle(c: Vector2, length: float, angle: float) -> void:
	draw_set_transform(c, angle, Vector2.ONE)
	var body := Rect2(-length * 0.5, -length * 0.18, length * 0.72, length * 0.36)
	var neck := Rect2(body.end.x - 2.0, -length * 0.1, length * 0.16, length * 0.2)
	var cap := Rect2(neck.end.x - 1.0, -length * 0.12, length * 0.12, length * 0.24)
	var ink_grow: float = length * 0.05
	draw_rect(body.grow(ink_grow), INK)
	draw_rect(neck.grow(ink_grow), INK)
	draw_rect(cap.grow(ink_grow), INK)
	draw_rect(body, BOTTLE)
	draw_rect(neck, BOTTLE)
	draw_rect(cap, BOTTLE_CAP)
	draw_rect(Rect2(body.position + Vector2(length * 0.08, length * 0.05), Vector2(length * 0.4, length * 0.06)),
			Color(1.0, 1.0, 1.0, 0.7))
	draw_rect(Rect2(body.position.x + length * 0.25, body.position.y, length * 0.2, body.size.y), CREAM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 0..1 -> a pop that overshoots a little, then settles at 1.
static func _overshoot(t: float) -> float:
	var c: float = 2.2
	var u: float = t - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u
