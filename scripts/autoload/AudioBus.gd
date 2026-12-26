extends Node
## AudioBus: the mixer buses (Master / Music / SFX / Ambient, volumes from
## Settings) and every sound effect the game plays.
##
## The sounds are files in res://audio/sfx/, listed with their settings in
## res://data/audio/sound_bank.tres (SoundBank gets them ready). Then:
##   play(id)               a flat sound (menus, coins, the "plip")
##   play_step(id, step)    one note of a sound that climbs (SoundDef.climbs):
##                          0 = the lowest, and past the top it wanders
##   play_at(id, position)  a sound at a spot in the world (louder up close,
##                          left/right from where it is)
##   play_soon(delay, id)   any of these a moment from now (runs of pops,
##                          "crunch... ding!")
##   make_loop(id, node)    a looping sound (the vacuum, a Recycler's hum);
##                          set_loop(handle, level) fades it in and out
## Each SoundDef says how many copies may overlap, how soon it may repeat and
## how much its pitch wobbles, so a hundred grabs at once never turn into noise.
## Sounds with several takes never play the same one twice in a row.
##
## The music lives in MusicDirector and the sea in SeaSounds (World nodes).

const MUSIC: StringName = &"Music"
const SFX: StringName = &"SFX"
const AMBIENT: StringName = &"Ambient"
const BUS_NAMES: Array[StringName] = [MUSIC, SFX, AMBIENT]
const AUDIO_PATH: String = "res://data/audio/audio.tres"
const BANK_PATH: String = "res://data/audio/sound_bank.tres"
## The underwater muffle's cutoff (Hz) when it opens back up.
const MUFFLE_OPEN_HZ: float = 12000.0
## Loops quieter than this share of full volume are stopped.
const LOOP_OFF: float = 0.001
## A sound with crowd_db gets quieter up to this many repeats...
const CROWD_MAX: float = 4.0
## ...and forgets this many of them per second.
const CROWD_FORGET: float = 4.0
## A climbing sound past its top note wanders between this many top notes.
const TOP_NOTES: int = 5
## Most sounds that can be waiting in play_soon at once.
const MAX_WAITING: int = 64

## Fired once every sound effect is ready.
signal bank_ready

var def: AudioDef
var bank: SoundBank
## How many times each sound has started (dev runs print it; the F1 overlay
## shows the total).
var played: Dictionary[StringName, int] = {}
## Loudness each loop is aiming for (0..1) etc., by handle.
var _loops: Dictionary[int, Loop] = {}
var _next_handle: int = 1
var _defs: Dictionary[StringName, SoundDef] = {}
## When each sound last started (ms), for SoundDef.min_gap.
var _last_play: Dictionary[StringName, int] = {}
## Which take of each sound played last, and how crowded it is (crowd_db).
var _last_take: Dictionary[StringName, int] = {}
var _crowd: Dictionary[StringName, float] = {}
## Sounds waiting for their moment (play_soon). Reused, never thrown away.
var _waiting: Array[Later] = []
## Flat sounds: one player mixing many voices ("polyphonic").
var _flat_player: AudioStreamPlayer
var _flat: AudioStreamPlaybackPolyphonic
## The same for the sea's waves (SoundDef.ambient): a player of their own, so
## the "Sea and wind" volume moves them.
var _sea_player: AudioStreamPlayer
var _sea_flat: AudioStreamPlaybackPolyphonic
## Voice ids of each flat sound that may still be playing, oldest first.
var _flat_voices: Dictionary[StringName, Array] = {}
## 3D sounds: a pool of players. They pause with the game.
var _world_root: Node
var _players_3d: Array[AudioStreamPlayer3D] = []
var _ids_3d: Array[StringName] = []
var _started_3d: PackedInt64Array = PackedInt64Array()
var _listener: AudioListener3D
var _focus: Vector3 = Vector3.ZERO
var _has_focus: bool = false
var _underwater_left: float = 0.0
var _muffle: AudioEffectLowPassFilter
var _muffle_on: bool = false
## The music's own muffle (menus) and where its cutoff is heading.
var _music_lp: AudioEffectLowPassFilter
var _music_cutoff: float = MUFFLE_OPEN_HZ
var _music_cutoff_goal: float = MUFFLE_OPEN_HZ
var _rng := RandomNumberGenerator.new()


## A looping sound: its player and where its loudness is heading.
class Loop:
	var id: StringName
	var player: Node # AudioStreamPlayer or AudioStreamPlayer3D
	var level: float = 0.0
	var target: float = 0.0
	var pitch: float = 1.0
	var base_db: float = 0.0


## A sound that plays a moment from now. `left` < 0 = this slot is free.
class Later:
	var id: StringName
	var left: float = -1.0
	var step: int = -1
	var semitones: float = 0.0
	var volume_db: float = 0.0
	var placed: bool = false
	var at: Vector3 = Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in MAX_WAITING:
		_waiting.append(Later.new())
	_ensure_buses()
	apply_volumes()
	EventBus.settings_changed.connect(_on_settings_changed)
	def = load(AUDIO_PATH) as AudioDef
	if def == null:
		def = AudioDef.new()
	_rng.randomize()
	var bank_def := load(BANK_PATH) as SoundBankDef
	if bank_def == null:
		return
	for s: SoundDef in bank_def.sounds:
		_defs[s.id] = s
		_flat_voices[s.id] = []
		_last_play[s.id] = -1000000
		_last_take[s.id] = -1
		_crowd[s.id] = 0.0
		played[s.id] = 0
	_build_players()
	bank = SoundBank.new(bank_def)
	# A server or test run has no speakers: don't spend the CPU.
	if DisplayServer.get_name() != "headless":
		bank.start()


func _exit_tree() -> void:
	# Never quit with sounds still being made on other threads, or playing.
	if bank != null:
		bank.wait()
	if _flat_player != null:
		_flat_player.stop()
		_flat = null
		_sea_player.stop()
		_sea_flat = null
	for p: AudioStreamPlayer3D in _players_3d:
		p.stop()


# ----------------------------------------------------------------------------
# Playing sounds
# ----------------------------------------------------------------------------

## True once the sound effects are ready (before that, play() does nothing).
func is_ready() -> bool:
	return bank != null and bank.is_ready() and _flat != null


## Plays a flat sound. `semitones` shifts the pitch (12 = an octave up);
## `volume_db` adds to the sound's own volume.
func play(id: StringName, semitones: float = 0.0, volume_db: float = 0.0) -> void:
	_play_flat(id, -1, semitones, volume_db)


## Plays note number `step` of a climbing sound (0 = the lowest). Past the top
## it wanders up and down among the highest few, so a long streak stays a tune
## instead of the same shrill note over and over.
func play_step(id: StringName, step: int, volume_db: float = 0.0) -> void:
	_play_flat(id, step, 0.0, volume_db)


## Plays a sound `delay` seconds from now (see play and play_step; step -1 =
## any take). It waits while the game is paused.
func play_soon(delay: float, id: StringName, step: int = -1, volume_db: float = 0.0, semitones: float = 0.0) -> void:
	_wait_with(delay, id, step, volume_db, semitones)


## Like play_soon, at a point in the world.
func play_soon_at(delay: float, id: StringName, at: Vector3, volume_db: float = 0.0, semitones: float = 0.0) -> void:
	var w: Later = _wait_with(delay, id, -1, volume_db, semitones)
	if w != null:
		w.placed = true
		w.at = at


## How many notes a climbing sound has.
func steps_of(id: StringName) -> int:
	@warning_ignore("integer_division")
	return maxi(bank.takes[id].size() / _defs[id].variants, 1) if is_ready() and bank.takes.has(id) else 1


func _play_flat(id: StringName, step: int, semitones: float, volume_db: float) -> void:
	var s: SoundDef = _may_start(id)
	if s == null or _flat == null:
		return
	var mixer: AudioStreamPlaybackPolyphonic = _sea_flat if s.ambient else _flat
	var voices: Array = _flat_voices[id]
	_prune_flat(mixer, voices)
	if voices.size() >= s.max_voices:
		mixer.stop_stream(voices[0])
		voices.remove_at(0)
	var voice: int = mixer.play_stream(_take(id, step), 0.0, s.volume_db + volume_db + _crowd_db(s),
			_pitch(s, semitones))
	if voice != AudioStreamPlaybackPolyphonic.INVALID_ID:
		voices.append(voice)


## Plays a sound at a point in the world. Sounds whose SoundDef isn't
## `positional` play flat.
func play_at(id: StringName, at: Vector3, semitones: float = 0.0, volume_db: float = 0.0) -> void:
	var s: SoundDef = _defs.get(id)
	if s == null or not s.positional:
		play(id, semitones, volume_db)
		return
	s = _may_start(id)
	if s == null:
		return
	var p: AudioStreamPlayer3D = _player_3d_for(id, s.max_voices)
	p.stream = _take(id, -1)
	p.unit_size = s.near_distance
	p.max_distance = s.far_distance
	p.volume_db = s.volume_db + volume_db + _crowd_db(s)
	p.pitch_scale = _pitch(s, semitones)
	p.global_position = at
	p.play()


## Makes a looping sound (silent until set_loop). With a `node` it plays from
## that node in the world (and follows it); without, it plays flat. Returns a
## handle for set_loop / free_loop.
func make_loop(id: StringName, node: Node3D = null) -> int:
	var s: SoundDef = _defs.get(id)
	if s == null:
		return 0
	var loop := Loop.new()
	loop.id = id
	loop.base_db = s.volume_db
	if node != null and s.positional:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = SFX
		p3.unit_size = s.near_distance
		p3.max_distance = s.far_distance
		p3.max_db = def.max_db_3d
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		node.add_child(p3)
		loop.player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.bus = AMBIENT if s.ambient else SFX
		if s.ambient:
			add_child(p2) # the sea goes on while the game is paused
		else:
			_world_root.add_child(p2)
		loop.player = p2
	if is_ready() and bank.takes.has(id):
		loop.player.set(&"stream", bank.takes[id][0])
	var handle: int = _next_handle
	_next_handle += 1
	_loops[handle] = loop
	return handle


## Fades a loop toward `level` (0 = off, 1 = full) and sets its pitch
## (1 = as made, 2 = an octave up).
func set_loop(handle: int, level: float, pitch: float = 1.0) -> void:
	var loop: Loop = _loops.get(handle)
	if loop == null:
		return
	loop.target = clampf(level, 0.0, 1.0)
	loop.pitch = maxf(pitch, 0.05)


func free_loop(handle: int) -> void:
	var loop: Loop = _loops.get(handle)
	if loop == null:
		return
	if is_instance_valid(loop.player):
		loop.player.queue_free()
	_loops.erase(handle)


## The world is being rebuilt (New Game, back to the title): stop its loops.
func free_all_loops() -> void:
	for handle: int in _loops.keys():
		free_loop(handle)
	for w: Later in _waiting:
		w.left = -1.0
	_has_focus = false


## Every sound that has played, most-played first ("plip x12, coin x9...").
func played_summary() -> String:
	var ids: Array[StringName] = []
	for id: StringName in played:
		if played[id] > 0:
			ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return played[a] > played[b])
	var parts: PackedStringArray = []
	for id: StringName in ids:
		parts.append("%s x%d" % [id, played[id]])
	return "%d kinds: %s" % [ids.size(), ", ".join(parts)]


## World tells us where the boat is, so far-away cameras still hear the deck.
func set_listener_focus(at: Vector3) -> void:
	_focus = at
	_has_focus = true


## Muffles the music toward `cutoff` Hz (high = clear). It slides there.
func set_music_muffle(cutoff: float) -> void:
	_music_cutoff_goal = cutoff


## Muffles all sound for a moment (you fell into the sea).
func go_underwater() -> void:
	_underwater_left = def.underwater_time


# ----------------------------------------------------------------------------
# Every frame
# ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if bank != null and _flat == null and bank.poll():
		_on_bank_ready()
	_update_waiting(delta)
	_update_loops(delta)
	_update_listener()
	_update_underwater(delta)
	_update_music_muffle(delta)


## Plays the waiting sounds whose moment has come. (Slow motion doesn't
## stretch them: the shop's bells keep time.)
func _update_waiting(delta: float) -> void:
	if get_tree().paused:
		return
	var step: float = delta / maxf(Engine.time_scale, 0.01)
	for w: Later in _waiting:
		if w.left < 0.0:
			continue
		w.left -= step
		if w.left > 0.0:
			continue
		w.left = -1.0
		if w.placed:
			play_at(w.id, w.at, w.semitones, w.volume_db)
		else:
			_play_flat(w.id, w.step, w.semitones, w.volume_db)


func _wait_with(delay: float, id: StringName, step: int, volume_db: float, semitones: float) -> Later:
	for w: Later in _waiting:
		if w.left < 0.0:
			w.id = id
			w.left = maxf(delay, 0.0)
			w.step = step
			w.semitones = semitones
			w.volume_db = volume_db
			w.placed = false
			return w
	return null


func _update_loops(delta: float) -> void:
	var step: float = def.loop_fade_speed * delta
	for handle: int in _loops:
		var loop: Loop = _loops[handle]
		if not is_instance_valid(loop.player):
			continue
		loop.level = move_toward(loop.level, loop.target, step)
		var playing: bool = loop.player.get(&"playing")
		if loop.level <= LOOP_OFF:
			if playing:
				loop.player.call(&"stop")
			continue
		loop.player.set(&"volume_db", loop.base_db + linear_to_db(loop.level))
		loop.player.set(&"pitch_scale", loop.pitch)
		if not playing and loop.player.get(&"stream") != null and loop.player.is_inside_tree():
			loop.player.call(&"play")
			played[loop.id] += 1


## The "ears" are at the camera, pulled to within listener_max_distance of
## the boat.
func _update_listener() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	if _listener == null:
		_listener = AudioListener3D.new()
		add_child(_listener)
		_listener.make_current()
	var xf: Transform3D = cam.global_transform
	if _has_focus:
		var off: Vector3 = xf.origin - _focus
		xf.origin = _focus + off.limit_length(def.listener_max_distance)
	_listener.global_transform = xf


func _update_music_muffle(delta: float) -> void:
	if _music_lp == null or is_equal_approx(_music_cutoff, _music_cutoff_goal):
		return
	# Slide in octaves (it sounds even that way), about 4 octaves a second.
	var octaves: float = log(_music_cutoff_goal / _music_cutoff) / log(2.0)
	var move: float = clampf(octaves, -4.0 * delta, 4.0 * delta)
	_music_cutoff = _music_cutoff_goal if absf(octaves) < 0.01 else _music_cutoff * pow(2.0, move)
	_music_lp.cutoff_hz = _music_cutoff
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(MUSIC), 0, _music_cutoff < MUFFLE_OPEN_HZ * 0.99)


func _update_underwater(delta: float) -> void:
	if _muffle == null:
		return
	var on: bool = _underwater_left > 0.0
	if on != _muffle_on:
		_muffle_on = on
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Master"), 0, on)
	if on:
		_underwater_left -= delta
		# Muffled at first, opening up again over the last half.
		var u: float = clampf(_underwater_left / maxf(def.underwater_time * 0.5, 0.01), 0.0, 1.0)
		_muffle.cutoff_hz = lerpf(MUFFLE_OPEN_HZ, def.underwater_cutoff, u)


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## The sound's def if it may start now (it exists, is made, and hasn't
## played too recently), else null.
func _may_start(id: StringName) -> SoundDef:
	if not is_ready():
		return null
	var s: SoundDef = _defs.get(id)
	if s == null or not bank.takes.has(id):
		return null
	var now: int = Time.get_ticks_msec()
	var since: float = float(now - _last_play[id]) / 1000.0
	if since < s.min_gap:
		return null
	_crowd[id] = maxf(_crowd[id] - since * CROWD_FORGET, 0.0)
	_last_play[id] = now
	played[id] += 1
	return s


## The recording to play: note `step` of a climbing sound (any version of it
## but the last one), else any take but the last one.
func _take(id: StringName, step: int) -> AudioStreamWAV:
	var list: Array = bank.takes[id]
	var pick: int = 0
	var s: SoundDef = _defs[id]
	if step >= 0 and s.climbs:
		pick = climb(step, steps_of(id))
		if s.variants > 1:
			pick += other_variant(_last_take[id], steps_of(id), s.variants, _rng.randi()) * steps_of(id)
	elif list.size() > 1:
		pick = _rng.randi() % (list.size() - 1)
		if pick >= _last_take[id]:
			pick += 1 # skip the one that just played
	_last_take[id] = pick
	return list[pick]


## Which of `notes` notes to play for step number `step`: straight up to the
## top, then back and forth between the highest TOP_NOTES.
static func climb(step: int, notes: int) -> int:
	if step < notes:
		return maxi(step, 0)
	var span: int = mini(TOP_NOTES, notes) - 1
	if span <= 0:
		return notes - 1
	return notes - 1 - absi(posmod(step - (notes - 1) + span, span * 2) - span)


## Which version of a note to play (0 .. variants - 1), never the version that
## played last. `last` = the last clip played (-1 = none yet), `notes` = how
## many notes the sound has, `dice` = any random number.
static func other_variant(last: int, notes: int, variants: int, dice: int) -> int:
	if last < 0:
		return posmod(dice, variants)
	@warning_ignore("integer_division")
	var before: int = last / notes
	var pick: int = posmod(dice, variants - 1)
	return pick + 1 if pick >= before else pick


## How much quieter this repeat is (SoundDef.crowd_db); counts it too.
func _crowd_db(s: SoundDef) -> float:
	var crowd: float = _crowd[s.id]
	_crowd[s.id] = minf(crowd + 1.0, CROWD_MAX)
	return -s.crowd_db * crowd


func _pitch(s: SoundDef, semitones: float) -> float:
	var wobble: float = _rng.randf_range(-s.pitch_random, s.pitch_random) * 0.5
	return pow(2.0, (semitones + wobble) / 12.0)


## Drops voices that have finished from the front of the list.
func _prune_flat(mixer: AudioStreamPlaybackPolyphonic, voices: Array) -> void:
	var i: int = 0
	while i < voices.size():
		if mixer.is_stream_playing(voices[i]):
			i += 1
		else:
			voices.remove_at(i)


## A free 3D player for `id`: replaces the oldest copy of the same sound if it
## already has max_voices playing, else takes an idle player, else the oldest.
func _player_3d_for(id: StringName, max_voices: int) -> AudioStreamPlayer3D:
	var same: int = 0
	var oldest_same: int = -1
	var idle: int = -1
	var oldest: int = 0
	for i: int in _players_3d.size():
		var p: AudioStreamPlayer3D = _players_3d[i]
		if not p.playing:
			if idle < 0:
				idle = i
			continue
		if _ids_3d[i] == id:
			same += 1
			if oldest_same < 0 or _started_3d[i] < _started_3d[oldest_same]:
				oldest_same = i
		if _started_3d[i] < _started_3d[oldest]:
			oldest = i
	var pick: int = oldest_same if same >= max_voices else (idle if idle >= 0 else oldest)
	_players_3d[pick].stop()
	_ids_3d[pick] = id
	_started_3d[pick] = Time.get_ticks_msec()
	return _players_3d[pick]


## The sound effects' own squeeze: crackles stay clear next to booms, and a
## busy ship glues together instead of piling up.
func _add_squeeze() -> void:
	var sfx: int = AudioServer.get_bus_index(SFX)
	if AudioServer.get_bus_effect_count(sfx) > 0:
		return
	var squeeze := AudioEffectCompressor.new()
	squeeze.threshold = def.squeeze_from_db
	squeeze.ratio = def.squeeze_ratio
	squeeze.gain = def.squeeze_gain_db
	squeeze.attack_us = 6000.0 # lets the first click of each hit through
	squeeze.release_ms = 110.0
	AudioServer.add_bus_effect(sfx, squeeze)


func _build_players() -> void:
	_add_squeeze()
	# Flat sounds go through one player that can mix many voices at once. It
	# runs while the game is paused (menu clicks).
	_flat_player = _poly_player(def.voices_2d, SFX)
	_sea_player = _poly_player(def.voices_sea, AMBIENT)
	# World sounds and loops pause with the game.
	_world_root = Node.new()
	_world_root.name = "WorldSounds"
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_root)
	_started_3d.resize(def.voices_3d)
	for i: int in def.voices_3d:
		var p := AudioStreamPlayer3D.new()
		p.bus = SFX
		p.max_db = def.max_db_3d
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		_world_root.add_child(p)
		_players_3d.append(p)
		_ids_3d.append(&"")


func _poly_player(voices: int, bus: StringName) -> AudioStreamPlayer:
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = voices
	var player := AudioStreamPlayer.new()
	player.stream = poly
	player.bus = bus
	add_child(player)
	return player


func _on_bank_ready() -> void:
	_sea_player.play()
	_sea_flat = _sea_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	_flat_player.play()
	_flat = _flat_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	for handle: int in _loops:
		var loop: Loop = _loops[handle]
		if is_instance_valid(loop.player) and bank.takes.has(loop.id):
			loop.player.set(&"stream", bank.takes[loop.id][0])
	print("AudioBus: %d sound effects (%d recordings) ready in %.0f ms" % [bank.takes.size(), bank.take_count(), bank.build_ms])
	bank_ready.emit()


# ----------------------------------------------------------------------------
# Buses and volumes
# ----------------------------------------------------------------------------

func _ensure_buses() -> void:
	for bus_name: StringName in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")
	# The underwater muffle (off until you fall in) and a limiter so many loud
	# sounds at once never crackle.
	var master: int = AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var muffle := AudioEffectLowPassFilter.new()
		muffle.cutoff_hz = MUFFLE_OPEN_HZ
		AudioServer.add_bus_effect(master, muffle)
		AudioServer.set_bus_effect_enabled(master, 0, false)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		AudioServer.add_bus_effect(master, limiter)
	_muffle = AudioServer.get_bus_effect(master, 0) as AudioEffectLowPassFilter
	# The music: a muffle for menus (off until needed) and a touch of room.
	var music: int = AudioServer.get_bus_index(MUSIC)
	if AudioServer.get_bus_effect_count(music) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = MUFFLE_OPEN_HZ
		AudioServer.add_bus_effect(music, lp)
		AudioServer.set_bus_effect_enabled(music, 0, false)
		var room := AudioEffectReverb.new()
		room.room_size = 0.4
		room.damping = 0.6
		room.wet = 0.12
		room.spread = 0.8
		AudioServer.add_bus_effect(music, room)
	_music_lp = AudioServer.get_bus_effect(music, 0) as AudioEffectLowPassFilter


func apply_volumes() -> void:
	_set_bus_volume(&"Master", Settings.volume_master)
	_set_bus_volume(MUSIC, Settings.volume_music)
	_set_bus_volume(SFX, Settings.volume_sfx)
	_set_bus_volume(AMBIENT, Settings.volume_ambient)


func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"audio":
		apply_volumes()
		# A little sample of the new loudness.
		if key == &"volume_sfx" or key == &"volume_master":
			play(&"coin")


## Quiet while another window is in front (Settings: mute in background).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Settings.mute_in_background:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		apply_volumes()
