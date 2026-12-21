class_name SoundBank
extends RefCounted
## Builds every sound effect from res://data/audio/sound_bank.tres (Phase 7).
##
## `start()` hands one sound to each free CPU core (Godot's WorkerThreadPool)
## and returns at once; `poll()` (called every frame) says when they're all
## done. Sounds asked for before then just don't play. Tests and tools that
## can't wait use `build_now()`.

var def: SoundBankDef
## Finished sounds by id.
var streams: Dictionary[StringName, AudioStreamWAV] = {}
## How long the build took (ms), for the F1 overlay and the boot log.
var build_ms: float = 0.0

var _made: Array[AudioStreamWAV] = []
## Which sound each worker job makes (longest first).
var _order: Array[int] = []
var _lock := Mutex.new()
var _task: int = -1
var _started_usec: int = 0


func _init(bank: SoundBankDef) -> void:
	def = bank


## Starts rendering every sound on worker threads (the longest first, so the
## whole bank is done sooner).
func start() -> void:
	if _task >= 0 or def == null:
		return
	_made.clear()
	_made.resize(def.sounds.size())
	_order.clear()
	for i: int in def.sounds.size():
		_order.append(i)
	_order.sort_custom(func(a: int, b: int) -> bool: return _work(def.sounds[a]) > _work(def.sounds[b]))
	_started_usec = Time.get_ticks_usec()
	_task = WorkerThreadPool.add_group_task(_render_nth, def.sounds.size(), -1, false, "SoundBank")


## Blocks until a started build is done (quitting mid-build).
func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


## True once every sound is ready (call once a frame until it says so).
func poll() -> bool:
	if _task < 0:
		return not streams.is_empty() or def == null or def.sounds.is_empty()
	if not WorkerThreadPool.is_group_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	_collect()
	return true


## Renders everything right here and now (tests, tools, headless runs).
func build_now() -> void:
	_started_usec = Time.get_ticks_usec()
	_made.clear()
	_made.resize(def.sounds.size())
	for i: int in def.sounds.size():
		_render_one(i)
	_collect()


func is_ready() -> bool:
	return _task < 0 and not streams.is_empty()


## Roughly how much work a sound is (its length times its layers).
static func _work(s: SoundDef) -> float:
	return s.length() * float(s.layers.size())


func _render_nth(n: int) -> void:
	_render_one(_order[n])


## Runs on a worker thread: one sound, start to finish.
func _render_one(index: int) -> void:
	var s: SoundDef = def.sounds[index]
	var pcm: PackedFloat32Array = Synth.render(s, def.mix_rate, def.peak, index + 1)
	var wav: AudioStreamWAV = Synth.to_stream(pcm, def.mix_rate, s.loop)
	_lock.lock()
	_made[index] = wav
	_lock.unlock()


func _collect() -> void:
	streams.clear()
	for i: int in def.sounds.size():
		if _made[i] != null:
			streams[def.sounds[i].id] = _made[i]
	_made.clear()
	build_ms = float(Time.get_ticks_usec() - _started_usec) / 1000.0
