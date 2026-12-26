class_name MilestoneShow
extends Node
## The % milestone celebration (spec sections 12 and 15):
##
##   0.00 s  the world drops into slow motion; confetti bursts over the boat
##   0.00 s  the "5% CLEAN!" banner slams down onto the screen (thud: the view
##           kicks), golden sun rays spin up behind it
##   0.35 s  "+8 ECO POINTS" pops in and counts up
##   0.60 s  the reward line fades in ("Seagulls! They might land on your boat.")
##   0.50 s  slow motion ends (MilestonesDef.slow_motion_seconds)
##   3.20 s  the banner flies away (MilestonesDef.banner_seconds)
## The deckhand fist-pumps (Deckhand / DeckhandHands listen to
## EventBus.milestone_show). Fanfare comes with the audio phase (Phase 7).
##
## Several milestones at once (a big cheat, a huge vacuum session) queue up
## and play one after another. A show waits while the shop, the sea chart,
## the pause menu or the NEW BOAT! show is up. Timing uses real seconds, so
## the slow motion doesn't slow the banner down.

const SLAM_SECONDS: float = 0.18
const SHAKE_SECONDS: float = 0.35
const SHAKE_PIXELS: float = 18.0
const PILL_AT: float = 0.35
const COUNT_SECONDS: float = 0.6
const REWARD_AT: float = 0.6
const OUT_SECONDS: float = 0.35
const GAP_SECONDS: float = 0.25
const INK := Color("2b1a0e")
const GOLD := Color("ffd23f")
const CREAM := Color("fff4d8")
const ECO_GREEN := Color("8fe06a")


## Golden sun rays spinning behind the banner title.
class Rays:
	extends Control
	var turn: float = 0.0
	var strength: float = 0.0

	func _draw() -> void:
		if strength <= 0.0:
			return
		var c: Vector2 = size * 0.5
		var r: float = maxf(size.x, size.y) * 0.5
		# Each ray is bright in the middle and melts away at its tip.
		var bright := Color(1.0, 0.88, 0.35, 0.62 * strength)
		var gone := Color(1.0, 0.9, 0.45, 0.0)
		var cols := PackedColorArray([bright, gone, gone])
		for i: int in 14:
			var a: float = turn + TAU * float(i) / 14.0
			var w: float = TAU / 14.0 * 0.27
			var far: float = r * (1.0 if i % 2 == 0 else 0.78)
			var pts := PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * far,
					c + Vector2(cos(a + w), sin(a + w)) * far])
			draw_polygon(pts, cols)


var def: MilestonesDef
var boat: Boat
var view: FirstPersonCamera
var camera_rig: CameraRig

var _queue := PackedInt32Array()
var _index: int = -1
var _start_usec: int = 0
var _ended: bool = false
var _slow_released: bool = true
var _confetti: ConfettiBurst
var _layer: CanvasLayer
var _box: Control
var _rays: Rays
var _title: Label
var _pill: PanelContainer
var _eco_label: Label
var _reward: Label
## The compact version borrows the HUD's existing progress plaque. It keeps
## the same celebration, points, timing and wildlife as the full banner.
var stream_hud: StreamHud
var _compact: bool = false
var _eco_amount: int = 0
var _thudded: bool = false


func setup(milestones_def: MilestonesDef, the_boat: Boat, first_person: FirstPersonCamera, rig: CameraRig) -> void:
	def = milestones_def if milestones_def != null else MilestonesDef.new()
	boat = the_boat
	view = first_person
	camera_rig = rig
	name = "MilestoneShow"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_confetti = ConfettiBurst.new()
	_confetti.name = "MilestoneConfetti"
	_confetti.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_confetti)
	_confetti.setup(def.confetti)
	_build_banner()
	EventBus.milestone_reached.connect(_on_milestone_reached)


func is_playing() -> bool:
	return _index >= 0


## Plays milestone `i` (the cheat panel uses this to replay any of them).
func play(i: int) -> void:
	_queue.append(i)


## Forgets every waiting banner and drops the one that's up (dev tools).
func skip_all() -> void:
	_queue.clear()
	if _index < 0:
		return
	TimeScale.release(&"milestone")
	_slow_released = true
	_layer.visible = false
	_confetti.stop()
	if not _ended:
		_ended = true
		EventBus.milestone_show.emit(_index, false)
	_index = -1


func _on_milestone_reached(index: int, _percent: float) -> void:
	_queue.append(index)


func _process(_delta: float) -> void:
	if _index < 0:
		if _queue.is_empty() or not _can_start():
			return
		_begin(_queue[0])
		_queue.remove_at(0)
	var t: float = float(Time.get_ticks_usec() - _start_usec) * 0.000001
	if not _slow_released and t >= def.slow_motion_seconds:
		_slow_released = true
		TimeScale.release(&"milestone")
	_animate(t)
	if not _ended and t >= def.banner_seconds + OUT_SECONDS:
		_ended = true
		_layer.visible = false
		EventBus.milestone_show.emit(_index, false)
	if t >= def.banner_seconds + OUT_SECONDS + GAP_SECONDS:
		_index = -1


func _can_start() -> bool:
	return GameState.is_playing() and not get_tree().paused


func _begin(i: int) -> void:
	var m: MilestoneDef = GameState.milestones.get_milestone(i) if GameState.milestones != null else null
	if m == null:
		return
	_index = i
	_ended = false
	_thudded = false
	_start_usec = Time.get_ticks_usec()
	_eco_amount = m.eco_points
	_title.text = m.title
	_reward.text = m.reward_text
	_reward.visible = m.reward_text != ""
	# Keep the finale big. During a stream the full banner would obscure
	# gifts and results, even if the player prefers all the floating text.
	_compact = i < GameState.milestones.count() - 1 and (Settings.popups != Settings.Popups.ALL \
			or (stream_hud != null and stream_hud.is_active()))
	_layer.visible = not _compact
	_slow_released = false
	TimeScale.slow(&"milestone", def.slow_motion_scale)
	var top: Vector3 = boat.global_position + Vector3(0.0, 3.4, 0.0)
	_confetti.throw(top, maxf(boat.boat_def.waterline_half_length, 1.5) * 1.6, boat.global_position.y - 0.4)
	EventBus.milestone_show.emit(i, true)
	_animate(0.0)


func _exit_tree() -> void:
	# Never leave the game stuck in slow motion.
	TimeScale.release(&"milestone")


# =============================================================================
# The banner, moved by hand each frame (real time)
# =============================================================================

func uses_plaque() -> bool:
	return _compact


func _animate(t: float) -> void:
	if _compact:
		return
	var out: float = clampf((t - def.banner_seconds) / OUT_SECONDS, 0.0, 1.0)
	var fly: float = -out * out * 260.0
	# The title slams down from huge, then wobbles.
	var s: float
	if t < SLAM_SECONDS:
		var u: float = t / SLAM_SECONDS
		s = lerpf(2.8, 1.0, u * u)
	else:
		var k: float = t - SLAM_SECONDS
		s = 1.0 + 0.14 * exp(-k * 7.0) * cos(k * 22.0)
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2(s, s)
	_title.rotation = deg_to_rad(-7.0) * (1.0 - clampf(t / SLAM_SECONDS, 0.0, 1.0))
	_title.modulate.a = clampf(t / 0.08, 0.0, 1.0) * (1.0 - out)
	# The thud: the banner shakes and the view kicks.
	var shake := Vector2.ZERO
	if t >= SLAM_SECONDS and t < SLAM_SECONDS + SHAKE_SECONDS:
		var k2: float = 1.0 - (t - SLAM_SECONDS) / SHAKE_SECONDS
		shake = Vector2(sin(t * 91.0), cos(t * 77.0)) * SHAKE_PIXELS * k2 * k2
	if t >= SLAM_SECONDS and not _thudded:
		_thudded = true
		_thud()
	_box.position = Vector2(0.0, fly) + shake
	# Sun rays.
	_rays.strength = clampf((t - SLAM_SECONDS) / 0.25, 0.0, 1.0) * (1.0 - out)
	_rays.turn = t * 0.35
	_rays.queue_redraw()
	# "+8 ECO POINTS" pops in and counts up.
	var pu: float = clampf((t - PILL_AT) / 0.3, 0.0, 1.0)
	var ps: float = 0.0 if pu <= 0.0 else 1.0 + 0.3 * sin(pu * PI) * (1.0 - pu)
	_pill.pivot_offset = _pill.size * 0.5
	_pill.scale = Vector2(ps, ps)
	_pill.modulate.a = (1.0 if pu > 0.0 else 0.0) * (1.0 - out)
	var shown: int = int(round(float(_eco_amount) * clampf((t - PILL_AT) / COUNT_SECONDS, 0.0, 1.0)))
	_eco_label.text = "+%d ECO POINT%s" % [shown, "" if _eco_amount == 1 else "S"]
	# The reward line.
	var ru: float = clampf((t - REWARD_AT) / 0.4, 0.0, 1.0)
	_reward.modulate.a = ru * (1.0 - out)
	_reward.offset_top = (1.0 - ru) * 24.0
	_reward.offset_bottom = _reward.offset_top + 54.0


func _thud() -> void:
	# Comic speed lines and wind streaks whip out as the banner lands.
	if ToonFx.current != null:
		ToonFx.current.speed_lines(1.0, 0.25)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			ToonFx.current.event_streaks(cam.global_position - cam.global_transform.basis.z * 8.0)
	if view != null and view.is_active():
		view.kick(def.thud_kick)
	elif camera_rig != null:
		camera_rig.shake(def.thud_shake)


func _build_banner() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 31
	_layer.visible = false
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_box)
	_rays = Rays.new()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rays.offset_left = -560.0
	_rays.offset_right = 560.0
	_rays.offset_top = 270.0 - 560.0
	_rays.offset_bottom = 270.0 + 560.0
	_box.add_child(_rays)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_TOP_WIDE)
	col.offset_top = 196.0 # just under the "% cleaned" sign
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(col)
	_title = _label(104, 24, GOLD)
	col.add_child(_title)
	var pill_row := CenterContainer.new()
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pill_row)
	_pill = PanelContainer.new()
	var sb := UiTheme.panel_box(Color("eef8df"), Color("2f7a2a"), 5, 22)
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.content_margin_left = 16.0
	sb.content_margin_right = 20.0
	_pill.add_theme_stylebox_override(&"panel", sb)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_child(_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(row)
	var leaf := IconView.new()
	leaf.icon = &"eco"
	leaf.custom_minimum_size = Vector2(46, 46)
	row.add_child(leaf)
	_eco_label = Label.new()
	_eco_label.add_theme_font_override(&"font", UiTheme.display_font())
	_eco_label.add_theme_font_size_override(&"font_size", 38)
	_eco_label.add_theme_color_override(&"font_color", ECO_GREEN)
	_eco_label.add_theme_color_override(&"font_outline_color", INK)
	_eco_label.add_theme_constant_override(&"outline_size", 10)
	_eco_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_eco_label)
	var reward_holder := Control.new()
	reward_holder.custom_minimum_size = Vector2(0, 54)
	reward_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(reward_holder)
	_reward = _label(36, 11, CREAM)
	_reward.set_anchors_preset(Control.PRESET_TOP_WIDE)
	reward_holder.add_child(_reward)


func _label(font_size: int, outline: int, color: Color) -> Label:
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
