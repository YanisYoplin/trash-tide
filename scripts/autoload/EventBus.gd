extends Node
## EventBus: the game's "radio station".
##
## Systems never grab each other directly. Instead one system emits a signal
## here (e.g. EventBus.trash_collected.emit(...)) and any other system that
## cares connects to it. This keeps every system independent and easy to swap.
##
## Signals are declared here even if a later phase is the first to use them,
## so the whole game shares one vocabulary. (The warning_ignore lines just tell
## Godot "yes, these are emitted from other scripts".)

# --- App / settings -----------------------------------------------------------
@warning_ignore("unused_signal")
signal settings_changed(section: StringName, key: StringName)
@warning_ignore("unused_signal")
signal quality_preset_changed(preset: QualityPreset)
@warning_ignore("unused_signal")
signal game_state_changed(previous: int, current: int)
@warning_ignore("unused_signal")
signal toast_requested(text: String, kind: StringName)

# --- World --------------------------------------------------------------------
@warning_ignore("unused_signal")
signal boat_changed(boat: BoatDef)
@warning_ignore("unused_signal")
signal boat_bumped(world_position: Vector3, strength: float)

# --- Trash & economy (Phase 1+) -------------------------------------------------
@warning_ignore("unused_signal")
signal trash_collected(cell: Vector2i, type_index: int, count: int)
@warning_ignore("unused_signal")
signal trash_deposited(count: int, coins: float)
@warning_ignore("unused_signal")
signal coins_changed(total: float, delta: float)
@warning_ignore("unused_signal")
signal eco_points_changed(total: int, delta: int)
@warning_ignore("unused_signal")
signal milestone_reached(index: int, percent: float)

# --- Stream (Phase 8) -----------------------------------------------------------
@warning_ignore("unused_signal")
signal stream_event(event: Dictionary)
@warning_ignore("unused_signal")
signal stream_connection_changed(adapter: StringName, connected: bool)
