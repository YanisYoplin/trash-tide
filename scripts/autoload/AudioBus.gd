extends Node
## AudioBus: owns the audio mixer buses (Master / Music / SFX / Ambient) and
## keeps their volumes in sync with Settings.
##
## Phase 7 adds the procedural sound-effect bank, ocean/wind ambience and the
## adaptive sea-shanty music on top of this.

const MUSIC: StringName = &"Music"
const SFX: StringName = &"SFX"
const AMBIENT: StringName = &"Ambient"
const BUS_NAMES: Array[StringName] = [MUSIC, SFX, AMBIENT]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	apply_volumes()
	EventBus.settings_changed.connect(_on_settings_changed)


func _ensure_buses() -> void:
	for bus_name: StringName in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")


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


func _on_settings_changed(section: StringName, _key: StringName) -> void:
	if section == &"audio":
		apply_volumes()
