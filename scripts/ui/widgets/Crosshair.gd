class_name Crosshair
extends Control
## The little aiming mark in the middle of the screen (first person).
##   nothing        a small cream dot
##   trash          four gold corner brackets snap in around it: "grab me!"
##                  (red-orange if your hands are full: drop something first)
##   the Recycler   a green ring with a bouncing arrow: "drop it in!"
##                  (a plain grey ring if your hands are empty)
## Drawn in code, redrawn only while it's animating.

const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const GOLD := Color("ffd23f")
const FULL_RED := Color("ff7a4a")
const GO_GREEN := Color("7ee06a")
const IDLE_GREY := Color(0.93, 0.9, 0.82, 0.75)
## Animation speeds (how fast each part springs toward its goal, per second).
const SNAP_SPEED: float = 16.0
const BOUNCE_RATE: float = 7.0

var _kind: StringName = &"none"
var _brackets: float = 0.0 ## 0 = hidden, 1 = snapped in around the target
var _ring: float = 0.0
var _ring_color := GO_GREEN
var _bracket_color := GOLD
var _clock: float = 0.0
var _pop: float = 0.0
## Reused for every 3-point stroke (no new memory each frame).
var _pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 120)
	set_process(false)


## Show what the player is aiming at: &"none", &"grab", &"full", &"drop" or &"recycler".
func set_kind(kind: StringName) -> void:
	if kind == _kind:
		return
	_kind = kind
	_pop = 1.0
	if kind == &"grab":
		_bracket_color = GOLD
	elif kind == &"full":
		_bracket_color = FULL_RED
	elif kind == &"recycler":
		_ring_color = IDLE_GREY
	elif kind == &"drop":
		_ring_color = GO_GREEN
	set_process(true)


func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 100.0)
	var want_brackets: float = 1.0 if (_kind == &"grab" or _kind == &"full") else 0.0
	var want_ring: float = 1.0 if (_kind == &"drop" or _kind == &"recycler") else 0.0
	var k: float = 1.0 - exp(-SNAP_SPEED * delta)
	_brackets = lerpf(_brackets, want_brackets, k)
	_ring = lerpf(_ring, want_ring, k)
	_pop = move_toward(_pop, 0.0, delta * 5.0)
	queue_redraw()
	# Stop redrawing once everything has settled (unless the arrow is bouncing).
	var settled: bool = absf(_brackets - want_brackets) < 0.002 and absf(_ring - want_ring) < 0.002 and _pop <= 0.0
	if settled and _kind != &"drop" and _kind != &"grab" and _kind != &"full":
		_brackets = want_brackets
		_ring = want_ring
		queue_redraw()
		set_process(false)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	# The dot (shrinks away while the ring is up).
	var dot: float = 3.2 * (1.0 - _ring * 0.6) * (1.0 + _pop * 0.4)
	draw_circle(c, dot + 1.6, INK)
	draw_circle(c, dot, CREAM)
	if _brackets > 0.01:
		_draw_brackets(c)
	if _ring > 0.01:
		_draw_ring(c)


## Four corner brackets that fly in from wide and settle snugly.
func _draw_brackets(c: Vector2) -> void:
	var breathe: float = sin(_clock * 6.0) * 1.5
	var half: float = lerpf(48.0, 20.0, _brackets) + breathe
	var arm: float = 10.0
	var a: float = _brackets
	for i: int in 4:
		var sx: float = -1.0 if (i & 1) == 0 else 1.0
		var sy: float = -1.0 if i < 2 else 1.0
		var corner: Vector2 = c + Vector2(sx, sy) * half
		_pts[0] = corner - Vector2(0.0, sy * arm)
		_pts[1] = corner
		_pts[2] = corner - Vector2(sx * arm, 0.0)
		draw_polyline(_pts, Color(INK, a), 7.0, true)
		draw_polyline(_pts, Color(_bracket_color, a), 4.0, true)


## A ring with a little arrow bouncing down into it ("drop it in").
func _draw_ring(c: Vector2) -> void:
	var r: float = lerpf(36.0, 24.0, _ring) * (1.0 + _pop * 0.15)
	var a: float = _ring
	draw_arc(c, r, 0.0, TAU, 48, Color(INK, a), 7.5, true)
	draw_arc(c, r, 0.0, TAU, 48, Color(_ring_color, a), 4.0, true)
	if _kind != &"drop":
		return
	var bounce: float = absf(sin(_clock * BOUNCE_RATE)) * 5.0
	var tip: Vector2 = c + Vector2(0.0, -r - 5.0 + bounce)
	_pts[0] = tip + Vector2(-9.0, -10.0)
	_pts[1] = tip
	_pts[2] = tip + Vector2(9.0, -10.0)
	draw_polyline(_pts, Color(INK, a), 7.0, true)
	draw_polyline(_pts, Color(_ring_color, a), 4.0, true)
