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
## You pressed V: true = now in first person, false = the camera behind the boat.
@warning_ignore("unused_signal")
signal view_toggled(first_person: bool)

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
## The hold's contents changed (pieces held, room in total).
@warning_ignore("unused_signal")
signal hold_changed(held: int, capacity: int)
## A grab or deposit was refused: reason is &"hold_full", &"too_far", &"hold_empty"
## or &"look_at_recycler" (E pressed while not looking at the Recycler).
@warning_ignore("unused_signal")
signal action_refused(reason: StringName, world_position: Vector3)
## The recycler finished one piece and paid out (coins pop out of its chute).
@warning_ignore("unused_signal")
signal piece_recycled(type_index: int, coins: float, world_position: Vector3)
## Someone grabbed a jackpot piece (the golden duck)!
@warning_ignore("unused_signal")
signal jackpot_found(type_index: int, world_position: Vector3)
## What the first-person crosshair is over: &"none", &"grab", &"full", &"drop", &"recycler".
@warning_ignore("unused_signal")
signal aim_changed(kind: StringName)
## The mouse started (true) or stopped (false) steering the first-person view.
@warning_ignore("unused_signal")
signal look_captured(captured: bool)

# --- Stream (Phase 8) -----------------------------------------------------------
@warning_ignore("unused_signal")
signal stream_event(event: Dictionary)
@warning_ignore("unused_signal")
signal stream_connection_changed(adapter: StringName, connected: bool)
