extends Node
## SaveSystem: keeps your game safe in user:// (your PC's app-data folder).
##
##   * saves by itself every 30 s, on every milestone, when you switch to
##     another window, when a menu opens, and when you quit
##   * keeps three older copies (savegame.bak1 = the newest one). If the save
##     is ever damaged, the game quietly loads the best copy instead
##   * the slow part (shrinking a million pieces) runs on another CPU core,
##     so saving never makes the game stutter
##   * works out what the Night Shift crew earned while you were away
##
## How a game starts: World asks take_game() while it builds. It gets the
## save, or the plan for a fresh ocean (New Game / New Ocean+), or nothing.
##
## Developer runs (screenshots, benchmarks, tests) never touch the real save.

const SAVE_PATH: String = "user://savegame.dat"
const BACKUP_COUNT: int = 3
const DEF_PATH: String = "res://data/save.tres"
const NEW_OCEAN_PATH: String = "res://data/new_ocean.tres"
## Viewers kept per chat leaderboard.
const KEEP_VIEWERS: int = 25

var def: SaveDef
var new_ocean: NewOceanDef
## Where the old game goes when you start a new one, and a copy of a save
## that couldn't be read (just in case). Named after `path`, so developer
## tests with their own file never touch yours.
func old_game_path() -> String:
	return path.get_basename() + "_before_new_game.dat"


func broken_path() -> String:
	return path.get_basename() + "_damaged.dat"


## False = never read or write the disk (developer runs).
var enabled: bool = true
## A screenshot, benchmark or test run (nobody is playing).
var dev_run: bool = false
var path: String = SAVE_PATH
## After the next (re)build of the world, go straight into the game instead
## of the title screen (New Game and New Ocean+ do this).
var skip_title: bool = false
## The world has been built before in this run: no boot splash needed.
var started_before: bool = false
## Something the player should know about their save (Main shows it).
var notice: String = ""
## The loaded game's age in seconds and what it was earning (Night Shift).
var away_seconds: float = 0.0
var away_income: float = 0.0
## When we last saved (Time.get_ticks_msec, 0 = not yet), and how it went.
var last_saved_msec: int = 0
var last_save_ok: bool = true
## The last save's numbers, for F1: milliseconds on the main thread, on the
## other core, and the file size in KB.
var stat_main_ms: float = 0.0
var stat_work_ms: float = 0.0
var stat_kb: float = 0.0

## The tide that hides the screen while the world is rebuilt.
var curtain: Curtain

var _world: World
var _fresh: Dictionary = {}
var _timer: float = 0.0
var _task: int = -1
var _result: Dictionary = {}
var _last_backup_msec: int = -1
var _loaded_ok: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	def = load(DEF_PATH) as SaveDef if ResourceLoader.exists(DEF_PATH) else null
	if def == null:
		def = SaveDef.new()
	new_ocean = load(NEW_OCEAN_PATH) as NewOceanDef if ResourceLoader.exists(NEW_OCEAN_PATH) else null
	if new_ocean == null:
		new_ocean = NewOceanDef.new()
	dev_run = is_dev_run()
	enabled = not dev_run
	curtain = Curtain.new()
	add_child(curtain)
	# Saving works, so the Night Shift stop on the Sea Chart can open.
	GameState.features[&"saves"] = true
	EventBus.milestone_reached.connect(func(_i: int, _percent: float) -> void: save_now.call_deferred())


## Screenshots, benchmarks, tests and other runs without a player.
static func is_dev_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture") or arg.begins_with("--bench"):
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_now()


func _exit_tree() -> void:
	_finish_task(true)


func _process(delta: float) -> void:
	_finish_task(false)
	if not _can_save():
		return
	_timer += delta / maxf(Engine.time_scale, 0.01)
	if _timer >= def.autosave_seconds:
		save_now()


# =============================================================================
# Loading
# =============================================================================

## Is there a game to continue?
func has_save() -> bool:
	if not enabled:
		return false
	if FileAccess.file_exists(path):
		return true
	for i: int in range(1, BACKUP_COUNT + 1):
		if FileAccess.file_exists(SaveCodec.backup_path(path, i)):
			return true
	return false


## True if this world was built from a save (so the title can say Continue).
func has_loaded_game() -> bool:
	return _loaded_ok


## World calls this while it builds: the saved game, or {"fresh": true, ...}
## for a new ocean, or {} (a first start).
func take_game() -> Dictionary:
	_loaded_ok = false
	away_seconds = 0.0
	away_income = 0.0
	_timer = 0.0
	if not _fresh.is_empty():
		var plan: Dictionary = _fresh
		_fresh = {}
		return plan
	if not enabled:
		return {}
	var got: SaveCodec.Loaded = SaveCodec.read_file(path)
	if got.status == SaveCodec.Status.NEWER:
		notice = "Your save was made by a newer Trash Tide. Update the game to keep playing it."
		return {}
	if got.status != SaveCodec.Status.OK:
		var broken: bool = got.status == SaveCodec.Status.BROKEN
		if broken:
			_copy(path, broken_path())
		for i: int in range(1, BACKUP_COUNT + 1):
			got = SaveCodec.read_file(SaveCodec.backup_path(path, i))
			if got.status == SaveCodec.Status.OK:
				notice = "Your save was damaged, so we loaded a backup. Phew!"
				break
		if got.status != SaveCodec.Status.OK:
			if broken:
				notice = "Your save couldn't be read. A copy is kept, but you'll need to start a new game."
			return {}
	unpack_field(got.data)
	_loaded_ok = true
	away_seconds = maxf(Time.get_unix_time_from_system() - SaveCodec.num(got.data, "saved_at", 0.0), 0.0)
	away_income = maxf(SaveCodec.num(SaveCodec.part(got.data, "game"), "income", 0.0), 0.0)
	return got.data


## The save as World wants it: the trash grid's list of runs grows back.
## (TrashField.restore unpacks the moved pieces itself.)
static func unpack_field(data: Dictionary) -> void:
	var f: Dictionary = SaveCodec.part(data, "field")
	var n: int = SaveCodec.whole(f, "size", 0)
	var runs: Variant = f.get("alive")
	if n <= 0 or n > 4096 or not (runs is PackedInt32Array):
		return
	f["alive"] = SaveCodec.rle_decode(runs, n * n)


# =============================================================================
# Saving
# =============================================================================

## The world being played. World calls this once it's fully built.
func watch(world: World) -> void:
	_world = world


func _can_save() -> bool:
	if not enabled or _world == null or not is_instance_valid(_world) or not _world.is_inside_tree():
		return false
	return GameState.state != GameState.State.BOOT and GameState.state != GameState.State.TITLE


## Saves the game. `wait` = don't return until it's on the disk (quitting).
func save_now(wait: bool = false) -> void:
	if not _can_save():
		return
	if _task >= 0:
		if not wait:
			return # One is being written right now; the next one is soon enough.
		_finish_task(true)
	_timer = 0.0
	var t0: int = Time.get_ticks_usec()
	var data: Dictionary = _world.save_state()
	var now: int = Time.get_ticks_msec()
	var backup: bool = _last_backup_msec < 0 \
			or float(now - _last_backup_msec) >= def.backup_every_minutes * 60000.0
	if backup:
		_last_backup_msec = now
	stat_main_ms = float(Time.get_ticks_usec() - t0) * 0.001
	if wait:
		_write(data, path, backup)
		_report()
	else:
		_task = WorkerThreadPool.add_task(_write.bind(data, path, backup), false, "Save game")


## Runs on another CPU core: shrinks everything and writes the file.
func _write(data: Dictionary, to: String, backup: bool) -> void:
	var t0: int = Time.get_ticks_usec()
	pack_field(data)
	if backup:
		# Only ever back up a save that can be read.
		if SaveCodec.read_file(to).status == SaveCodec.Status.OK:
			SaveCodec.rotate_backups(to, BACKUP_COUNT)
	var err: Error = SaveCodec.write_file(to, data)
	var f := FileAccess.open(to, FileAccess.READ)
	_result = {"error": err, "ms": float(Time.get_ticks_usec() - t0) * 0.001,
			"kb": float(f.get_length()) / 1024.0 if f != null else 0.0}


static func pack_field(data: Dictionary) -> void:
	var f: Dictionary = data["field"]
	f["alive"] = SaveCodec.rle_encode(f["alive"])
	f["types"] = SaveCodec.sparse_encode(f["types"], TrashField.NO_OVERRIDE)


func _finish_task(wait: bool) -> void:
	if _task < 0:
		return
	if not wait and not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_report()


func _report() -> void:
	var was_ok: bool = last_save_ok
	last_save_ok = int(_result.get("error", FAILED)) == OK
	stat_work_ms = _result.get("ms", 0.0)
	stat_kb = _result.get("kb", 0.0)
	if last_save_ok:
		last_saved_msec = Time.get_ticks_msec()
		_loaded_ok = true
	elif was_ok:
		# Say it once, not every 30 seconds.
		EventBus.toast_requested.emit("Couldn't save your game. Is the disk full?", &"warning")
	EventBus.game_saved.emit(last_save_ok)


# =============================================================================
# Starting over
# =============================================================================

## New Game: the old game is put aside, and the world is built from scratch.
func start_new_game() -> void:
	_finish_task(true)
	_put_aside()
	_fresh = {"fresh": true, "ocean": 1}
	_rebuild_world(true)


## New Ocean+: a bigger ocean, a fresh start, and coins worth more for good.
func start_new_ocean() -> void:
	save_now(true)
	_put_aside()
	_fresh = {"fresh": true, "ocean": GameState.ocean_number + 1,
			"oceans_cleaned": GameState.oceans_cleaned, "tips": GameState.saved_tips(),
			"total_play_time": GameState.total_play_time}
	_rebuild_world(true)


## Settings > Game > Erase my game: back to a fresh title screen.
func erase_game() -> void:
	_finish_task(true)
	_put_aside()
	_fresh = {"fresh": true, "ocean": 1}
	_rebuild_world(false)


## Back to the title screen (saves first).
func quit_to_title() -> void:
	save_now(true)
	_rebuild_world(false)


## Saves, then closes the game.
func quit_game() -> void:
	save_now(true)
	get_tree().quit()


func _put_aside() -> void:
	if enabled:
		if FileAccess.file_exists(path):
			_copy(path, old_game_path())
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		for i: int in range(1, BACKUP_COUNT + 1):
			var b: String = SaveCodec.backup_path(path, i)
			if FileAccess.file_exists(b):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(b))
	_last_backup_msec = -1


func _rebuild_world(straight_in: bool) -> void:
	_world = null
	skip_title = straight_in
	started_before = true
	TimeScale.reset()
	get_tree().paused = false
	# Out of PLAYING first, so nothing acts on the world while it goes away.
	GameState.set_state(GameState.State.BOOT)
	get_tree().reload_current_scene.call_deferred()


func _copy(from: String, to: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


# =============================================================================
# While you were away
# =============================================================================

## What the Night Shift earned since the save, or 0 (no Night Shift, or you
## were only gone a moment).
func away_pay() -> float:
	if GameState.progress == null:
		return 0.0
	return OfflinePay.coins(def, away_income, GameState.progress.stat(&"offline_rate", 0.0), away_seconds)
