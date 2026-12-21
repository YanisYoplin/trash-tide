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

const WINDOW_MODE_NAMES: PackedStringArray = ["Windowed", "Borderless Fullscreen", "Exclusive Fullscreen"]
const VSYNC_NAMES: PackedStringArray = ["Off", "On", "Adaptive", "Mailbox"]
const UPSCALER_NAMES: PackedStringArray = ["Bilinear", "AMD FSR 1", "AMD FSR 2"]
const MSAA_NAMES: PackedStringArray = ["Off", "2x", "4x", "8x"]
const SCREEN_AA_NAMES: PackedStringArray = ["Off", "FXAA", "SMAA"]
const POPUPS_NAMES: PackedStringArray = ["All", "Big moments only", "Off"]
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
			&"mouse_sensitivity", &"invert_mouse_y", &"field_of_view", &"camera_sway"],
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

# --- Gameplay -------------------------------------------------------------------
var screen_shake: float = 1.0
## Pop-up text: ALL, BIG_ONLY (no per-piece coin numbers or small extras)
## or OFF (only messages you need, like "Too far!").
var popups: int = Popups.ALL
var colorblind_palette: bool = false
var pause_on_focus_loss: bool = true
## First-person view: mouse speed (1 = normal), flip up/down, how wide you see
## (degrees, top to bottom) and how much your head rocks with the boat (0..1).
var mouse_sensitivity: float = 1.0
var invert_mouse_y: bool = false
var field_of_view: float = 72.0
var camera_sway: float = 1.0

## All quality presets loaded from res://data/quality_presets/.
var presets: Dictionary[StringName, QualityPreset] = {}
## The active preset with the player's own picks applied (rebuilt when needed).
var _effective: QualityPreset


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputDefaults.register_defaults()
	load_presets()
	if not load_from(SETTINGS_PATH):
		# First launch: start from the default preset's graphics.
		apply_preset(DEFAULT_PRESET, false)
	apply_all()


# =============================================================================
# Presets
# =============================================================================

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
	save()
	EventBus.settings_changed.emit(section, key)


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
func load_from(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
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
	_effective = null
	_sanitize()
	return true
