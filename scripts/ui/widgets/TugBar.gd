class_name TugBar
extends Control
## The chat tug-of-war bar (spec section 13.4): a rope pulled between the
## help colour (left) and the sabotage colour (right). `share` = how much of
## it chat's help holds (0..1); the knot slides there smoothly and wobbles
## when either side pulls.

const INK := Color("2b1a0e")
const ROPE := Color("e8c48a")
const ROPE_DARK := Color("b88a4e")

var help_color := Color("1fb5a8")
var sabotage_color := Color("ff7a1a")
## Where the knot is heading (0..1 from the left).
var share: float = 0.5

var _shown: float = 0.5
var _wobble: float = 0.0


## A tug: the knot jumps a little toward `toward_help` (true) or away.
func tug(toward_help: bool) -> void:
	_wobble = 1.0 if toward_help else -1.0


func _process(delta: float) -> void:
	var before: float = _shown
	_shown = lerpf(_shown, share, minf(delta * 4.0, 1.0))
	_wobble = move_toward(_wobble, 0.0, delta * 2.5)
	if absf(before - _shown) > 0.0001 or absf(_wobble) > 0.0:
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var r: float = h * 0.5
	var knot: float = clampf(_shown + sin(_wobble * 9.0) * 0.012 * absf(_wobble), 0.0, 1.0)
	var split: float = lerpf(r, w - r, knot)
	# Outline, then the two colours.
	draw_rect(Rect2(Vector2(-3.0, -3.0), Vector2(w + 6.0, h + 6.0)), INK, true)
	draw_rect(Rect2(Vector2(0.0, 0.0), Vector2(split, h)), help_color, true)
	draw_rect(Rect2(Vector2(split, 0.0), Vector2(w - split, h)), sabotage_color, true)
	# A twisted-rope highlight along the middle.
	var step: float = h * 0.9
	var x: float = 0.0
	while x < w:
		draw_line(Vector2(x, h * 0.25), Vector2(minf(x + step * 0.6, w), h * 0.55), Color(1.0, 1.0, 1.0, 0.22), 3.0)
		x += step
	draw_rect(Rect2(Vector2(0.0, h * 0.7), Vector2(w, h * 0.3)), Color(0.0, 0.0, 0.0, 0.18), true)
	# The knot.
	draw_circle(Vector2(split, r), r + 6.0, INK)
	draw_circle(Vector2(split, r), r + 3.0, ROPE)
	draw_arc(Vector2(split, r), r - 1.0, -0.6, 2.4, 10, ROPE_DARK, 3.0)
