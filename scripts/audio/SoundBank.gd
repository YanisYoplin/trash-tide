class_name SoundBank
extends RefCounted
## Every sound effect, ready to play (res://data/audio/sound_bank.tres).
##
## Most sounds are finished files (SoundDef.clips) and are ready at once. A
## sound that only has a synthesizer recipe is rendered when the game starts:
## `start()` hands one to each free CPU core (Godot's WorkerThreadPool) and
## returns right away; `poll()` (called every frame) says when all are done.
## Sounds asked for before then just don't play. Tests and tools that can't
## wait use `build_now()`.

## Samples of a loop's start copied after its end.
const LOOP_PAD: int = 64

var def: SoundBankDef
## Every take of each sound, by id.
var takes: Dictionary[StringName, Array] = {}
## How long getting them ready took (ms), for the F1 overlay and the boot log.
var build_ms: float = 0.0

## Which sounds have to be rendered, and the results.
var _to_make: Array[SoundDef] = []
var _made: Array[AudioStreamWAV] = []
var _lock := Mutex.new()
var _task: int = -1
var _started_usec: int = 0
var _done: bool = false


func _init(bank: SoundBankDef) -> void:
	def = bank


## Collects the files and starts rendering the rest on worker threads.
func start() -> void:
	if _task >= 0 or _done:
		return
	_prepare()
	if _to_make.is_empty():
		_collect()
		return
	_task = WorkerThreadPool.add_group_task(_render_one, _to_make.size(), -1, false, "SoundBank")


## Blocks until a started build is done (quitting mid-build).
func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


## True once every sound is ready (call once a frame until it says so).
func poll() -> bool:
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
		_collect()
	return _done


## Gets everything ready right here and now (tests, tools).
func build_now() -> void:
	_prepare()
	for i: int in _to_make.size():
		_render_one(i)
	_collect()


func is_ready() -> bool:
	return _done


## How many sound files / rendered sounds there are.
func take_count() -> int:
	var n: int = 0
	for id: StringName in takes:
		n += takes[id].size()
	return n


func _prepare() -> void:
	_started_usec = Time.get_ticks_usec()
	takes.clear()
	_to_make.clear()
	for s: SoundDef in def.sounds:
		var clips: Array[AudioStreamWAV] = []
		for c: AudioStreamWAV in s.clips:
			if c != null:
				clips.append(c)
				if s.loop:
					_set_looping(c)
		if clips.is_empty() and not s.layers.is_empty():
			_to_make.append(s)
		elif not clips.is_empty():
			takes[s.id] = clips
	_made.clear()
	_made.resize(_to_make.size())


## A loop file plays from its very end straight back to its start. Godot peeks
## a few samples past the end while it blends, so a copy of the start goes
## there (without it, every round has a tiny tick).
static func _set_looping(c: AudioStreamWAV) -> void:
	if c.loop_mode == AudioStreamWAV.LOOP_FORWARD:
		return # done before
	c.loop_mode = AudioStreamWAV.LOOP_FORWARD
	c.loop_begin = 0
	c.loop_end = int(round(c.get_length() * float(c.mix_rate)))
	if c.format == AudioStreamWAV.FORMAT_16_BITS:
		var frame: int = 4 if c.stereo else 2 # bytes per sample
		c.data = c.data + c.data.slice(0, LOOP_PAD * frame)


## Runs on a worker thread: one synthesized sound, start to finish.
func _render_one(index: int) -> void:
	var s: SoundDef = _to_make[index]
	var pcm: PackedFloat32Array = Synth.render(s, def.mix_rate, def.peak, index + 1)
	var wav: AudioStreamWAV = Synth.to_stream(pcm, def.mix_rate, s.loop)
	_lock.lock()
	_made[index] = wav
	_lock.unlock()


func _collect() -> void:
	for i: int in _to_make.size():
		if _made[i] != null:
			takes[_to_make[i].id] = [_made[i]]
	_made.clear()
	_done = true
	build_ms = float(Time.get_ticks_usec() - _started_usec) / 1000.0
