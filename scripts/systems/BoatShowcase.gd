class_name BoatShowcase
extends Node3D
## The "NEW BOAT!" show (spec section 9), played when you buy a bigger boat.
##
##   0.00 s  a ring of toon smoke puffs bursts up around the old boat ("poof!")
##   0.15 s  hidden by the smoke, the new boat swaps in and springs up from a squash
##   0.25 s  confetti rains down; the "NEW BOAT!" banner pops in with the boat's name
##   ...     a second camera circles the boat the whole time
##   end     the camera hands back to whichever view you were using
##
## You can't steer or grab during the show (it's about 2 seconds). The horn
## blast comes with the audio phase (Phase 7). Everything is pooled: the puffs
## and confetti are two MultiMeshes made once.

signal finished()

const PUFF_COLOR := Color(0.98, 0.97, 0.94)
const PUFF_SHADE := Color(0.86, 0.88, 0.95)
const SWAP_AT: float = 0.15
const CONFETTI_AT: float = 0.25
const BANNER_AT: float = 0.3
const PUFF_LIFE: float = 0.9
const PUFF_RISE: float = 1.4
const ZERO_XFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
const INK := Color("2b1a0e")

var feel: FeelDef
var boat: Boat
var _camera: Camera3D
var _puffs: MultiMeshInstance3D
var _confetti: ConfettiBurst
var _puff_pos := PackedVector3Array()
var _puff_vel := PackedVector3Array()
var _puff_size := PackedFloat32Array()
var _puff_age := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _banner: CanvasLayer
var _title: Label
var _name: Label
var _t: float = -1.0
var _next: BoatDef
var _swap: Callable
var _swapped: bool = false
var _confetti_on: bool = false
var _banner_on: bool = false
var _start_angle: float = 0.0
var _previous_camera: Camera3D
var _previous_read_input: bool = true


func setup(game_feel: FeelDef, the_boat: Boat) -> void:
	feel = game_feel
	boat = the_boat
	name = "BoatShowcase"
	_camera = Camera3D.new()
	_camera.name = "ShowCamera"
	_camera.fov = 60.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_build_puffs()
	_confetti = ConfettiBurst.new()
	_confetti.name = "ShowConfetti"
	add_child(_confetti)
	_confetti.setup(feel.show_confetti)
	_build_banner()


func is_playing() -> bool:
	return _t >= 0.0


## Starts the show. `swap` is called once, hidden by the smoke, to put the new
## boat in (World does the actual swap: model, deck gear, camera zoom...).
func play(next: BoatDef, swap: Callable) -> void:
	if is_playing():
		_finish()
	_next = next
	_swap = swap
	_swapped = false
	_confetti_on = false
	_banner_on = false
	_t = 0.0
	_previous_camera = get_viewport().get_camera_3d()
	_previous_read_input = boat.read_input
	boat.read_input = false
	# Start on the bow quarter, so the first thing you see is the new boat's face.
	_start_angle = boat.heading + deg_to_rad(35.0)
	_place_camera(0.0)
	_camera.make_current()
	_poof()
	GameState.set_state(GameState.State.CINEMATIC)
	EventBus.new_boat_show.emit(next, true)


## Ends the show right away (the boat is swapped in if it wasn't yet).
func skip() -> void:
	if not is_playing():
		return
	if not _swapped and _swap.is_valid():
		_swapped = true
		_swap.call()
	_finish()
	_title.modulate.a = 0.0
	_name.modulate.a = 0.0
	# No smoke or confetti left hanging around.
	_puff_age.fill(INF)
	for k: int in _puff_age.size():
		_puffs.multimesh.set_instance_transform(k, ZERO_XFORM)
	_confetti.stop()


func _process(delta: float) -> void:
	_update_puffs(delta)
	if _t < 0.0:
		return
	_t += delta
	if not _swapped and _t >= SWAP_AT:
		_swapped = true
		if _swap.is_valid():
			_swap.call()
	if _swapped:
		# The new boat springs up out of a squash, wobbling a few times.
		var u: float = (_t - SWAP_AT) / 0.7
		var wob: float = feel.show_bounce * exp(-u * 4.0) * cos(u * 14.0) if u < 1.6 else 0.0
		boat.set_model_scale(Vector3(1.0 + wob * 0.5, 1.0 - wob, 1.0 + wob * 0.5))
	if not _confetti_on and _t >= CONFETTI_AT:
		_confetti_on = true
		_throw_confetti()
	if not _banner_on and _t >= BANNER_AT:
		_banner_on = true
		_show_banner()
	_place_camera(clampf(_t / feel.show_seconds, 0.0, 1.0))
	if _t >= feel.show_seconds:
		_finish()


func _place_camera(u: float) -> void:
	var zoom: float = (_next.camera_zoom if _next != null else 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var a: float = _start_angle + deg_to_rad(feel.show_orbit_degrees) * e
	var center: Vector3 = boat.global_position + Vector3(0.0, 0.7 * zoom, 0.0)
	var dist: float = feel.show_distance * zoom * (1.08 - 0.12 * e)
	var bow := Vector3(-sin(a), 0.0, -cos(a))
	var at: Vector3 = center + bow * dist
	at.y = boat.global_position.y + feel.show_height * zoom * (1.0 - 0.25 * e)
	_camera.look_at_from_position(at, center, Vector3.UP)


func _finish() -> void:
	_t = -1.0
	boat.set_model_scale(Vector3.ONE)
	boat.read_input = _previous_read_input
	if _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(_name, "modulate:a", 0.0, 0.35)
	if GameState.state == GameState.State.CINEMATIC:
		GameState.set_state(GameState.State.PLAYING)
	EventBus.new_boat_show.emit(_next, false)
	finished.emit()


# =============================================================================
# Smoke puffs: round toon blobs that pop up, drift and shrink away
# =============================================================================

func _build_puffs() -> void:
	var n: int = maxi(feel.show_puffs, 1)
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE, 5, 9, Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kit.commit()
	mm.instance_count = n
	for k: int in n:
		mm.set_instance_transform(k, ZERO_XFORM)
		mm.set_instance_color(k, PUFF_COLOR.lerp(PUFF_SHADE, float(k % 3) / 3.0))
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	_puffs = MultiMeshInstance3D.new()
	_puffs.name = "ShowPuffs"
	_puffs.multimesh = mm
	_puffs.material_override = ToonMaterials.toon_outlined()
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puffs.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_puffs)
	_puff_pos.resize(n)
	_puff_vel.resize(n)
	_puff_size.resize(n)
	_puff_age.resize(n)
	_puff_age.fill(INF)


func _poof() -> void:
	var d: BoatDef = _next if _next != null else boat.boat_def
	var half_l: float = d.waterline_half_length * 1.1
	var half_w: float = d.waterline_half_width * 1.2
	var b: Basis = Basis(Vector3.UP, boat.heading)
	var n: int = _puff_age.size()
	for k: int in n:
		# Around an oval the size of the NEW hull, plus a few on deck.
		var a: float = TAU * float(k) / float(n) + _rng.randf_range(-0.15, 0.15)
		var ring: float = 1.0 if k % 4 != 0 else 0.35
		var local := Vector3(cos(a) * half_w * ring, _rng.randf_range(0.0, 0.5), sin(a) * half_l * ring)
		_puff_pos[k] = boat.global_position + b * local
		var out: Vector3 = (b * Vector3(cos(a), 0.0, sin(a))) * _rng.randf_range(0.6, 1.4)
		_puff_vel[k] = out + Vector3(0.0, PUFF_RISE * _rng.randf_range(0.6, 1.2), 0.0)
		_puff_size[k] = _rng.randf_range(0.45, 0.85) * maxf(d.camera_zoom, 1.0)
		_puff_age[k] = -_rng.randf_range(0.0, 0.08)


func _update_puffs(delta: float) -> void:
	var mm: MultiMesh = _puffs.multimesh
	for k: int in _puff_age.size():
		var age: float = _puff_age[k]
		if age == INF:
			continue
		age += delta
		if age >= PUFF_LIFE:
			_puff_age[k] = INF
			mm.set_instance_transform(k, ZERO_XFORM)
			continue
		_puff_age[k] = age
		if age < 0.0:
			continue
		_puff_vel[k] *= exp(-2.5 * delta)
		_puff_pos[k] += _puff_vel[k] * delta
		# Pop up big fast, then shrink away to nothing (toon smoke never fades, it shrinks).
		var u: float = age / PUFF_LIFE
		var grow: float = minf(age / 0.12, 1.0)
		var s: float = _puff_size[k] * grow * (1.0 - u * u) * (1.0 + 0.3 * u)
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s, s * 0.85, s)), _puff_pos[k]))


# =============================================================================
# Confetti: little paper flakes that tumble down around the boat
# =============================================================================

func _throw_confetti() -> void:
	var d: BoatDef = _next if _next != null else boat.boat_def
	var spread: float = d.waterline_half_length * 1.3
	var top: Vector3 = boat.global_position + Vector3(0.0, 3.0 * maxf(d.camera_zoom, 1.0), 0.0)
	_confetti.throw(top, spread, boat.global_position.y - 0.3)


# =============================================================================
# The banner
# =============================================================================

func _build_banner() -> void:
	_banner = CanvasLayer.new()
	_banner.layer = 30
	add_child(_banner)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.offset_top = 90.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(box)
	_title = _banner_label(92, 22, Color("ffd23f"))
	_title.text = "NEW BOAT!"
	box.add_child(_title)
	_name = _banner_label(46, 14, Color("fff4d8"))
	box.add_child(_name)
	_title.modulate.a = 0.0
	_name.modulate.a = 0.0


func _show_banner() -> void:
	_name.text = _next.display_name if _next != null else ""
	for l: Label in [_title, _name]:
		l.pivot_offset = l.size * 0.5
		l.modulate.a = 1.0
		l.scale = Vector2(0.2, 0.2)
		l.rotation = deg_to_rad(-8.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_name, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	tw.tween_property(_name, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)


func _banner_label(font_size: int, outline: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", UiTheme.display_font())
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", INK)
	l.add_theme_constant_override(&"outline_size", outline)
	l.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.03, 0.1, 0.4))
	l.add_theme_constant_override(&"shadow_offset_y", 6)
	return l
