class_name SeaSounds
extends RefCounted
## The calm sea around the boat, made of real recordings:
##   sea_wave   one wave rolling in and running out again, from one ear to the
##              other. One starts every few seconds; after a handful comes a
##              longer lull, like the sets of waves on a real sea.
##   sea_bed    the wide, quiet sea far away (always there, very soft)
##   sea_wash   water slipping along the hull, rising with the boat's speed
##   sea_wind   a light breeze, only heard in the stronger gusts
## MusicDirector calls `update` every frame and AudioBus plays the sounds. The
## numbers are in AudioDef ("Ambience: the sea").

var def: AudioDef
## Waves started so far.
var waves: int = 0

var _rng := RandomNumberGenerator.new()
var _wait: float = 0.6
var _bed: int = 0
var _wash: int = 0
var _wind: int = 0


func _init(audio_def: AudioDef, seed_value: int = -1) -> void:
	def = audio_def
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## Starts the quiet loops (they're silent until `update` turns them up).
## `bus` is the AudioBus autoload.
func start_loops(bus: Node) -> void:
	_bed = bus.call(&"make_loop", &"sea_bed")
	_wash = bus.call(&"make_loop", &"sea_wash")
	_wind = bus.call(&"make_loop", &"sea_wind")


func stop_loops(bus: Node) -> void:
	for handle: int in [_bed, _wash, _wind]:
		bus.call(&"free_loop", handle)


## Once a frame. `speed` = share of the boat's top speed (0..1), `wind` = the
## wind's strength (1 = a breeze), `night` = how dark it is (0 day .. 1 night),
## `gain` = overall loudness (0..1; lower while a menu is open).
func update(bus: Node, delta: float, speed: float, wind: float, night: float, gain: float) -> void:
	var loud: float = gain * lerpf(1.0, def.night_level, night)
	bus.call(&"set_loop", _bed, loud)
	bus.call(&"set_loop", _wash, loud * wash_level(speed))
	bus.call(&"set_loop", _wind, loud * wind_level(wind))
	if next_wave(delta, night) and loud > 0.01:
		var softer: float = def.wave_sailing_db * clampf(speed, 0.0, 1.0) - _rng.randf() * def.wave_db_random
		bus.call(&"play", &"sea_wave", 0.0, linear_to_db(loud) + softer)


## Counts down to the next wave; true when one starts now.
func next_wave(delta: float, night: float) -> bool:
	_wait -= delta
	if _wait > 0.0:
		return false
	waves += 1
	_wait = _rng.randf_range(def.wave_gap_min, def.wave_gap_max)
	if waves % maxi(def.wave_set_size, 1) == 0:
		_wait += def.wave_lull # the sea takes a breath
	_wait *= lerpf(1.0, def.wave_night_slower, night)
	return true


## How loud the water along the hull is at this share of top speed: silent
## when you drift, and it eases in so setting off never sounds like a tap.
func wash_level(speed: float) -> float:
	return smoothstep(def.wash_from_speed, 1.0, clampf(speed, 0.0, 1.0))


## How loud the breeze is for this much wind.
func wind_level(wind: float) -> float:
	return smoothstep(def.wind_from, def.wind_full, wind)
