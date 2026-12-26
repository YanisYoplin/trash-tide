class_name HUD
extends CanvasLayer
## The heads-up display (spec section 17):
##   top center   a big carved plaque: "% CLEANED" with 4 decimals,
##                pieces left, and a rope tube filling with water
##   top left     coins
##   bottom left  the hold (one slot per piece of capacity)
##   bottom       tools and shortcuts, with temporary hints just above them
##   center       first person: the crosshair, a "click to look around" note,
##                and a green arrow toward the Recycler while you carry trash
## Built in code with Control anchors, so it scales from 720p to 4K and
## ultrawide (plus the UI-scale setting). Text is only rebuilt when a number
## actually changes, never every frame.

const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const GOLD := Color("ffd23f")
const PLAQUE_WOOD := Color("9b6131")
const PLAQUE_EDGE := Color("5e3618")
const PILL := Color(0.99, 0.93, 0.78, 0.94)
const WARN_RED := Color("ff5a3c")
## Keep these in discovery order. Map and pause give way on a narrow HUD;
## the first four are always available when relevant.
const SHORTCUTS: Dictionary[StringName, String] = {
	&"open_shop": "Shop", &"open_skills": "Sea Chart", &"toggle_view": "Camera",
	&"tiller": "Walk", &"toggle_map": "Map", &"pause": "Pause",
}
const ESSENTIAL_SHORTCUTS: int = 4
const FOOTER_GAP: int = 22
## Seconds a temporary hint stays up.
const HINT_TIME: float = 2.6
## How far from the screen edges the Recycler arrow stays (px: left/right, top, bottom).
const ARROW_MARGIN := Vector3(80.0, 150.0, 186.0)

enum Hint { NONE, START, HOLD_FULL, TOO_FAR, EMPTY, CARRY, LOOK_RECYCLER, SAIL, BLOCKED }

var field: TrashField
var feel: FeelDef
var types: Array[TrashType] = []
## First person shows the crosshair and talks about looking; third person about pointing.
var first_person: bool = true
## Dev screenshots turn the "click to look around" note off.
var look_prompt_enabled: bool = true

var _percent_label: Label
var _left_label: Label
var _rope: RopeBar
var _plaque: PanelContainer
var _coin_icon: CoinIcon
var _coins_label: Label
var _rates: LiveRates
var _income_label: Label
var _hopper_label: Label
var _queue_label: Label
var _rig_label: Label
var sonar: Sonar
var _aim: StringName = &"none"
var _rate_started: bool = false
var _piece_rate: String = "0"
var _coins_box: PanelContainer
var _hold_slots: HoldSlots
var _hold_label: Label
var _hold_box: PanelContainer
var _hint_box: PanelContainer
var _hint_label: Label
var _crosshair: Crosshair
var _look_box: PanelContainer
var _look_label: Label
var _arrow: EdgeArrow
## Phase 5.5: you on deck, the tiller prompt, the overboard flash.
var _walker: DeckWalker
var _tiller_badge: ShortcutBadge
var _steering: Label
var _steering_switch: ShortcutBadge
var _steering_action: String = ""
var _steering_pill: PanelContainer
var _tiller_action: String = ""
var _milestone_line: Label
var _milestone_detail: Label
var _celebrating: bool = false
var _overboard_fade: ColorRect
var _overboard_label: Label
var _overboard_t: float = -1.0
var _overboard_time: float = 1.0
var _hotbar: Hotbar
var _shortcuts: HBoxContainer
var _combo: ComboMeter
var _recycler: Recycler
var _player: PlayerControl
var _deposit_ready: bool = false
var _captured: bool = false

var _eco_box: PanelContainer
var _eco_label: Label
var _gust: GustBadge
var _in_flight: float = 0.0
## "+3.4K on the way": what the Recycler still has to pay you.
var _on_way: Label
var _on_way_timer: float = 0.0
var _on_way_hold: float = 0.0
var _shown_coins: int = -1
var _shown_removed: int = -1
var _shown_total: int = -1
## Seconds left of the red "going backwards" flash on % cleaned (chat dumps).
var _percent_red: float = 0.0
## Phase 8 (Streamer Mode): the column under the % plaque, and the four
## corners (they slide out of the way of a webcam).
var _root: Control
var _top_col: VBoxContainer
var _corners: Array[Control] = []
## When each counter last bumped (ms), so a busy one doesn't wobble non-stop.
var _bumped_at: Dictionary[Control, int] = {}
var _hint: Hint = Hint.NONE
var _hint_timer: float = 0.0
var _taught_grab: bool = false
var _taught_deposit: bool = false
var _taught_sail: bool = false
var _hold_warn: float = 0.0
var _hold_full: bool = false
var _hold_shake: float = 0.0
var _hold_box_home := Vector2.ZERO
var _hint_alpha: float = 0.0


## Tips you already know from your saved game don't come back.
func _recall_tips() -> void:
	# Earlier voyages also tell us what the player learned through their totals.
	_taught_grab = GameState.tips_seen.has(&"grab") or GameState.pieces_collected > 0
	_taught_deposit = GameState.tips_seen.has(&"deposit") or GameState.pieces_recycled > 0
	_taught_sail = GameState.tips_seen.has(&"sail") or GameState.ocean_number > 1 or GameState.milestone_times.has(&"first_sail")


func setup(trash_field: TrashField, game_feel: FeelDef) -> void:
	field = trash_field
	feel = game_feel
	process_mode = Node.PROCESS_MODE_PAUSABLE
	types = field.types
	layer = 10
	_build()
	EventBus.trash_collected.connect(_on_trash_collected)
	EventBus.bulk_collected.connect(_on_bulk_collected)
	EventBus.hold_changed.connect(_on_hold_changed)
	EventBus.action_refused.connect(_on_action_refused)
	EventBus.trash_deposited.connect(_on_deposited)
	EventBus.aim_changed.connect(_on_aim_changed)
	EventBus.look_captured.connect(_on_look_captured)
	EventBus.boat_bumped.connect(_on_boat_bumped)
	EventBus.eco_points_changed.connect(_on_eco_points_changed)
	EventBus.skills_changed.connect(_refresh_eco)
	EventBus.hotbar_changed.connect(_refresh_eco)
	EventBus.settings_changed.connect(_on_hud_settings_changed)
	EventBus.controls_changed.connect(_name_keys)
	_name_keys()
	get_viewport().size_changed.connect(apply_streamer_layout)
	apply_streamer_layout()
	_refresh_eco()
	_refresh_percent(false)
	_refresh_coins(false)
	_rates = LiveRates.new(feel)
	_recall_tips()
	_on_hold_changed(GameState.hold.size(), GameState.hold_capacity)
	_show_hint(_persistent_hint(), 0.0)


## Switches between first-person (crosshair, "look at" hints) and third-person.
func set_first_person(on: bool) -> void:
	first_person = on
	_crosshair.visible = on
	_refresh_look_prompt()
	_apply_hint_text()


## Redraws "% cleaned" right away (the cheat panel clears trash without grabbing it).
func refresh_progress() -> void:
	_rate_started = false
	_refresh_percent(true)


## The hotbar shows how recharged the tool in your hands is (Phase 3).
func track_player(player: PlayerControl) -> void:
	_player = player
	_hotbar.charge_source = player.tool_charge
	_hotbar.cutter_source = player.cutter_charge


## Shows the "F" tiller prompt for you walking the deck (Phase 5.5).
func track_walker(the_walker: DeckWalker) -> void:
	_walker = the_walker


## Splash! A sea-blue flash and "MAN OVERBOARD!" while you're put back on deck.
func overboard_flash(seconds: float) -> void:
	_overboard_time = maxf(seconds, 0.1)
	_overboard_t = 0.0
	_overboard_label.visible = true
	_overboard_fade.visible = true
	_bump(_overboard_label, 1.2)


## The Nitro Gust button shows how recharged it is (Phase 4).
func track_perks(perks: Perks) -> void:
	_gust.charge_source = perks.nitro_charge


## The Recycler the green arrow points toward while you carry trash.
func track_recycler(recycler: Recycler) -> void:
	_recycler = recycler


## Where flying coins should go (screen position of the coin icon).
## Puts a widget in the top-right corner (the mini-map, Phase 5). Its
## position is relative to the screen's right edge (use negative x).
func add_top_right(c: Control) -> void:
	_corners[1].add_child(c)


## Phase 8: something under the % plaque (the chat tug-of-war).
func add_top_center(c: Control) -> void:
	_top_col.add_child(c)


## Phase 8: a full-screen layer of the HUD (chat alerts), drawn on top.
func add_layer(c: Control) -> void:
	_root.add_child(c)


## The HUD's size in its own units (bigger text in Streamer Mode = fewer units).
func hud_size() -> Vector2:
	return _root.size


## Where the column under the % plaque ends right now (HUD units): the plaque,
## the steering sign, the chat rope... whatever is showing.
func top_center_end() -> float:
	var end: float = 0.0
	for child: Node in _top_col.get_children():
		var c := child as Control
		if c != null and c.is_visible_in_tree():
			end = maxf(end, c.get_global_rect().end.y)
	return end


## In HUD units so the chat column can avoid the last tool slot and hints.
func tool_area() -> Rect2:
	var area: Rect2 = _hotbar.get_global_rect().merge(_shortcuts.get_global_rect())
	if _hint_alpha > 0.0:
		area = area.merge(_hint_box.get_global_rect())
	return area


## The small boxes viewers' names shouldn't cover: coins, Eco Points, cargo and
## the hint (while it shows).
func add_small_boxes(into: Array[Rect2]) -> void:
	into.append(_coins_box.get_global_rect())
	into.append(_hold_box.get_global_rect())
	if _eco_box.visible:
		into.append(_eco_box.get_global_rect())
	if _hint_alpha > 0.0:
		into.append(_hint_box.get_global_rect())


## Keep simultaneous alerts above the hotbar and the occupied corner on their side.
func chat_alert_bottom(from_left: bool) -> float:
	var bottom: float = _hotbar.get_global_rect().position.y
	if from_left:
		return minf(bottom, _hold_box.get_global_rect().position.y)
	if _gust.visible:
		return minf(bottom, _gust.get_global_rect().position.y)
	return bottom


## Where the webcam sits (HUD units), or an empty rect without one.
func webcam_rect() -> Rect2:
	if not Settings.streamer_mode or Settings.webcam_corner == Settings.WebcamCorner.NONE:
		return Rect2()
	var s: Vector2 = _root.size
	var cam := Vector2(s.x * Settings.webcam_width, s.y * Settings.webcam_height)
	match Settings.webcam_corner:
		Settings.WebcamCorner.TOP_RIGHT:
			return Rect2(Vector2(s.x - cam.x, 0.0), cam)
		Settings.WebcamCorner.BOTTOM_LEFT:
			return Rect2(Vector2(0.0, s.y - cam.y), cam)
		Settings.WebcamCorner.BOTTOM_RIGHT:
			return Rect2(s - cam, cam)
	return Rect2(Vector2.ZERO, cam)


## Streamer Mode (spec section 13.4): bigger HUD, and the corner holding the
## webcam slides its HUD bits down (top corners) or up (bottom corners).
func apply_streamer_layout() -> void:
	var k: float = Settings.streamer_hud_scale if Settings.streamer_mode else 1.0
	scale = Vector2(k, k)
	var view: Vector2 = get_viewport().get_visible_rect().size
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.position = Vector2.ZERO
	_root.size = view / k
	var cam: Rect2 = webcam_rect()
	for c: int in _corners.size():
		var shift: float = 0.0
		if cam.size != Vector2.ZERO and c == int(Settings.webcam_corner) - 1:
			shift = cam.size.y if c < 2 else -cam.size.y
		_corners[c].offset_top = shift
		_corners[c].offset_bottom = shift
	_layout_footer()


func _on_hud_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"stream":
		apply_streamer_layout()
	elif key == &"popups":
		_refresh_look_prompt()


## Coins that are on their way (already counted in GameState, not shown yet).
func expect_coins(amount: float) -> void:
	_in_flight += amount


func coin_arrived(amount: float) -> void:
	_in_flight = maxf(_in_flight - amount, 0.0)
	_refresh_coins(true)


func _process(delta: float) -> void:
	if GameState.state == GameState.State.BOOT or GameState.state == GameState.State.TITLE:
		_rate_started = false
		return
	_refresh_coins(false)
	if not _rate_started:
		_rates.reset(GameState.lifetime_coins, field.removed)
		_rate_started = true
		_refresh_rates()
	elif _rates.tick(delta / maxf(Engine.time_scale, 0.001), GameState.lifetime_coins, field.removed):
		_refresh_rates()
	_update_on_the_way(delta)
	# Catches every way trash leaves (a new hull, cheats...), not just grabs:
	# one number compare a frame, redrawn only when it changed.
	_refresh_percent(false)
	# You can walk into or out of range without the crosshair changing.
	var nearby: bool = first_person and not GameState.hold.is_empty() and GameState.is_playing() \
			and _player != null and _player.can_deposit_here()
	if nearby != _deposit_ready:
		_deposit_ready = nearby
		_refresh_look_prompt()
		_apply_hint_text()
	_update_walk_prompts(delta)
	# Hold: warning flash + shake, gentle pulse while full.
	_hold_warn = move_toward(_hold_warn, 0.0, delta * 2.5)
	_hold_shake = move_toward(_hold_shake, 0.0, delta * 3.0)
	var pulse: float = (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)) if _hold_full else 0.0
	if _hold_slots.warn != _hold_warn or _hold_slots.full_pulse != pulse:
		_hold_slots.warn = _hold_warn
		_hold_slots.full_pulse = pulse
		_hold_slots.queue_redraw()
	_hold_box.position.x = _hold_box_home.x + sin(Time.get_ticks_msec() * 0.07) * 10.0 * _hold_shake
	_hold_label.add_theme_color_override(&"font_color", INK.lerp(WARN_RED, _hold_warn))
	# Walking uses the same keys as sailing. Teach sailing only at the helm.
	if not _taught_sail and GameState.is_playing() and _walker != null and _walker.at_tiller \
			and (Input.is_action_pressed(&"sail_forward") or Input.is_action_pressed(&"sail_back") \
			or Input.is_action_pressed(&"sail_left") or Input.is_action_pressed(&"sail_right")):
		_taught_sail = true
		GameState.tips_seen[&"sail"] = true
		if _hint == Hint.SAIL:
			_show_hint(Hint.NONE, 0.0)
	# The click-to-look or unload prompt owns this space when active.
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint = _persistent_hint()
			_apply_hint_text()
	var can_hint: bool = GameState.is_playing() and not _look_box.visible and _overboard_t < 0.0
	var want: bool = _hint != Hint.NONE and field.remaining > 0 and can_hint
	if _hint == Hint.SAIL and _walker != null and not _walker.at_tiller:
		want = false
	if _hint_timer <= 0.0 and (Settings.popups == Settings.Popups.OFF or _celebrating):
		want = false
	_hint_alpha = move_toward(_hint_alpha, 1.0 if want else 0.0, delta * 3.0) if can_hint else 0.0
	_hint_box.modulate.a = _hint_alpha
	_update_arrow()


# =============================================================================
# Numbers
# =============================================================================

func _refresh_percent(bump: bool) -> void:
	if field == null:
		return
	if _percent_red > 0.0:
		_percent_red = maxf(_percent_red - get_process_delta_time(), 0.0)
		_percent_label.add_theme_color_override(&"font_color", CREAM.lerp(WARN_RED, minf(_percent_red * 2.0, 1.0)))
	if field.removed == _shown_removed and field.total_trash == _shown_total:
		return
	# Chat dumped trash (Phase 8): the % ticks backwards, in red. That's drama.
	var went_back: bool = _shown_total >= 0 and field.total_trash > _shown_total
	_shown_removed = field.removed
	_shown_total = field.total_trash
	if went_back:
		_percent_red = 1.2
		bump = true
	_percent_label.text = Economy.format_percent(field.removed, field.total_trash)
	_refresh_left()
	_rope.fraction = float(field.removed) / float(maxi(field.total_trash, 1))
	if bump:
		_bump(_plaque, 1.06)


func _refresh_left() -> void:
	var ocean: String = "Ocean %d  ·  " % GameState.ocean_number if GameState.ocean_number > 1 else ""
	_left_label.text = "%s%s left  ·  %s pieces/s" % [ocean, Economy.group_digits(field.remaining), _piece_rate]


## The shop shares the HUD's sampling window. Purchases don't lower the income rate.
func live_rates() -> LiveRates:
	return _rates


func _refresh_rates() -> void:
	var income: String = "%s coins/s" % LiveRates.display(_rates.coins_per_second)
	if income != _income_label.text:
		_income_label.text = income
	var speed: String = LiveRates.display(_rates.pieces_per_second)
	if speed != _piece_rate:
		_piece_rate = speed
		_refresh_left()
	if _recycler == null:
		return
	# Only the belt stops at capacity. A hand or crane drop can take the
	# waiting line over that limit. Never show e.g. 35/10 as if it were lost.
	var queued: int = _recycler.queue.size()
	var cap: int = _recycler.capacity()
	var belt: bool = GameState.progress.perk(Progress.CONVEYOR)
	var line: String = "Hopper: %s" % Economy.format_big(queued)
	if belt:
		line += "  ·  Belt paused" if queued >= cap else "/%s  ·  Belt on" % Economy.group_digits(cap)
	if line != _hopper_label.text:
		_hopper_label.text = line
	var bulk: int = _recycler.bulk_pieces
	var status: String = "Bulk: %s waiting" % Economy.format_big(bulk) if bulk > 0 else ""
	if status != _queue_label.text:
		_queue_label.text = status
		_queue_label.visible = bulk > 0
	# Share the cargo panel (and its webcam avoidance), not another popup.
	var rig: String = ""
	if GameState.progress.level(&"storm_coil") > 0 and _player != null and _player.big_tools != null:
		rig = "Coil %d%%" % floori(_player.big_tools.coil.charge() * 100.0)
	if sonar != null and sonar.repeating:
		rig += ("  ·  " if not rig.is_empty() else "") + "Auto Echo"
	if rig != _rig_label.text:
		_rig_label.text = rig
		_rig_label.visible = not rig.is_empty()


func _refresh_coins(bump: bool) -> void:
	var shown: int = int(floor(maxf(GameState.coins - _in_flight, 0.0)))
	if shown == _shown_coins:
		return
	var grew: bool = shown > _shown_coins and _shown_coins >= 0
	_shown_coins = shown
	_coins_label.text = Economy.format_big(float(shown))
	if bump or grew:
		_bump(_coins_box, feel.counter_bump_scale)


## The vacuum and the other big tools pay a few seconds after the catch, at the
## Recycler behind you: this shows that their coins are coming.
func _update_on_the_way(delta: float) -> void:
	_on_way_hold = maxf(_on_way_hold - delta, 0.0)
	_on_way.modulate.a = move_toward(_on_way.modulate.a, 1.0 if _on_way_hold > 0.0 else 0.0, delta * 4.0)
	_on_way.visible = _on_way.modulate.a > 0.0
	_on_way.position = _coins_box.position + Vector2(_coins_box.size.x + 14.0,
			(_coins_box.size.y - _on_way.size.y) * 0.5)
	_on_way_timer -= delta
	if _on_way_timer > 0.0 or _recycler == null:
		return
	_on_way_timer = feel.on_the_way_gap
	if _recycler.waiting() >= feel.on_the_way_pieces:
		_on_way_hold = feel.on_the_way_hold
		var amount: String = "+%s" % Economy.format_big(_recycler.waiting_coins())
		_on_way.text = amount + " on the way"
		# No room next to the % plaque (Streamer Mode's big HUD)? Just the number.
		if _on_way.global_position.x + _on_way.get_minimum_size().x > _plaque.global_position.x - 8.0:
			_on_way.text = amount
		_on_way.reset_size()


## Use the existing sign so a milestone doesn't cover your aim or gift alerts.
## Keep the rope and plaque in place so the chat rows don't jump around.
func show_milestone(m: MilestoneDef, compact: bool) -> void:
	_celebrating = m != null
	var in_sign: bool = compact and _celebrating
	if in_sign:
		_milestone_line.text = "%s   +%d Eco" % [m.title, m.eco_points]
		_milestone_detail.text = m.reward_text
		_bump(_plaque, feel.counter_bump_scale)
	_milestone_line.visible = in_sign
	_milestone_detail.visible = in_sign
	_percent_label.get_parent_control().visible = not in_sign
	_left_label.visible = not in_sign


## Eco Points show up under the coins once you've earned your first one.
func _on_eco_points_changed(_total: int, delta_points: int) -> void:
	_refresh_eco()
	if delta_points > 0:
		_bump(_eco_box, 1.25)


func _refresh_eco() -> void:
	_eco_box.visible = GameState.lifetime_eco_points > 0
	_eco_label.text = str(GameState.eco_points)
	# The permanent Sea Chart shortcut replaces a second, bouncing prompt.


func _on_trash_collected(_cell: Vector2i, _type_index: int, _count: int) -> void:
	_refresh_percent(true)
	if not _taught_grab:
		_taught_grab = true
		GameState.tips_seen[&"grab"] = true
		_show_hint(_persistent_hint(), 0.0)


func _on_bulk_collected(_where: Vector3, _pieces: int, source: StringName) -> void:
	_refresh_percent(true)
	# The vacuum and magnet send their catch straight to the Recycler: still
	# proof you know how to grab, so the "click to grab" hint can retire.
	if not _taught_grab and (source == &"vacuum" or source == &"magnet"):
		_taught_grab = true
		GameState.tips_seen[&"grab"] = true
		_show_hint(_persistent_hint(), 0.0)


func _on_hold_changed(held: int, capacity: int) -> void:
	_hold_slots.capacity = capacity
	var cols := PackedColorArray()
	for i: int in mini(held, GameState.hold.size()):
		cols.append(types[GameState.hold[i]].crust_color)
	_hold_slots.set_contents(cols)
	_hold_label.text = "HOLD   %d/%d" % [held, capacity]
	var was_full: bool = _hold_full
	_hold_full = held >= capacity
	if _hold_full != was_full:
		_bump(_hold_box, 1.1)
	# Retire a refusal as soon as the player fixes it, even if the belt
	# emptied the hold or we picked up trash during the empty-hold warning.
	if (held == 0 and (_hint == Hint.HOLD_FULL or _hint == Hint.LOOK_RECYCLER)) \
			or (held > 0 and _hint == Hint.EMPTY):
		_hint_timer = 0.0
	if _hint_timer <= 0.0:
		_hint = _persistent_hint()
		_apply_hint_text()


func _on_action_refused(reason: StringName, _where: Vector3) -> void:
	match reason:
		&"hold_full":
			_hold_warn = 1.0
			_hold_shake = 1.0
			_show_hint(Hint.HOLD_FULL, HINT_TIME)
		&"too_far":
			_show_hint(Hint.TOO_FAR, HINT_TIME)
		&"hold_empty":
			_show_hint(Hint.EMPTY, HINT_TIME)
		&"look_at_recycler":
			_show_hint(Hint.LOOK_RECYCLER, HINT_TIME)


func _on_boat_bumped(_where: Vector3, _strength: float) -> void:
	# The splash and thud still play on every bump. Teach the cause just once.
	if GameState.tips_seen.has(&"blocked") or _hint_timer > 0.0 or _look_box.visible \
			or Settings.popups == Settings.Popups.OFF or not GameState.is_playing():
		return
	GameState.tips_seen[&"blocked"] = true
	_show_hint(Hint.BLOCKED, HINT_TIME)


func _on_deposited(_count: int, _coins: float) -> void:
	if not _taught_deposit:
		_taught_deposit = true
		GameState.tips_seen[&"deposit"] = true
		_show_hint(_persistent_hint(), 0.0)


## The hint that should show when nothing temporary is up.
func _persistent_hint() -> Hint:
	if not _taught_grab:
		return Hint.START
	if not _taught_deposit and first_person and not GameState.hold.is_empty():
		return Hint.CARRY
	if not _taught_deposit and _hold_full:
		return Hint.HOLD_FULL
	if _taught_deposit and not _taught_sail:
		return Hint.SAIL
	return Hint.NONE


func _show_hint(h: Hint, seconds: float) -> void:
	_hint = h
	_hint_timer = seconds
	_apply_hint_text()
	if h != Hint.NONE:
		_bump(_hint_box, 1.08)


func _apply_hint_text() -> void:
	match _hint:
		Hint.START:
			_hint_label.text = InputDefaults.words("{key:grab} to grab trash inside the dashed line.")
		Hint.CARRY, Hint.HOLD_FULL, Hint.LOOK_RECYCLER:
			var prefix: String = "Hold full! " if _hint == Hint.HOLD_FULL else ""
			if first_person and not _deposit_ready:
				prefix += "Move closer to the Recycler. "
			_hint_label.text = prefix + InputDefaults.deposit_hint() + " to unload."
		Hint.TOO_FAR:
			_hint_label.text = "Too far. Move closer."
			if first_person and _walker != null and _walker.at_tiller:
				_hint_label.text = InputDefaults.words("Too far. {key:tiller} to walk closer.")
		Hint.EMPTY:
			_hint_label.text = "Hold empty. Grab some trash first."
		Hint.SAIL:
			_hint_label.text = InputDefaults.words("{key:move} to sail through clear water.")
		Hint.BLOCKED:
			_hint_label.text = "Trash ahead. Clear a path to sail."


## Every text that names a key (again when keys change).
func _name_keys() -> void:
	for child: Node in _shortcuts.get_children():
		var badge := child as ShortcutBadge
		badge.set_action(badge.name, SHORTCUTS[badge.name])
	_tiller_action = ""
	_steering_action = ""
	_update_tiller_badge()
	_layout_footer()
	_refresh_look_prompt()
	_apply_hint_text()


func _on_aim_changed(kind: StringName) -> void:
	_aim = kind
	_crosshair.set_kind(kind)
	_refresh_look_prompt()


func _on_look_captured(captured: bool) -> void:
	_captured = captured
	_refresh_look_prompt()


func _refresh_look_prompt() -> void:
	var wanted: bool = true
	if first_person and look_prompt_enabled and not _captured:
		_look_label.text = "Right stick to look around." if InputDefaults.using_pad else "Click to look around."
	elif _aim == &"drop" or (first_person and _deposit_ready \
			and (not _taught_deposit or Settings.popups == Settings.Popups.ALL)):
		_look_label.text = InputDefaults.deposit_hint() + " to unload."
	else:
		wanted = false
	if wanted and not _look_box.visible:
		_bump(_look_box, 1.06)
	_look_box.visible = wanted


## First person: while you carry trash and the Recycler is off-screen, a green
## arrow at the screen edge points the way.
func _update_arrow() -> void:
	var want: bool = first_person and not _deposit_ready and _recycler != null and not GameState.hold.is_empty()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not want or cam == null:
		_arrow.visible = false
		return
	var world: Vector3 = _recycler.hopper_world_position()
	# Calculate the edge in the same HUD units as the hotbar. In Streamer
	# Mode only the projected world position still uses viewport units.
	var margins := Vector2(ARROW_MARGIN.x * 2.0, ARROW_MARGIN.y + ARROW_MARGIN.z)
	var inner := Rect2(Vector2(ARROW_MARGIN.x, ARROW_MARGIN.y), (_root.size - margins).max(Vector2.ONE))
	if not cam.is_position_behind(world) and inner.has_point(cam.unproject_position(world) / scale):
		_arrow.visible = false
		return
	# Which way to turn: the Recycler's direction as seen from the camera.
	var local: Vector3 = cam.global_transform.affine_inverse() * world
	var dir := Vector2(local.x, -local.y)
	if dir.length_squared() < 0.0001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	# Slide out from the middle until we hit the margin box.
	var c: Vector2 = inner.get_center()
	var half: Vector2 = inner.size * 0.5
	var reach: float = minf(half.x / maxf(absf(dir.x), 0.0001), half.y / maxf(absf(dir.y), 0.0001))
	_arrow.visible = true
	_arrow.angle = dir.angle()
	var nudge: float = sin(Time.get_ticks_msec() * 0.009) * 7.0
	_arrow.position = c + dir * (reach + nudge) - _arrow.size * 0.5


func _bump(c: Control, amount: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _bumped_at.get(c, -100000) < int(feel.counter_bump_gap * 1000.0):
		return
	_bumped_at[c] = now
	c.pivot_offset = c.size * 0.5
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# =============================================================================
# Building the layout
# =============================================================================

func _build() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_root = root
	# Phase 8: one holder per corner (top left, top right, bottom left, bottom
	# right, the order of Settings.WebcamCorner minus NONE).
	for preset: int in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_LEFT,
			Control.PRESET_BOTTOM_RIGHT]:
		var corner := Control.new()
		corner.set_anchors_preset(preset)
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(corner)
		_corners.append(corner)

	# --- Top center: the % plaque ------------------------------------------
	var top := CenterContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_top = 14.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	_plaque = PanelContainer.new()
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Carved plaque with brass rivets in the corners (no rope: the bar is one).
	var wood := StoryBox.make(PLAQUE_WOOD, PLAQUE_EDGE, 7, 22, false)
	wood.content_margin_left = 34.0
	wood.content_margin_right = 34.0
	wood.content_margin_top = 8.0
	wood.content_margin_bottom = 14.0
	_plaque.add_theme_stylebox_override(&"panel", wood)
	_plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_top_col = VBoxContainer.new()
	_top_col.add_theme_constant_override(&"separation", 6)
	_top_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_top_col)
	_top_col.add_child(_plaque)
	# Keep the steering state beside the action that changes it. This stays
	# readable on a stream even when the footer has to shrink for a webcam.
	_steering_pill = PanelContainer.new()
	_steering_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steering_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_steering_pill.add_theme_stylebox_override(&"panel", UiTheme.panel_box(Color("173c42"), GOLD, 2, 12))
	_steering_pill.hide()
	_top_col.add_child(_steering_pill)
	var helm := HBoxContainer.new()
	helm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	helm.add_theme_constant_override(&"separation", 16)
	_steering_pill.add_child(helm)
	_steering = _label(UiTheme.body_font(900), 21, GOLD, 0)
	helm.add_child(_steering)
	_steering_switch = ShortcutBadge.new()
	helm.add_child(_steering_switch)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_child(col)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	_percent_label = _label(UiTheme.display_font(), 58, CREAM, 14)
	_percent_label.text = "0.0000%"
	row.add_child(_percent_label)
	var cleaned: Label = _label(UiTheme.display_font(), 30, GOLD, 10)
	cleaned.text = "CLEANED"
	cleaned.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(cleaned)
	_left_label = _label(UiTheme.body_font(900), 20, CREAM, 7)
	_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_left_label)
	_milestone_line = _label(UiTheme.display_font(), 34, GOLD, 9)
	_milestone_line.custom_minimum_size.y = row.get_combined_minimum_size().y
	_milestone_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_milestone_detail = _label(UiTheme.body_font(900), 18, CREAM, 6)
	_milestone_detail.custom_minimum_size.y = _left_label.get_combined_minimum_size().y
	for line: Label in [_milestone_line, _milestone_detail]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.visible = false
		col.add_child(line)
	_rope = RopeBar.new()
	_rope.custom_minimum_size = Vector2(380, 24)
	_rope.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_rope)

	# --- Top left: coins -----------------------------------------------------
	_coins_box = _pill()
	_coins_box.position = Vector2(24, 24)
	_corners[0].add_child(_coins_box)
	var coins_row := HBoxContainer.new()
	coins_row.add_theme_constant_override(&"separation", 10)
	coins_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coins_box.add_child(coins_row)
	_coin_icon = CoinIcon.new()
	_coin_icon.custom_minimum_size = Vector2(40, 40)
	coins_row.add_child(_coin_icon)
	_coins_label = _label(UiTheme.display_font(), 36, GOLD, 10)
	_coins_label.custom_minimum_size = Vector2(90, 0)
	_coins_label.text = "0"
	coins_row.add_child(_coins_label)
	_income_label = _label(UiTheme.body_font(900), 18, Color("205b52"), 0)
	_income_label.text = "0 coins/s"
	coins_row.add_child(_income_label)

	_on_way = _label(UiTheme.body_font(900), 22, GOLD, 7)
	_on_way.modulate.a = 0.0
	_corners[0].add_child(_on_way)

	# Eco Points (a leaf), under the coins.
	_eco_box = _pill()
	_eco_box.position = Vector2(24.0, 98.0)
	_eco_box.visible = false
	_corners[0].add_child(_eco_box)
	var eco_row := HBoxContainer.new()
	eco_row.add_theme_constant_override(&"separation", 8)
	eco_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eco_box.add_child(eco_row)
	var leaf := IconView.new()
	leaf.icon = &"eco"
	leaf.custom_minimum_size = Vector2(32, 32)
	eco_row.add_child(leaf)
	_eco_label = _label(UiTheme.display_font(), 28, Color("8fe06a"), 9)
	_eco_label.text = "0"
	_eco_label.custom_minimum_size = Vector2(34, 0)
	eco_row.add_child(_eco_label)

	# --- Bottom left: the hold -------------------------------------------------
	var bottom_left: Control = _corners[2]
	_hold_box = _pill()
	bottom_left.add_child(_hold_box)
	var hold_col := VBoxContainer.new()
	hold_col.add_theme_constant_override(&"separation", 4)
	hold_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_box.add_child(hold_col)
	_hold_label = _label(UiTheme.display_font(), 22, INK, 0)
	hold_col.add_child(_hold_label)
	_hold_slots = HoldSlots.new()
	hold_col.add_child(_hold_slots)
	_hopper_label = _label(UiTheme.body_font(900), 17, Color("205b52"), 0)
	hold_col.add_child(_hopper_label)
	_queue_label = _label(UiTheme.body_font(800), 16, INK, 0)
	_queue_label.visible = false
	hold_col.add_child(_queue_label)
	_rig_label = _label(UiTheme.body_font(900), 16, Color("285282"), 0)
	_rig_label.visible = false
	hold_col.add_child(_rig_label)
	_hold_box.resized.connect(_place_hold_box)
	_place_hold_box()

	# --- Bottom center: hints --------------------------------------------------
	var bottom := CenterContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.offset_top = -252.0
	bottom.offset_bottom = -196.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	_hint_box = _pill()
	_hint_box.modulate.a = 0.0
	bottom.add_child(_hint_box)
	_hint_label = _label(UiTheme.body_font(800), 21, INK, 0)
	_hint_box.add_child(_hint_label)

	# --- Center: first-person crosshair, look note and Recycler arrow -------
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(middle)
	_crosshair = Crosshair.new()
	middle.add_child(_crosshair)
	var look_area := CenterContainer.new()
	look_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	look_area.offset_top = 150.0
	look_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(look_area)
	_look_box = _pill()
	_look_box.visible = false
	look_area.add_child(_look_box)
	_look_label = _label(UiTheme.body_font(900), 22, INK, 0)
	_look_box.add_child(_look_label)
	_arrow = EdgeArrow.new()
	_arrow.visible = false
	root.add_child(_arrow)
	# Man overboard: a sea-blue flash over everything, and the shout.
	_overboard_fade = ColorRect.new()
	_overboard_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overboard_fade.color = Color(0.12, 0.42, 0.78, 0.0)
	_overboard_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overboard_fade.visible = false
	root.add_child(_overboard_fade)
	var shout_area := CenterContainer.new()
	shout_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	shout_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shout_area)
	_overboard_label = _label(UiTheme.display_font(), 78, CREAM, 14)
	_overboard_label.text = "MAN OVERBOARD!"
	_overboard_label.visible = false
	shout_area.add_child(_overboard_label)

	# --- Bottom center: the tool hotbar; under the coins: the combo meter -----
	_hotbar = Hotbar.new()
	root.add_child(_hotbar)
	_shortcuts = HBoxContainer.new()
	_shortcuts.name = "Shortcuts"
	_shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcuts.add_theme_constant_override(&"separation", FOOTER_GAP)
	root.add_child(_shortcuts)
	for action: StringName in SHORTCUTS:
		var badge := ShortcutBadge.new()
		badge.name = action
		_shortcuts.add_child(badge)
		if action == &"tiller":
			_tiller_badge = badge
	_hotbar.minimum_size_changed.connect(_layout_footer)
	_shortcuts.minimum_size_changed.connect(_layout_footer)
	_combo = ComboMeter.new()
	_combo.setup(feel)
	_combo.position = Vector2(30.0, 168.0)
	_corners[0].add_child(_combo)
	# Bottom right: the Nitro Gust button (once you own it).
	var gust_area: Control = _corners[3]
	_gust = GustBadge.new()
	_gust.position = Vector2(-GustBadge.SIZE - 30.0, -GustBadge.SIZE - 46.0)
	gust_area.add_child(_gust)


## Reserve the corners before centering the tools and shortcuts. A webcam
## along the bottom takes the place of that corner's normal readout. Only
## recalculate on layout or controls changes, not as the boat moves.
func _layout_footer() -> void:
	if _shortcuts == null or _root.size.x <= 0.0:
		return
	var cam: Rect2 = webcam_rect()
	var left: float = _hold_box.size.x + 48.0
	var right: float = _root.size.x - GustBadge.SIZE - 60.0
	if cam.position.y > 0.0:
		if cam.position.x == 0.0:
			left = cam.end.x + 12.0
		else:
			right = cam.position.x - 12.0
	var width: float = maxf(right - left, 1.0)
	var used: float = 0.0
	for i: int in _shortcuts.get_child_count():
		var badge := _shortcuts.get_child(i) as ShortcutBadge
		if badge == _tiller_badge and _tiller_action.is_empty():
			badge.visible = false
			continue
		used += badge.custom_minimum_size.x + (FOOTER_GAP if i > 0 else 0)
		badge.visible = i < ESSENTIAL_SHORTCUTS or used <= width
	_shortcuts.reset_size()
	_hotbar.reset_size()
	_fit_row(_shortcuts, left, width, 14.0)
	_fit_row(_hotbar, left, width, 56.0)


func _fit_row(row: Control, left: float, width: float, bottom: float) -> void:
	var factor: float = minf(1.0, width / maxf(row.size.x, 1.0))
	row.scale = Vector2.ONE * factor
	var extent: Vector2 = row.size * factor
	var x: float = clampf((_root.size.x - extent.x) * 0.5, left, left + width - extent.x)
	row.position = Vector2(x, _root.size.y - bottom - extent.y).round()


## Keep Walk / Steer with the other keys, not in front of the boat.
func _update_tiller_badge() -> void:
	var text: String = ""
	var chase: bool = not first_person and _walker != null and not _walker.is_overboard() and _walker.has_autopilot()
	if chase:
		var seeking: bool = _walker.boat.autopilot.level == 2
		var automatic: bool = not _walker.at_tiller
		var mode: String = "AUTO · Trash Seeker" if seeking else "CRUISE"
		if not automatic:
			mode = "MANUAL"
		var action: String = "Take over" if automatic else ("Start Auto" if seeking else "Start Cruise")
		if not _steering_pill.visible or mode != _steering.text or action != _steering_action:
			_steering.text = mode
			_steering.add_theme_color_override(&"font_color", Color("85ffac") if automatic else GOLD)
			_steering_action = action
			_steering_switch.set_action(&"tiller", action)
	if _steering_pill.visible != chase:
		_steering_pill.visible = chase
	if first_person and _walker != null and not _walker.is_overboard():
		var pilot: Autopilot = _walker.boat.autopilot
		if _walker.at_tiller:
			text = "Walk"
			if pilot != null and pilot.level == 2:
				text = "Walk + Seek"
			elif pilot != null and pilot.level == 1:
				text = "Walk + Cruise"
		elif _walker.near_tiller():
			text = "Steer"
	if text != _tiller_action:
		_tiller_action = text
		_tiller_badge.set_action(&"tiller", text)
		_layout_footer()
		if _hint == Hint.TOO_FAR:
			_apply_hint_text()


func _update_walk_prompts(delta: float) -> void:
	_update_tiller_badge()
	if _overboard_t >= 0.0:
		_overboard_t += delta
		var u: float = _overboard_t / _overboard_time
		# Up fast, hold while you're moved, then clear.
		_overboard_fade.color.a = 0.85 * (smoothstep(0.0, 0.25, u) - smoothstep(0.55, 1.0, u))
		_overboard_label.modulate.a = 1.0 - smoothstep(0.75, 1.0, u)
		if u >= 1.0:
			_overboard_t = -1.0
			_overboard_label.visible = false
			_overboard_fade.visible = false


func _place_hold_box() -> void:
	_hold_box_home = Vector2(24.0, -_hold_box.size.y - 24.0)
	_hold_box.position = _hold_box_home
	_layout_footer()


func _pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.panel_box(PILL, Color("8e5a2e"), 4, 18)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override(&"panel", sb)
	return p


func _label(font: Font, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	if outline > 0:
		l.add_theme_color_override(&"font_outline_color", INK)
		l.add_theme_constant_override(&"outline_size", outline)
	return l
