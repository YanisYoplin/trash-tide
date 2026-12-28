class_name CleanupTool
extends RefCounted
## Base class for every cleanup tool (spec section 7). A tool answers:
##   how far can it reach?          reach()
##   how long between uses?         cooldown()
##   which pieces does one use take? targets()
## Its numbers come from a ToolDef resource, made better by shop upgrades
## (read from Progress: Longer Arms, Quick Hands, Net Size, ...).
##
## The tool scripts (Hands, GrabberStick, ScoopNet, ClawCrane, MagnetPulse,
## VacuumHose) only say what's special about each tool; the shared rules are
## here. How a tool LOOKS when you use it lives elsewhere (ToolHands for the
## props in your hands, DeckCrane for the crane, Juice for flying trash).

var def: ToolDef
## What you've bought (null in some tests = no upgrades).
var progress: Progress
var _cooldown_left: float = 0.0


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	def = tool_def
	progress = bought


## Makes the right tool script for a ToolDef (by its `kind`).
static func create(tool_def: ToolDef, bought: Progress) -> CleanupTool:
	match tool_def.kind:
		&"stick":
			return GrabberStick.new(tool_def, bought)
		&"net":
			return ScoopNet.new(tool_def, bought)
		&"crane":
			return ClawCrane.new(tool_def, bought)
		&"magnet":
			return MagnetPulse.new(tool_def, bought)
		&"vacuum":
			return VacuumHose.new(tool_def, bought)
		&"whirlpool", &"laser", &"cutter", &"drones", &"booms", &"charges", &"wake_net":
			# Phase 5: the base rules are all they need (BigTools, the drones
			# and the booms do the work).
			return CleanupTool.new(tool_def, bought)
	return Hands.new(tool_def, bought)


# =============================================================================
# Numbers (base value from the ToolDef, plus shop upgrades)
# =============================================================================

## How far past the hull you can grab (m).
func reach() -> float:
	var meters: float = def.reach + _stat(Progress.REACH_BONUS, 0.0)
	match def.kind:
		&"magnet":
			return meters + _stat(&"magnet_throw", 0.0)
		&"whirlpool":
			return meters + _stat(&"vortex_cast", 0.0)
		&"cutter":
			return meters + _stat(&"cut_length", 0.0)
	return meters


## Both the lit preview and the real catch use this angle.
func cone_half_angle() -> float:
	return deg_to_rad(def.cone_half_angle_deg + _stat(&"fan_nozzle", 0.0))


## Seconds between uses.
func cooldown() -> float:
	var seconds: float = def.cooldown * _stat(Progress.COOLDOWN_MULT, 1.0)
	return seconds * _stat(&"cutter_reload", 1.0) if def.kind == &"cutter" else seconds


## The tool's own size upgrade (Net Size, Bigger Claw...), as a multiplier.
func size_multiplier() -> float:
	return _stat(def.size_stat, 1.0) if def.size_stat != &"" else 1.0


## Radius of the area (m), or the cone's length.
func area_radius() -> float:
	var skill: float = _stat(Progress.AREA_MULT, 1.0)
	if def.area == ToolDef.Area.CONE:
		return def.area_radius * size_multiplier() * skill + _stat(Progress.REACH_BONUS, 0.0)
	return def.area_radius * size_multiplier() * skill


## The vacuum: pieces it pulls up the hose per second. Like an area, a
## longer, wider cone holds more, so the rate grows with the size upgrade
## squared; Quick Hands (a shorter cooldown) speeds it up too.
func suction_rate() -> float:
	var m: float = size_multiplier()
	return m * m * _stat(Progress.PIECES_MULT, 1.0) / maxf(cooldown(), 0.001)


## Most pieces one use can take. A bigger area holds more: it grows with the
## area (radius squared).
func max_pieces() -> int:
	var m: float = size_multiplier()
	var load_scale: float = m * m * _stat(Progress.PIECES_MULT, 1.0)
	if def.kind == &"cutter" and def.reach > 0.0:
		# A longer lane needs a proportionally bigger haul to stay navigable.
		load_scale *= 1.0 + _stat(&"cut_length", 0.0) / def.reach
	return maxi(roundi(float(def.pieces_per_action) * load_scale), 1)


func is_area() -> bool:
	return def.area != ToolDef.Area.SINGLE


## True if it reaches from the boat (the deck crane swings out from its
## mount; the whirlpool and laser are fired from the ship) rather than from
## where you stand on deck (hands, stick, net, magnet, vacuum).
func reaches_from_boat() -> bool:
	return def.kind == &"crane" or def.kind == &"whirlpool" or def.kind == &"laser" or def.kind == &"cutter"


## Hold the button down to keep it going (the vacuum).
func is_continuous() -> bool:
	return def.hold_to_use


## Which trash types it can take (a bit per type; -1 = all).
func type_mask(field: TrashField) -> int:
	return field.metal_mask() if def.metal_only else -1


# =============================================================================
# Cooldown
# =============================================================================

func ready_to_use() -> bool:
	return _cooldown_left <= 0.0


## 0..1, how recharged the tool is (the hotbar draws it).
func charge() -> float:
	var c: float = cooldown()
	if c <= 0.0:
		return 1.0
	return 1.0 - clampf(_cooldown_left / c, 0.0, 1.0)


func tick(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)


## Call after a successful use.
func start_cooldown() -> void:
	_cooldown_left = cooldown()


# =============================================================================
# Targets
# =============================================================================

## Which pieces one use takes. Fills `out` with (cell index, slot) pairs,
## closest first, and returns how many.
##   hovered = the piece under your aim, or (-1, -1)
##   center  = where on the water the tool lands (x, z), already inside your reach
##   apex, facing = where the cone starts and which way it points (vacuum)
##   limit   = most pieces you have room for
func targets(field: TrashField, hovered: Vector2i, center: Vector2, apex: Vector2,
		facing: Vector2, limit: int, out: Array[Vector2i]) -> int:
	out.clear()
	var most: int = mini(max_pieces(), limit)
	if most <= 0:
		return 0
	match def.area:
		ToolDef.Area.CIRCLE:
			return field.gather_capsule(Vector4(center.x, center.y, center.x, center.y), area_radius(),
					most, type_mask(field), out)
		ToolDef.Area.CONE:
			return field.gather_cone(apex, facing, area_radius(), cone_half_angle(),
					most, type_mask(field), out)
	if hovered.x >= 0:
		out.append(hovered)
	return out.size()


func _stat(stat_name: StringName, fallback: float) -> float:
	return progress.stat(stat_name, fallback) if progress != null else fallback
