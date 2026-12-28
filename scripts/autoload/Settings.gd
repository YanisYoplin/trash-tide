extends Node
## Settings: every player option (display, graphics, audio, gameplay).
##
## Values are saved to user://settings.cfg (the OS app-data folder) and applied
## to the window and renderer. Other systems react by listening to
## EventBus.settings_changed / EventBus.quality_preset_changed.
##
## To change a setting from code or UI, call:
##     Settings.set_value(&"display", &"vsync", Settings.VSyncMode.OFF)

const SETTINGS_PATH: String = "user://settings.cfg"
const PRESET_DIR: String = "res://data/quality_presets/"
const PRESET_IDS: Array[StringName] = [&"potato", &"low", &"medium", &"high", &"ultra"]
const DEFAULT_PRESET: StringName = &"high"

enum WindowMode { WINDOWED, BORDERLESS, EXCLUSIVE }
enum VSyncMode { OFF, ON, ADAPTIVE, MAILBOX }
enum Upscaler { BILINEAR, FSR1, FSR2 }
enum ScreenAA { OFF, FXAA, SMAA }
enum Popups { ALL, BIG_ONLY, OFF }
## Phase 6: the day/night cycle, or one time of day held forever.
enum TimeOfDay { CYCLE, DAY, SUNSET, NIGHT }
## Phase 8: where chat events come from, and the Streamer Mode webcam corner.
enum WsFormat { SIMPLE, TIKTOK, CUSTOM }
enum WebcamCorner { NONE, TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }

const WINDOW_MODE_NAMES: PackedStringArray = ["Windowed", "Borderless Fullscreen", "Exclusive Fullscreen"]
const VSYNC_NAMES: PackedStringArray = ["Off", "On", "Adaptive", "Mailbox"]
const UPSCALER_NAMES: PackedStringArray = ["Bilinear", "AMD FSR 1", "AMD FSR 2"]
const MSAA_NAMES: PackedStringArray = ["Off", "2x", "4x", "8x"]
const SCREEN_AA_NAMES: PackedStringArray = ["Off", "FXAA", "SMAA"]
const POPUPS_NAMES: PackedStringArray = ["All", "Big moments only", "Off"]
const WS_FORMAT_NAMES: PackedStringArray = ["Simple (user, kind, amount, platform)", "TikTok-style gift fields", "Custom fields"]
const WEBCAM_NAMES: PackedStringArray = ["None", "Top left", "Top right", "Bottom left", "Bottom right"]
const CAPTURE_SIZES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const CAPTURE_NAMES: PackedStringArray = ["Off", "1280 x 720", "1920 x 1080", "2560 x 1440"]
const KIND_NAMES: PackedStringArray = ["Help (chat cleans)", "Sabotage (chat dumps)"]
const TIME_OF_DAY_NAMES: PackedStringArray = ["Day and night", "Always day", "Always sunset", "Always night"]
## Phase 6 graphics choices (spec 19): how many trash pieces are drawn up close,
## how many animals swim around, how detailed the foam is.
const TRASH_BUDGET_CHOICES: Array[int] = [5000, 10000, 25000, 50000, 100000]
const WILDLIFE_CHOICES: Array[float] = [0.25, 0.5, 0.75, 1.0, 1.25]
const WILDLIFE_NAMES: PackedStringArray = ["A few", "Some", "Lots", "All", "Extra"]
const FOAM_DETAIL_NAMES: PackedStringArray = ["Simple", "Normal", "Full"]
## Settings that start from the quality preset's value (setting -> preset field).
const PRESET_FIELDS: Dictionary[StringName, StringName] = {
	&"small_trash_outlines": &"small_trash_outlines",
	&"trash_budget": &"trash_instance_budget",
	&"wildlife_amount": &"wildlife_multiplier",
	&"foam_detail": &"foam_detail",
}
## 0 = unlimited.
const FPS_CAP_CHOICES: Array[int] = [60, 120, 144, 165, 240, 0]
const RESOLUTION_CHOICES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160),
]

## Graphics settings that are a matter of taste, not speed: changing them
## doesn't turn the quality preset into "Custom".
const PRESET_FREE_KEYS: Array[StringName] = [&"vignette", &"time_of_day", &"wind_streaks"]

## Which variables get saved, grouped by config-file section.
const SAVED_KEYS: Dictionary = {
	&"display": [&"window_mode", &"resolution", &"monitor", &"vsync", &"fps_cap",
			&"render_scale", &"upscaler", &"ui_scale"],
	&"graphics": [&"preset_id", &"preset_modified", &"msaa", &"screen_space_aa",
			&"shadows", &"glow", &"vignette", &"time_of_day", &"wind_streaks",
			&"small_trash_outlines", &"trash_budget", &"wildlife_amount", &"foam_detail"],
	&"audio": [&"volume_master", &"volume_music", &"volume_sfx", &"volume_ambient", &"mute_in_background"],
	&"gameplay": [&"screen_shake", &"popups", &"colorblind_palette", &"pause_on_focus_loss",
			&"mouse_sensitivity", &"invert_mouse_y", &"field_of_view", &"camera_sway", &"hide_finished",
			&"pad_cursor_speed", &"pad_glyphs"],
	&"controls": [&"key_binds", &"pad_binds", &"pad_look_speed", &"pad_invert_y"],
	&"system": [&"speed_test_done"],
	&"stream": [&"twitch_on", &"twitch_channel", &"tiktok_on", &"tiktok_url", &"social_on", &"social_session",
			&"streamerbot_on", &"streamerbot_url", &"custom_on", &"custom_platform",
			&"free_chat_commands", &"command_cooldown", &"default_kind",
			&"websocket_url", &"websocket_format", &"ws_user_field", &"ws_amount_field", &"ws_count_field",
			&"ws_kind_field", &"ws_type_field", &"ws_message_field", &"ws_platform_field", &"sabotage_gifts", &"event_prices", &"prices_shown",
			&"follow_trash", &"follow_pieces", &"like_trash", &"like_pieces",
			&"team_tides", &"event_gap", &"event_power", &"dump_power",
			&"chat_paused", &"streamer_mode", &"streamer_hud_scale", &"webcam_corner", &"webcam_width",
			&"webcam_height", &"capture_size", &"blocked_words", &"show_leaderboard"],
}

# --- Display ------------------------------------------------------------------
var window_mode: int = WindowMode.WINDOWED
var resolution: Vector2i = Vector2i(1600, 900)
## -1 = whichever monitor the window is on.
var monitor: int = -1
var vsync: int = VSyncMode.ON
var fps_cap: int = 0
var render_scale: float = 1.0
var upscaler: int = Upscaler.BILINEAR
var ui_scale: float = 1.0

# --- Graphics -----------------------------------------------------------------
var preset_id: StringName = DEFAULT_PRESET
## True once the player tweaks an individual option after picking a preset.
var preset_modified: bool = false
var msaa: int = 1
var screen_space_aa: int = ScreenAA.OFF
var shadows: bool = true
var glow: bool = true
var vignette: bool = true
## Phase 6: day and night (TimeOfDay), and the white wind streaks.
var time_of_day: int = TimeOfDay.CYCLE
var wind_streaks: bool = true
## Phase 6: outlines on small trash, trash pieces drawn up close, animals, foam.
## They start from the quality preset; changing one makes it "Custom".
var small_trash_outlines: bool = true
var trash_budget: int = 50000
var wildlife_amount: float = 1.0
var foam_detail: int = 2

# --- Audio (0..1) ---------------------------------------------------------------
var volume_master: float = 0.8
var volume_music: float = 0.7
var volume_sfx: float = 0.8
var volume_ambient: float = 0.7
## Go quiet while another window is in front (Phase 7).
var mute_in_background: bool = true

# --- Stream (Phase 8) -------------------------------------------------------------
## Where chat events come from: any mix of these can be on at once (the F2
## simulator always works too).
## Twitch: the channel to read (read-only, no login needed).
var twitch_on: bool = false
var twitch_channel: String = ""
## TikTok LIVE: a bridge app on this computer (TikTok-Live-Connector style).
var tiktok_on: bool = false
var tiktok_url: String = "ws://127.0.0.1:21213/"
## Social Stream Ninja (YouTube, Kick, Facebook, TikTok... in one): your
## session ID, or the whole wss:// address. Kept private (a password box).
var social_on: bool = false
var social_session: String = ""
## Streamer.bot's local WebSocket server (YouTube and Kick).
var streamerbot_on: bool = false
var streamerbot_url: String = "ws://127.0.0.1:8080/"
## Any other bridge (the fields below): what to call its viewers' platform
## when a message doesn't say ("Facebook"...).
var custom_on: bool = false
var custom_platform: String = ""
## Free ! commands share one cooldown per viewer across all ten events.
# The old chat_commands key was on by default. Only an explicit opt-in
# to the new ten-command set should allow viewers to trigger free events.
var free_chat_commands: bool = false
var command_cooldown: float = 30.0
## Shared goals are opt-in and need no chat commands.
var team_tides: bool = false
## Pacing and strength change chat events, not what viewers pay. Sabotage
## gets its own adjustment on top of the shared power setting.
const MAX_EVENT_GAP: float = 15.0
const MIN_EVENT_POWER: float = 0.5
const MAX_EVENT_POWER: float = 1.5
var event_gap: float = 0.0
var event_power: float = 1.0
var dump_power: float = 1.0
## What cheers, subs and gifts without "clean" or "dump" in them do (0 help, 1 sabotage).
var default_kind: int = 0
## The other bridge's address and message format.
var websocket_url: String = "ws://127.0.0.1:8765/"
var websocket_format: int = WsFormat.SIMPLE
## Custom fields (dots go deeper: "data.nickname").
var ws_user_field: String = "user"
var ws_amount_field: String = "amount"
var ws_count_field: String = ""
var ws_kind_field: String = "kind"
var ws_type_field: String = "type"
var ws_message_field: String = "message"
var ws_platform_field: String = ""
## Gift names that count as sabotage (comma list); other gifts help.
var sabotage_gifts: String = ""
## What each chat event costs, per platform (the price menu). Only the prices
## the streamer changed: {"twitch": {"hungry_whale": 800}}. See ChatPrices.
var event_prices: Dictionary = {}
## Each new follower / each like drops trash, and how many pieces (ChatSocial).
var follow_trash: bool = true
var follow_pieces: int = 25
var like_trash: bool = true
var like_pieces: int = 1
const MOST_FOLLOW_PIECES: int = 1000
const MOST_LIKE_PIECES: int = 50
## Chats whose price menu has already popped up once ("twitch_on"...).
var prices_shown: PackedStringArray = []
## Chat events wait while this is on (the streamer needs a break).
var chat_paused: bool = false
## Streamer Mode: bigger HUD text, a webcam-safe corner, no debug panels.
var streamer_mode: bool = false
var streamer_hud_scale: float = 1.25
var webcam_corner: int = WebcamCorner.NONE
## The webcam's share of the screen width and height.
var webcam_width: float = 0.24
var webcam_height: float = 0.3
## Streamer Mode window: a borderless window of exactly this size (0 = off).
var capture_size: int = 0
## Names with these words in them show as "a viewer" (comma list).
var blocked_words: String = ""
var show_leaderboard: bool = true

# --- Gameplay -------------------------------------------------------------------
var screen_shake: float = 1.0
## Pop-up text: ALL, BIG_ONLY (no per-piece coin numbers or small extras)
## or OFF (only messages you need, like "Too far!").
var popups: int = Popups.BIG_ONLY
var colorblind_palette: bool = false
## The shop leaves out upgrades with nothing left to buy (the button at its bottom).
var hide_finished: bool = false
var pause_on_focus_loss: bool = true
## First-person view: mouse speed (1 = normal), flip up/down, how wide you see
## (degrees, top to bottom) and how much your head rocks with the boat (0..1).
var mouse_sensitivity: float = 1.0
var invert_mouse_y: bool = false
var field_of_view: float = 72.0
var camera_sway: float = 1.0

# --- Controls (Phase 9) ---------------------------------------------------------
## Only the keys the player changed: action name -> "key:87" / "mouse:2".
var key_binds: Dictionary = {}
## Only changed controller buttons: action name -> JoyButton number.
var pad_binds: Dictionary = {}
## Menu pointer speed (1 = normal) and button names (Auto, Xbox, PlayStation, Nintendo).
var pad_cursor_speed: float = 1.0
var pad_glyphs: int = 0
## Controller: how fast the right stick looks around (1 = normal), and flip it.
var pad_look_speed: float = 1.0
var pad_invert_y: bool = false
## The first-launch speed test has picked a quality preset.
var speed_test_done: bool = false

## All quality presets loaded from res://data/quality_presets/.
var presets: Dictionary[StringName, QualityPreset] = {}
## The active preset with the player's own picks applied (rebuilt when needed).
var _effective: QualityPreset


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_presets()
	# Load the player's graphics for captures, but never their live chat
	# connections. This must happen before World builds the chat adapters.
	var dev_run: bool = DisplayServer.get_name() == "headless" or Engine.is_editor_hint()
	for arg: String in OS.get_cmdline_args():
		if arg in ["--script", "-s", "--editor", "--import", "--quit", "--quit-after"]:
			dev_run = true
	# Only the robot player gets to save, and only in its own scratch folder.
	# Even there, never load live connections. Other dev flags stay read-only.
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var flow_test: bool = args.size() == 1 and args[0].begins_with("--flow-test=") \
			and OS.get_user_data_dir().contains("flow_test")
	for arg: String in args:
		if arg.begins_with("--") and not flow_test:
			dev_run = true
			break
	if dev_run:
		persist = false
	if not load_from(SETTINGS_PATH, not dev_run and not flow_test):
		# First launch: start from the default preset's graphics.
		apply_preset(DEFAULT_PRESET, false)
	else:
		# Settings from an older version: you've played before, so the speed
		# test doesn't need to surprise you now.
		speed_test_done = true
	# Keep the captain's bindings for hands-on tests. Only scripted runs
	# need the original keys and buttons to drive their input sequences.
	var hands_on: bool = (is_playtest(args) or (args.size() == 1 and args[0] == "--debug")) \
			and DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script")
	if (dev_run and not hands_on) or flow_test:
		key_binds.clear()
		pad_binds.clear()
		pad_glyphs = 0
	InputDefaults.apply(key_binds, pad_binds)
	apply_all()


# =============================================================================
# Presets
# =============================================================================

func is_playtest(args: PackedStringArray) -> bool:
	# Exports need the extra --debug switch to use the last-mile cheats.
	var kit: bool = args.has("--ocean-test") or args.has("--fleet-test")
	return (args.size() == 1 and (args[0] == "--playtest" or kit)) \
			or (args.size() == 2 and kit and args.has("--debug"))


func load_presets() -> void:
	presets.clear()
	for id: StringName in PRESET_IDS:
		var path: String = PRESET_DIR + String(id) + ".tres"
		if ResourceLoader.exists(path):
			var preset := load(path) as QualityPreset
			if preset != null:
				presets[id] = preset
	if presets.is_empty():
		# Never crash over missing data: fall back to built-in defaults.
		push_warning("Settings: no quality presets found in %s, using defaults." % PRESET_DIR)
		presets[DEFAULT_PRESET] = QualityPreset.new()


## The preset whose values (ocean density, foam, clouds...) are in use.
func get_active_preset() -> QualityPreset:
	if presets.has(preset_id):
		return presets[preset_id]
	if presets.has(DEFAULT_PRESET):
		return presets[DEFAULT_PRESET]
	return presets.values()[0]


## The quality numbers actually in use: the active preset with the player's own
## choices (trash outlines, trash pieces, wildlife, foam) applied on top.
func effective_preset() -> QualityPreset:
	if _effective == null:
		_effective = get_active_preset().duplicate() as QualityPreset
		for key: StringName in PRESET_FIELDS:
			_effective.set(PRESET_FIELDS[key], get(key))
	return _effective


## Presets sorted cheapest first (for menus).
func get_sorted_presets() -> Array[QualityPreset]:
	var list: Array[QualityPreset] = []
	for preset: QualityPreset in presets.values():
		list.append(preset)
	list.sort_custom(func(a: QualityPreset, b: QualityPreset) -> bool: return a.sort_order < b.sort_order)
	return list


## Copies a preset's values into the player's settings.
func apply_preset(id: StringName, apply_now: bool = true) -> void:
	if not presets.has(id):
		return
	var preset: QualityPreset = presets[id]
	preset_id = id
	preset_modified = false
	msaa = preset.msaa
	screen_space_aa = preset.screen_space_aa
	shadows = preset.shadows_enabled
	glow = preset.glow_enabled
	for key: StringName in PRESET_FIELDS:
		set(key, preset.get(PRESET_FIELDS[key]))
	_effective = null
	render_scale = preset.render_scale
	upscaler = preset.upscaler
	if apply_now:
		apply_all()
		save()
		EventBus.quality_preset_changed.emit(preset)
		EventBus.settings_changed.emit(&"graphics", &"preset_id")


# =============================================================================
# Changing values
# =============================================================================

## Changes one setting, applies it, saves, and tells everyone.
func set_value(section: StringName, key: StringName, value: Variant) -> void:
	if not (key in self):
		push_warning("Settings: unknown key '%s'" % key)
		return
	set(key, value)
	_effective = null
	if section == &"graphics" and not PRESET_FREE_KEYS.has(key):
		preset_modified = true
	_sanitize()
	match section:
		&"display":
			apply_display()
		&"graphics":
			apply_graphics()
		&"stream":
			if key == &"streamer_mode" or key == &"capture_size":
				apply_display()
	save()
	EventBus.settings_changed.emit(section, key)
	if key == &"pad_glyphs":
		EventBus.controls_changed.emit()


## Gives an action a new key (InputDefaults.rebind: the two swap if it was
## taken). `code` "" puts every key back to normal.
func rebind(action: StringName, code: String) -> void:
	key_binds = {} if code == "" else InputDefaults.rebind(key_binds, action, code)
	_apply_controls()


## A taken button swaps with its current owner. Start can only cancel, not bind.
func rebind_pad(action: StringName, button: JoyButton) -> void:
	var changed: Dictionary = InputDefaults.rebind_pad(pad_binds, action, button)
	if changed != pad_binds:
		pad_binds = changed
		_apply_controls()


func reset_pad_binds() -> void:
	pad_binds.clear()
	_apply_controls()


func _apply_controls() -> void:
	InputDefaults.apply(key_binds, pad_binds)
	save()
	EventBus.controls_changed.emit()


func toggle_fullscreen() -> void:
	var next: int = WindowMode.BORDERLESS if window_mode == WindowMode.WINDOWED else WindowMode.WINDOWED
	set_value(&"display", &"window_mode", next)


# =============================================================================
# Applying to the engine
# =============================================================================

func apply_all() -> void:
	_sanitize()
	apply_display()
	apply_graphics()


func apply_display() -> void:
	Engine.max_fps = fps_cap
	var vp := get_viewport()
	vp.scaling_3d_scale = render_scale
	match upscaler:
		Upscaler.FSR1:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		Upscaler.FSR2:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		_:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_tree().root.content_scale_factor = ui_scale
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if monitor >= 0 and monitor < DisplayServer.get_screen_count() and win.current_screen != monitor:
		win.current_screen = monitor
	# Streamer Mode capture window: borderless, exactly the size OBS records.
	var capture: Vector2i = CAPTURE_SIZES[capture_size] if streamer_mode else Vector2i.ZERO
	win.borderless = capture != Vector2i.ZERO and window_mode == WindowMode.WINDOWED
	if win.borderless:
		if win.mode != Window.MODE_WINDOWED:
			win.mode = Window.MODE_WINDOWED
		if win.size != capture:
			win.size = capture
			win.move_to_center()
		DisplayServer.window_set_vsync_mode(_vsync_mode())
		return
	match window_mode:
		WindowMode.BORDERLESS:
			win.mode = Window.MODE_FULLSCREEN
		WindowMode.EXCLUSIVE:
			win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			if win.mode != Window.MODE_WINDOWED:
				win.mode = Window.MODE_WINDOWED
			var usable := DisplayServer.screen_get_usable_rect(win.current_screen)
			var target := Vector2i(mini(resolution.x, usable.size.x), mini(resolution.y, usable.size.y))
			if win.size != target:
				win.size = target
				win.move_to_center()
	DisplayServer.window_set_vsync_mode(_vsync_mode())


func apply_graphics() -> void:
	var vp := get_viewport()
	# FSR 2 does its own temporal anti-aliasing and doesn't mix with MSAA.
	if upscaler == Upscaler.FSR2:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	else:
		vp.msaa_3d = msaa as Viewport.MSAA
	match screen_space_aa:
		ScreenAA.FXAA:
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		ScreenAA.SMAA:
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		_:
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	# Shadows, glow and vignette are applied by World / Vignette (they listen
	# to EventBus.settings_changed).


func _vsync_mode() -> DisplayServer.VSyncMode:
	match vsync:
		VSyncMode.OFF:
			return DisplayServer.VSYNC_DISABLED
		VSyncMode.ADAPTIVE:
			return DisplayServer.VSYNC_ADAPTIVE
		VSyncMode.MAILBOX:
			return DisplayServer.VSYNC_MAILBOX
	return DisplayServer.VSYNC_ENABLED


## Clamps every value into its valid range (protects against hand-edited files).
func _sanitize() -> void:
	window_mode = clampi(window_mode, 0, WindowMode.size() - 1)
	popups = clampi(popups, 0, Popups.size() - 1)
	time_of_day = clampi(time_of_day, 0, TimeOfDay.size() - 1)
	foam_detail = clampi(foam_detail, 0, FOAM_DETAIL_NAMES.size() - 1)
	trash_budget = clampi(trash_budget, 1000, 200000)
	wildlife_amount = clampf(wildlife_amount, 0.0, 2.0)
	vsync = clampi(vsync, 0, VSyncMode.size() - 1)
	upscaler = clampi(upscaler, 0, Upscaler.size() - 1)
	screen_space_aa = clampi(screen_space_aa, 0, ScreenAA.size() - 1)
	msaa = clampi(msaa, 0, MSAA_NAMES.size() - 1)
	fps_cap = maxi(fps_cap, 0)
	render_scale = clampf(render_scale, 0.5, 1.0)
	ui_scale = clampf(ui_scale, 0.5, 2.0)
	resolution = Vector2i(maxi(resolution.x, 640), maxi(resolution.y, 360))
	volume_master = clampf(volume_master, 0.0, 1.0)
	volume_music = clampf(volume_music, 0.0, 1.0)
	volume_sfx = clampf(volume_sfx, 0.0, 1.0)
	volume_ambient = clampf(volume_ambient, 0.0, 1.0)
	screen_shake = clampf(screen_shake, 0.0, 2.0)
	mouse_sensitivity = clampf(mouse_sensitivity, 0.1, 3.0)
	field_of_view = clampf(field_of_view, 60.0, 100.0)
	camera_sway = clampf(camera_sway, 0.0, 1.0)
	pad_look_speed = clampf(pad_look_speed, 0.2, 3.0)
	pad_cursor_speed = clampf(pad_cursor_speed, 0.25, 3.0) if is_finite(pad_cursor_speed) else 1.0
	pad_glyphs = clampi(pad_glyphs, 0, 3)
	websocket_format = clampi(websocket_format, 0, WsFormat.size() - 1)
	webcam_corner = clampi(webcam_corner, 0, WebcamCorner.size() - 1)
	capture_size = clampi(capture_size, 0, CAPTURE_SIZES.size() - 1)
	default_kind = clampi(default_kind, 0, 1)
	command_cooldown = clampf(command_cooldown, 0.0, 600.0)
	event_gap = clampf(event_gap, 0.0, MAX_EVENT_GAP) if is_finite(event_gap) else 0.0
	event_power = clampf(event_power, MIN_EVENT_POWER, MAX_EVENT_POWER) if is_finite(event_power) else 1.0
	dump_power = clampf(dump_power, MIN_EVENT_POWER, MAX_EVENT_POWER) if is_finite(dump_power) else 1.0
	follow_pieces = clampi(follow_pieces, 1, MOST_FOLLOW_PIECES)
	like_pieces = clampi(like_pieces, 1, MOST_LIKE_PIECES)
	streamer_hud_scale = clampf(streamer_hud_scale, 1.0, 2.0)
	webcam_width = clampf(webcam_width, 0.1, 0.5)
	webcam_height = clampf(webcam_height, 0.1, 0.6)
	twitch_channel = twitch_channel.strip_edges().trim_prefix("#").to_lower()
	if not presets.is_empty() and not presets.has(preset_id):
		preset_id = DEFAULT_PRESET


# =============================================================================
# Saving / loading
# =============================================================================

## Dev tools (screenshots, benchmarks) switch this off so they never
## overwrite the player's real settings file.
var persist: bool = true


func save() -> void:
	if not persist:
		return
	var err := save_to(SETTINGS_PATH)
	if err != OK:
		push_warning("Settings: could not save %s (error %d)" % [SETTINGS_PATH, err])


func save_to(path: String) -> Error:
	var cfg := ConfigFile.new()
	for section: StringName in SAVED_KEYS:
		var keys: Array = SAVED_KEYS[section]
		for key: StringName in keys:
			cfg.set_value(section, key, get(key))
	return cfg.save(path)


## Returns false when there was no (readable) settings file.
func load_from(path: String, include_stream: bool = true) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	if not include_stream and cfg.has_section("stream"):
		cfg.erase_section("stream")
	var missing: Array[StringName] = []
	for section: StringName in SAVED_KEYS:
		var keys: Array = SAVED_KEYS[section]
		for key: StringName in keys:
			if not cfg.has_section_key(section, key):
				missing.append(key)
				continue
			var value: Variant = cfg.get_value(section, key)
			var current: Variant = get(key)
			# Only accept values of the right type: a broken file never crashes the game.
			if typeof(value) == typeof(current):
				set(key, value)
			elif typeof(current) == TYPE_FLOAT and typeof(value) == TYPE_INT:
				set(key, float(value))
	# Settings saved by an older version: new preset-based choices follow the preset.
	if not presets.is_empty() and presets.has(preset_id):
		for key: StringName in missing:
			if PRESET_FIELDS.has(key):
				set(key, presets[preset_id].get(PRESET_FIELDS[key]))
	pad_binds = InputDefaults.clean_pad_binds(pad_binds)
	_upgrade_chat_source(cfg)
	_upgrade_gift_scale(cfg)
	_effective = null
	_sanitize()
	return true


## Settings saved before several chats could be on at once had one choice,
## "chat_source" (0 simulator, 1 Twitch, 2 a WebSocket bridge): turn it into
## the matching switch, once (the old key isn't saved again).
func _upgrade_chat_source(cfg: ConfigFile) -> void:
	if not cfg.has_section_key(&"stream", &"chat_source") or cfg.has_section_key(&"stream", &"twitch_on"):
		return
	var old: Variant = cfg.get_value(&"stream", &"chat_source")
	if not (old is int):
		return
	match int(old):
		1:
			twitch_on = true
		2:
			if websocket_format == WsFormat.TIKTOK:
				tiktok_on = true
				tiktok_url = websocket_url
				websocket_format = WsFormat.SIMPLE
			else:
				custom_on = true


## Before each event had a price there was one "Gift coins x" number, for
## TikTok gifts and the other bridge. Turn it into matching prices, once.
func _upgrade_gift_scale(cfg: ConfigFile) -> void:
	if not cfg.has_section_key(&"stream", &"gift_scale") or cfg.has_section_key(&"stream", &"event_prices"):
		return
	var old: Variant = cfg.get_value(&"stream", &"gift_scale")
	if not (old is float or old is int) or float(old) <= 0.0 or is_equal_approx(float(old), 1.0):
		return
	var stream_def := load("res://data/stream_events.tres") as StreamDef
	var platforms := PackedStringArray(["tiktok"])
	if custom_on:
		platforms.append(custom_platform if not custom_platform.is_empty() else ChatPrices.OTHER)
	event_prices = ChatPrices.from_gift_scale(stream_def, clampf(float(old), 0.01, 1000.0), platforms)


## True when any real chat (not just the F2 simulator) is switched on.
func any_chat_on() -> bool:
	return twitch_on or tiktok_on or social_on or streamerbot_on or custom_on
