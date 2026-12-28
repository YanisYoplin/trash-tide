class_name CrewDef
extends Resource
## Shared by the deckhands and Night Shift. The shop supplies the speed and
## reach bonuses. Neither selecting a tool nor taking it off the hotbar matters.

const KINDS: Array[StringName] = [&"hands", &"stick", &"net", &"magnet", &"vacuum"]
const SPECIALTIES: Array[StringName] = [&"net", &"stick", &"magnet", &"vacuum"]

@export_group("Work")
## Even the quickest crew still take longer between swings than the captain.
@export var cycle_multiplier: float = 2.6
@export var minimum_cycle: float = 0.55
## A vacuum operator takes one short gulp per swing, not a continuous stream.
@export var catch_share: float = 0.6
## Split big catches over several ticks instead of discarding upgraded capacity.
@export var pieces_per_tick: int = 48
## A deckhand can cast a line this far beyond a tool's normal reach.
@export var line_length: float = 4.0
@export var stagger: float = 0.13
@export var retry_seconds: float = 0.38
## The magnet often finds only a partial load of metal (Night Shift estimate).
@export var metal_share: float = 0.34

@export_group("Search budget")
## Limit work per tick, not how far an upgraded tool can reach.
@export var cells_per_search: int = 512
@export var slots_per_search: int = 640

@export_group("Look")
@export var step_aside_distance: float = 0.85
@export var cast_seconds: float = 0.18
@export var pull_seconds: float = 0.32
@export var splash_strength: float = 0.6
@export var shown_pieces: int = 3
@export var reserve_flights: int = 8
@export var flight_seconds: float = 0.28


static func active_count(p: Progress, boat: BoatDef) -> int:
	return clampi(p.level(&"hire_crew"), 0, mini(boat.crew_stations.size(), SPECIALTIES.size()))


## Only hand-held gear has a deckhand pose and a rail cast. A tool can be
## shared by any number of hires, even while the captain is using it.
static func assign(p: Progress, station: int, kind: StringName) -> bool:
	if station < 0 or station >= active_count(p, p.boat):
		return false
	if not KINDS.has(kind) or not p.owns_tool_kind(kind):
		return false
	if p.crew_tools.get(station, &"") != kind:
		p.crew_tools[station] = kind
		p.crew_revision += 1
	return true


static func equipment(p: Progress, station: int) -> ToolDef:
	var kind: StringName = p.crew_tools.get(station, SPECIALTIES[station])
	var tool: ToolDef = p.tool_of_kind(kind)
	return tool if tool != null else p.tool_of_kind(&"hands")


static func powers_rig(gear: ToolDef) -> bool:
	return gear.kind == &"vacuum" or gear.kind == &"magnet"


func cycle(tool: CleanupTool) -> float:
	var motion: float = tool.def.strike_time + tool.def.recover_time
	var base: float = maxf(maxf(motion, tool.def.cooldown), minimum_cycle)
	# Apply speed after the base animation floor so even hands and sticks
	# benefit. A hose already gets the cooldown bonus in its suction rate.
	if not tool.is_continuous():
		base *= tool.progress.stat(Progress.COOLDOWN_MULT, 1.0)
	return maxf(cast_seconds + pull_seconds, base * cycle_multiplier / tool.progress.stat(&"crew_speed", 1.0))


func capacity(tool: CleanupTool) -> int:
	if not tool.is_area():
		return 1
	return maxi(roundi(float(tool.max_pieces()) * catch_share), 1)


func reach(tool: CleanupTool) -> float:
	var base: float = tool.area_radius() if tool.def.area == ToolDef.Area.CONE else tool.reach()
	return base + line_length + tool.progress.stat(&"crew_reach", 0.0)


## Before Night Shift applies the ocean's remaining share and Recycler limit.
static func estimated_intake(p: Progress, perks: PerksDef = preload("res://data/perks.tres")) -> float:
	var n: int = active_count(p, p.boat)
	if n == 0:
		return 0.0
	var rules := load("res://data/crew.tres") as CrewDef
	var rate: float = 0.0
	for i: int in n:
		var tool: CleanupTool = CleanupTool.create(equipment(p, i), p)
		var share: float = rules.metal_share if tool.def.metal_only else 1.0
		var pieces: float = float(rules.capacity(tool)) * share
		if tool.def.kind == &"net" and p.perk(Progress.PERK_NET_MAGNET):
			pieces += float(perks.net_magnet_pieces) * rules.metal_share
		rate += pieces / rules.cycle(tool)
	return rate
