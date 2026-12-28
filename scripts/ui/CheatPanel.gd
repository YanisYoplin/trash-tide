class_name CheatPanel
extends CanvasLayer
## F3 cheat panel for testing (spec section 20). Only exists in debug builds
## (running from Godot) or when the game is started with `-- --debug`.
##
## Phase 2 buttons: coins, clean water around the boat, "+1% cleaned",
## time speed x1 / x5 / x20 and "boat back to start". Phase 3 adds a million
## coins, "next boat" (plays the NEW BOAT! show) and "all tools". Phase 4 adds
## Eco Points, every skill, "clean to the next milestone", a replay of any
## milestone (with its animals), a whirlpool and the Deckhand's big moves.
## Later phases add a new ocean.

## How much "+1%" and "clean around me" clear at most per press.
const ONE_PERCENT: float = 0.01
const SMALL_CLEAN_RADIUS: float = 6.0
const BIG_CLEAN_RADIUS: float = 20.0
## "+1%" searches outward from the boat, doubling the radius until it has
## found enough trash (m).
const SEARCH_START_RADIUS: float = 8.0
const SEARCH_MAX_RADIUS: float = 400.0
const TIME_SCALES: Array[float] = [1.0, 5.0, 20.0]
## Phase 5 cheats: what "Leave 2%" and "Leave 1,000 pieces" leave behind.
const SONAR_SHARE: float = 0.019
const LEAVE_PIECES: int = 1000

var field: TrashField
var boat: Boat
var hud: HUD
var sailing_fx: SailingFx
var world: World

var _panel: PanelContainer
var _speed_label: Label
var _milestone_pick: OptionButton


## True if cheats are allowed in this run.
static func allowed() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_user_args().has("--debug")


func setup(trash_field: TrashField, the_boat: Boat, the_hud: HUD, fx: SailingFx, the_world: World) -> void:
	world = the_world
	field = trash_field
	boat = the_boat
	hud = the_hud
	sailing_fx = fx
	name = "CheatPanel"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	EventBus.game_state_changed.connect(_on_state_changed)


func _on_state_changed(_previous: int, current: int) -> void:
	if current != GameState.State.PLAYING:
		visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_cheats") and GameState.is_playing() and not get_tree().paused:
		# Streamer Mode hides debug screens from the viewers.
		visible = not visible and not Settings.streamer_mode
		get_viewport().set_input_as_handled()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override(&"panel", UiTheme.panel_box())
	_panel.position = Vector2(24, 120)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Cheats (F3)"
	title.add_theme_font_override(&"font", UiTheme.display_font())
	title.add_theme_font_size_override(&"font_size", 26)
	title.add_theme_color_override(&"font_color", UiTheme.INK)
	box.add_child(title)
	_row(box, [["+100 coins", _add_coins.bind(100.0)], ["+10,000 coins", _add_coins.bind(10000.0)]])
	_row(box, [["+1,000,000 coins", _add_coins.bind(1000000.0)], ["Next boat", _next_boat], ["All tools", _all_tools]])
	_row(box, [["Clean around boat", _clean_around.bind(SMALL_CLEAN_RADIUS)],
			["Clean a big area", _clean_around.bind(BIG_CLEAN_RADIUS)]])
	_row(box, [["+1% cleaned", _clean_percent.bind(ONE_PERCENT)], ["Boat back to start", _back_to_start]])
	_row(box, [["+10 Eco Points", _add_eco.bind(10)], ["All skills", _all_skills], ["Whirlpool", _whirlpool]])
	var preview: String = "Back to title" if SaveSystem.rig_preview else "Ocean 10 kit"
	_row(box, [["Clean to next milestone", _clean_to_milestone], [preview, _rig_kit]])
	_row(box, [["Late-game kit", _late_kit], ["Next Recycler", _next_recycler]])
	_row(box, [["Leave 2% (Sonar)", _leave_share.bind(SONAR_SHARE)], ["Leave 1,000 pieces", _leave.bind(LEAVE_PIECES)]])
	# Phase 6: jump the clock ahead (sunset, night, dawn, day, then round again).
	_row(box, [["Time: sunset", _set_time.bind(0.6)], ["Night", _set_time.bind(0.8)],
			["Dawn", _set_time.bind(0.98)], ["Day", _set_time.bind(0.2)]])
	_milestone_row(box)
	_sound_rows(box)
	_row(box, [["Deckhand: panic", _deckhand.bind(Deckhand.Move.PANIC)],
			["Victory dance", _deckhand.bind(Deckhand.Move.DANCE)]])
	var speed_row: Array = []
	for s: float in TIME_SCALES:
		speed_row.append(["x%d" % int(s), _set_speed.bind(s)])
	_row(box, speed_row)
	_speed_label = Label.new()
	_speed_label.add_theme_color_override(&"font_color", UiTheme.INK)
	box.add_child(_speed_label)
	_show_speed()


func _row(parent: Container, buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	parent.add_child(row)
	for b: Array in buttons:
		var button := Button.new()
		button.text = b[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(b[1])
		row.add_child(button)


func _add_coins(amount: float) -> void:
	# Debug spending money isn't income for the live meter or victory stats.
	GameState.coins += amount
	EventBus.coins_changed.emit(GameState.coins, amount)


## Gives you the next bigger boat for free (with the NEW BOAT! show).
func _next_boat() -> void:
	var p: Progress = GameState.progress
	var best: UpgradeDef = null
	for u: UpgradeDef in p.shop.upgrades:
		if u.grants_boat == null or u.grants_boat.tier <= p.boat_tier():
			continue
		if best == null or u.grants_boat.tier < best.grants_boat.tier:
			best = u
	if best != null:
		GameState.grant(best, 1)


## Gives you every tool for free.
func _all_tools() -> void:
	for u: UpgradeDef in GameState.progress.shop.upgrades:
		if u.grants_tool != null and not GameState.progress.owns_tool(u.grants_tool.id):
			GameState.grant(u, 1)


func _clean_around(radius: float) -> void:
	var p: Vector3 = boat.global_position
	field.clear_nearest(Vector2(p.x, p.z), TrashField.SLOTS * int(radius * radius * 4.0), radius)
	hud.refresh_progress()


func _clean_percent(share: float) -> void:
	_clean_pieces(int(ceil(float(field.total_trash) * share)))


## Removes the `want` pieces nearest to the boat.
func _clean_pieces(want: int) -> void:
	var p: Vector3 = boat.global_position
	var radius: float = SEARCH_START_RADIUS
	while want > 0 and radius <= SEARCH_MAX_RADIUS:
		want -= field.clear_nearest(Vector2(p.x, p.z), want, radius)
		radius *= 2.0
	hud.refresh_progress()


# --- Phase 4 ------------------------------------------------------------------

func _add_eco(amount: int) -> void:
	GameState.add_eco_points(amount)


## Gives you every stop on the sea chart (even the ones that wait for a later phase).
func _all_skills() -> void:
	for n: SkillNodeDef in GameState.skills.def.nodes:
		GameState.grant_skill(n)


func _whirlpool() -> void:
	world.perks.open_whirlpool()


# --- Phase 5 ------------------------------------------------------------------

## Main checkpoints the voyage and builds a separate, temporary ocean.
func _rig_kit() -> void:
	if not GameState.is_playing() or get_tree().paused:
		return
	if SaveSystem.rig_preview:
		get_tree().call_group(&"game_root", &"quit_to_title")
	else:
		get_tree().call_group(&"game_root", &"preview_rig")


## The Mothership (with its show), every tool, and the Black Hole Recycler.
func _late_kit() -> void:
	var shop: ShopDef = GameState.progress.shop
	for id: StringName in [&"mothership", &"black_hole_recycler", &"drone_count"]:
		var u: UpgradeDef = shop.find(id)
		if u != null and not GameState.progress.is_maxed(u):
			GameState.grant(u, u.max_level if u.stat != &"" else 1)
	_all_tools()


## The next better Recycler, free.
func _next_recycler() -> void:
	var p: Progress = GameState.progress
	var best: UpgradeDef = null
	for u: UpgradeDef in p.shop.upgrades:
		if u.grants_recycler == null or u.grants_recycler.tier <= p.recycler.tier:
			continue
		if best == null or u.grants_recycler.tier < best.grants_recycler.tier:
			best = u
	if best != null:
		GameState.grant(best, 1)


## Cleans (nearest first) until only this share of the trash is left.
func _leave_share(share: float) -> void:
	_leave(int(float(field.total_trash) * share))


## Moves the day/night clock (0 = sunrise). Works only with "Day and night" on.
func _set_time(t: float) -> void:
	if world != null and world.day_cycle != null:
		world.day_cycle.time_of_day = t
		world.day_cycle.repaint()


## Cleans (nearest first) until only `left` pieces are left.
func _leave(left: int) -> void:
	_clean_pieces(field.remaining - left)
	world.milestone_show.skip_all()


## Cleans just enough to pass the next % milestone.
func _clean_to_milestone() -> void:
	var m: MilestoneDef = GameState.milestones.next_milestone()
	if m == null:
		return
	var goal: int = int(ceil(float(field.total_trash) * m.percent / 100.0))
	_clean_pieces(goal - field.removed)


## Pick any milestone and replay its banner (and bring its animals).
## Phase 7: hear any sound effect, and the band at each cleaning stage.
func _sound_rows(parent: Container) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	parent.add_child(row)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	var bank := load(AudioBus.BANK_PATH) as SoundBankDef
	for s: SoundDef in bank.sounds:
		pick.add_item(String(s.id))
	row.add_child(pick)
	var play := Button.new()
	play.text = "Play sound"
	play.focus_mode = Control.FOCUS_NONE
	play.pressed.connect(func() -> void: AudioBus.play(StringName(pick.get_item_text(pick.selected))))
	row.add_child(play)
	var band: Array = [["Band: real", _band.bind(-1.0)]]
	for pct: float in [0.0, 25.0, 50.0, 75.0, 100.0]:
		band.append(["%d%%" % int(pct), _band.bind(pct)])
	band.append(["Dance", _band.bind(-2.0)])
	band.append(["Next tune", _next_tune])
	_row(parent, band)


## The band as if the sea were `pct`% clean (-1 = the real %, -2 = the dance).
func _band(pct: float) -> void:
	if world.music != null:
		world.music.preview(pct)


## On to the next tune in the band's song book (F1 shows its name).
func _next_tune() -> void:
	if world.music != null:
		world.music.next_song()


func _milestone_row(parent: Container) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	parent.add_child(row)
	_milestone_pick = OptionButton.new()
	_milestone_pick.focus_mode = Control.FOCUS_NONE
	for i: int in GameState.milestones.count():
		_milestone_pick.add_item("%s%%" % SkillNodeDef.number_text(GameState.milestones.get_milestone(i).percent))
	row.add_child(_milestone_pick)
	var button := Button.new()
	button.text = "Play this milestone"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: world.preview_milestone(_milestone_pick.selected))
	row.add_child(button)


## Shows one of the Deckhand's moves from the camera behind the boat.
func _deckhand(move: Deckhand.Move) -> void:
	if world.is_first_person():
		world.set_first_person(false)
	world.deckhand.play(move)


func _back_to_start() -> void:
	boat.place(0.0, 0.0, 0.0)
	sailing_fx.reset_wake()


func _set_speed(speed: float) -> void:
	TimeScale.set_base(speed)
	_show_speed()


func _show_speed() -> void:
	_speed_label.text = "Time speed: x%d" % int(Engine.time_scale)
