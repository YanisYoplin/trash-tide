class_name LiveStream
extends Node
## Plays sound that is made live, a little ahead of time, on its own thread
## (Phase 7): the music (MusicEngine) and the sea (AmbienceEngine).
##
## Godot's AudioStreamGenerator is a "bucket" the speakers drain; this node's
## thread keeps topping it up, a chunk at a time, by calling the engine's
## `fill`. The thread does all the heavy sample-by-sample work, so the game's
## frames never wait for it. (Only this thread pushes into the bucket and
## only the speakers drain it, the one-in / one-out use it is built for.)

## Frames made per top-up (512 at 32 kHz = 16 ms of sound).
const CHUNK: int = 512
## How long the thread naps when the bucket is full (ms).
const NAP_MS: int = 4

var player: AudioStreamPlayer
## Share of one CPU core the thread spends making sound (0..1), for F1.
var load_share: float = 0.0

var _playback: AudioStreamGeneratorPlayback
var _thread: Thread
var _running: bool = false
var _prepare: Callable
var _fill: Callable
var _buf := PackedVector2Array()
var _rate: int = 32000
var _work_usec: int = 0
var _made_frames: int = 0


## Starts streaming into `bus`. `prepare` runs once on the thread first (the
## music makes its instruments there); `fill(buffer)` fills each chunk.
func start(bus: StringName, mix_rate: int, buffer_seconds: float, prepare: Callable, fill: Callable) -> void:
	_rate = mix_rate
	_prepare = prepare
	_fill = fill
	_buf.resize(CHUNK)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = float(mix_rate)
	gen.buffer_length = buffer_seconds
	player = AudioStreamPlayer.new()
	player.stream = gen
	player.bus = bus
	add_child(player)
	player.play()
	_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	_running = true
	_thread = Thread.new()
	_thread.start(_loop)


## Seconds of sound waiting in the bucket (how far behind the speakers are
## from what the engine is making now).
func latency() -> float:
	if _playback == null:
		return 0.0
	var gen := player.stream as AudioStreamGenerator
	var queued: int = int(gen.buffer_length * float(_rate)) - _playback.get_frames_available()
	return maxf(float(queued) / float(_rate), 0.0)


func _loop() -> void:
	if _prepare.is_valid():
		_prepare.call()
	while _running:
		if _playback.get_frames_available() < CHUNK:
			OS.delay_msec(NAP_MS)
			continue
		var t0: int = Time.get_ticks_usec()
		_fill.call(_buf)
		_playback.push_buffer(_buf)
		_work_usec += Time.get_ticks_usec() - t0
		_made_frames += CHUNK
		if _made_frames >= _rate:
			load_share = float(_work_usec) / 1000000.0 * float(_rate) / float(_made_frames)
			_work_usec = 0
			_made_frames = 0


func _exit_tree() -> void:
	stop()


func stop() -> void:
	if _thread != null:
		_running = false
		_thread.wait_to_finish()
		_thread = null
