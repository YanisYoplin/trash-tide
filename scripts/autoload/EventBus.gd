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
## The game was saved (Phase 9). False = it couldn't be written.
@warning_ignore("unused_signal")
signal game_saved(ok: bool)
## A key was rebound, or you switched between keyboard and controller: texts
## that name a key should be rewritten.
@warning_ignore("unused_signal")
signal controls_changed

# --- World --------------------------------------------------------------------
@warning_ignore("unused_signal")
signal boat_changed(boat: BoatDef)
@warning_ignore("unused_signal")
signal boat_bumped(world_position: Vector3, strength: float)
## The hull shoved `pieces` of trash aside near `world_position` (Phase 5.5).
@warning_ignore("unused_signal")
signal boat_ploughed(world_position: Vector3, pieces: int)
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
## or &"look_at_recycler" (deposit pressed out of reach of the Recycler).
@warning_ignore("unused_signal")
signal action_refused(reason: StringName, world_position: Vector3)
## The recycler finished one piece and paid out (coins pop out of its chute).
@warning_ignore("unused_signal")
signal piece_recycled(type_index: int, coins: float, world_position: Vector3, combo: float)
## Someone grabbed a jackpot piece (the golden duck)!
@warning_ignore("unused_signal")
signal jackpot_found(type_index: int, world_position: Vector3)
## What the first-person crosshair is over: &"none", &"grab", &"full", &"drop", &"recycler".
@warning_ignore("unused_signal")
signal aim_changed(kind: StringName)
## The mouse started (true) or stopped (false) steering the first-person view.
@warning_ignore("unused_signal")
signal look_captured(captured: bool)

# --- Shop, tools and combos (Phase 3) -------------------------------------------
## You bought `levels` levels of an upgrade for `cost` coins.
@warning_ignore("unused_signal")
signal upgrade_purchased(upgrade: UpgradeDef, levels: int, cost: float)
## The tool in your hands changed (hotbar slot `slot`).
@warning_ignore("unused_signal")
signal tool_changed(tool: ToolDef, slot: int)
## The hotbar changed (a new tool, a new boat with more slots, a swap).
@warning_ignore("unused_signal")
signal hotbar_changed()
## The combo multiplier went up (x1.0 .. x3.0).
@warning_ignore("unused_signal")
signal combo_changed(multiplier: float)
## The combo ran out; `best` is the multiplier it reached.
@warning_ignore("unused_signal")
signal combo_ended(best: float)
## This much of a Recycler payment came from the combo. Already in the purse!
@warning_ignore("unused_signal")
signal combo_bonus_paid(coins: float)
## The shop opened (true) or closed (false).
@warning_ignore("unused_signal")
signal shop_toggled(open: bool)

# --- Skill tree, milestones, perks (Phase 4) ------------------------------------
## A sea-chart stop was bought.
@warning_ignore("unused_signal")
signal skill_purchased(node: SkillNodeDef)
## Skill effects changed (bought, granted, reset): re-read your stats.
@warning_ignore("unused_signal")
signal skills_changed()
@warning_ignore("unused_signal")
signal skill_tree_toggled(open: bool)
## A skill trick fired (&"crit", &"whirlpool", &"grinder", &"bonus_coins",
## &"nitro", &"ram", &"lucky_duck"...) at this spot. Popups and the
## deckhand react to it.
@warning_ignore("unused_signal")
signal perk_triggered(perk: StringName, world_position: Vector3)
## The milestone banner is up (true) or gone (false).
@warning_ignore("unused_signal")
signal milestone_show(index: int, started: bool)
## A new boat is on its way: the "NEW BOAT!" show starts (and ends).
@warning_ignore("unused_signal")
signal new_boat_show(boat: BoatDef, started: bool)

# --- Late game (Phase 5) --------------------------------------------------------
## A new Recycler model was bought (it swaps in on deck).
@warning_ignore("unused_signal")
signal recycler_changed(recycler: RecyclerDef)
## A big tool (drones, booms, whirlpool, laser) took `pieces` pieces near
## this spot. (Single grabs use trash_collected instead.)
@warning_ignore("unused_signal")
signal bulk_collected(world_position: Vector3, pieces: int, source: StringName)
## The Recycler paid for a lot of pieces at once (one popup, one coin shower).
@warning_ignore("unused_signal")
signal bulk_recycled(pieces: int, coins: float, world_position: Vector3)
## A big tool went off: &"whirlpool", &"laser" or &"cutter" (the HUD, deckhand and
## camera react).
@warning_ignore("unused_signal")
signal big_tool_fired(kind: StringName, world_position: Vector3, radius: float)
## A Sonar Ping went out and marked this many clumps.
@warning_ignore("unused_signal")
signal sonar_pinged(clumps: int)

# --- Stream (Phase 8) -----------------------------------------------------------
## A chat event starts (StreamManager): the alert banner, sounds. The event
## is a normalized event (ChatRules) plus "tier", "users", "merged",
## "strength", "def" (its StreamEventDef) and "blocked" (the Chat Shield
## stopped it).
@warning_ignore("unused_signal")
signal stream_event(event: Dictionary)
## A chat event is over: `pieces` were cleaned (help) or dumped (sabotage).
@warning_ignore("unused_signal")
signal stream_event_finished(event: Dictionary, pieces: int)
## The tug-of-war totals or the leaderboards changed.
@warning_ignore("unused_signal")
signal stream_stats_changed()
## The Chat Shield charged up (true) or was used (false).
@warning_ignore("unused_signal")
signal chat_shield_changed(ready: bool)
@warning_ignore("unused_signal")
signal stream_connection_changed(adapter: StringName, connected: bool)
