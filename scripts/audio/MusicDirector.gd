class_name MusicDirector
extends Node
## Runs the music and the sea sounds. The music is made live on its own thread
## (LiveStream + MusicEngine); the sea is real recorded waves (SeaSounds). This
## node tells them what's going on in the game, once a frame:
##   * the band gains a player as the sea gets cleaner (MusicDef.join_percent)
##   * menus open: the music dips and sounds muffled, the sea gets quieter
##   * a milestone show: a fanfare plays and the band drops back under it
##   * night: the band changes to a calm tune and the sea is calmer
##   * 100%: the band swells, then plays the dance tune on the dancers' beat
##   * the sea: water along the hull as the boat speeds up, a breeze in the gusts

const MUSIC_PATH: String = "res://data/audio/music.tres"
## The cutoff (Hz) the music's muffle filter opens back up to.
const OPEN_CUTOFF: float = 20000.0

var music: MusicDef
var world: World
var band: MusicEngine
var sea: SeaSounds
var music_stream: LiveStream

var _mix := PackedFloat32Array()
var _show_left: float = 0.0
var _was_dancing: bool = false
## F3 sound test: play as if this % clean (-1 = the real %).
var _preview: float = -1.0
var _preview_dance: bool = false
## The credits: the whole band plays, loud and clear, whatever the % is.
var full_band: bool = false


func setup(the_world: World) -> void:
	world = the_world
	music = load(MUSIC_PATH) as MusicDef
	var a: AudioDef = AudioBus.def
	_mix.resize(MusicEngine.PLAYERS)
	EventBus.milestone_show.connect(_on_milestone_show)
	# No speakers on a server or a test run: don't spend two threads on it.
	if DisplayServer.get_name() == "headless" or music == null:
		return
	band = MusicEngine.new(music, a.stream_mix_rate)
	music_stream = LiveStream.new()
	music_stream.name = "Music"
	add_child(music_stream)
	music_stream.start(AudioBus.MUSIC, a.stream_mix_rate, a.stream_buffer, band.prepare, band.fill)
	sea = SeaSounds.new(a)
	sea.start_loops(AudioBus)


## AudioBus outlives each voyage: give the sea's loops back.
func _exit_tree() -> void:
	if sea != null:
		sea.stop_loops(AudioBus)


func _process(delta: float) -> void:
	if band == null:
		return
	var a: AudioDef = AudioBus.def
	var pct: float = GameState.percent_cleaned if _preview < 0.0 else _preview
	if full_band:
		pct = 100.0
	var night: float = world.day_cycle.night_amount() if world.day_cycle != null else 0.0
	var in_menu: bool = get_tree().paused or GameState.state == GameState.State.SHOP \
			or GameState.state == GameState.State.SKILL_TREE or GameState.state == GameState.State.SETTINGS
	in_menu = in_menu and not full_band
	_show_left = maxf(_show_left - delta, 0.0)
	# Who's playing.
	_mix[MusicEngine.Player.SQUEEZE] = 1.0
	_mix[MusicEngine.Player.BASS] = 1.0
	for k: int in music.join_percent.size():
		var on: float = 1.0 if pct >= music.join_percent[k] else 0.0
		_mix[MusicEngine.Player.MELODY + k] = on
	_mix[MusicEngine.Player.DRUMS] *= lerpf(1.0, music.night_drums, night)
	# How loud.
	var gain: float = 1.0
	if pct >= 100.0:
		gain += music.win_swell
	if _show_left > 0.0:
		gain *= music.show_level
	if in_menu:
		gain *= music.menu_level
	band.set_mix(_mix, gain, night > music.night_from)
	AudioBus.set_music_muffle(music.menu_cutoff if in_menu else OPEN_CUTOFF)
	# The win dance: start the dance tune so its first beat lands with the
	# dancers' (minus the sound already queued up for the speakers).
	var dancing: bool = _preview_dance or (world.wildlife != null and world.wildlife.is_dancing())
	if dancing and not _was_dancing:
		band.start_dance(world.wildlife_def.dance_lead_in - music_stream.latency(), world.wildlife_def.dance_bpm)
	elif _was_dancing and not dancing:
		band.end_dance()
	_was_dancing = dancing
	# The sea.
	var boat: Boat = world.get_node(^"Boat") as Boat
	var speed: float = absf(boat.forward_speed()) / maxf(boat.boat_def.max_speed, 0.1)
	var wind: float = world.wind.strength_at(WaveMath.sim_time) if world.wind != null else 1.0
	sea.update(AudioBus, delta, speed, wind, night, a.menu_duck if in_menu else 1.0)


## Fanfare! (The last milestone, 100%, gets the longer win jingle.)
func _on_milestone_show(index: int, started: bool) -> void:
	if not started:
		return
	var last: bool = world.milestones_def != null and index >= world.milestones_def.milestones.size() - 1
	AudioBus.play(&"win_jingle" if last else &"fanfare")
	_show_left = world.milestones_def.banner_seconds if world.milestones_def != null else 3.0


## F3 sound test: the band as if `pct`% clean (-1 = back to the real %,
## -2 = the win dance tune).
func preview(pct: float) -> void:
	_preview_dance = pct <= -2.0
	_preview = pct if pct >= 0.0 else -1.0


## F3: on to the next tune in the song book.
func next_song() -> void:
	if band != null:
		band.play_song(band.song_index + 1)


## The name of the tune that's playing ("" = none).
func song_title() -> String:
	return music.songs[band.song_index].title if band != null else ""


## How much of a CPU core the music thread uses (0..1), for F1.
func thread_load() -> float:
	if band == null:
		return 0.0
	return music_stream.load_share
