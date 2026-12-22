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
@export var max_catch: int = 48
## A deckhand can cast a line this far beyond a tool's normal reach.
@export var line_length: float = 4.0
@export var stagger: float = 0.13
@export var retry_seconds: float = 0.38
## The magnet often finds only a partial load of metal (Night Shift estimate).
@export var metal_share: float = 0.34

@export_group("Search budget")
## Bounds for even the most upgraded hose. Searches resume where they stopped.
@export var max_range: float = 40.0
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


func cycle(tool: CleanupTool) -> float:
	var motion: float = tool.def.strike_time + tool.def.recover_time
	var base: float = maxf(maxf(motion, tool.cooldown()), minimum_cycle)
	return base * cycle_multiplier / tool.progress.stat(&"crew_speed", 1.0)


func capacity(tool: CleanupTool) -> int:
	if not tool.is_area():
		return 1
	return clampi(roundi(float(tool.max_pieces()) * catch_share), 1, max_catch)


func reach(tool: CleanupTool) -> float:
	var base: float = tool.area_radius() if tool.def.area == ToolDef.Area.CONE else tool.reach()
	return minf(base + line_length + tool.progress.stat(&"crew_reach", 0.0), max_range)


## Before Night Shift applies the ocean's remaining share and Recycler limit.
static func estimated_intake(p: Progress) -> float:
	var n: int = active_count(p, p.boat)
	if n == 0:
		return 0.0
	var rules := load("res://data/crew.tres") as CrewDef
	var rate: float = 0.0
	for i: int in n:
		var tool: CleanupTool = CleanupTool.create(equipment(p, i), p)
		var share: float = rules.metal_share if tool.def.metal_only else 1.0
		rate += float(rules.capacity(tool)) * share / rules.cycle(tool)
	return rate
