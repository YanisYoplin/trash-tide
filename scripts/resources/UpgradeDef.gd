class_name UpgradeDef
extends Resource
## One thing you can buy in the shop (spec section 10). Lives in
## res://data/upgrades/*.tres and is listed (in card order) in data/shop.tres.
##
## Most upgrades turn one "stat" up a level at a time (Bigger Pockets ->
## hold_capacity). Some instead give you something once: a new tool
## (grants_tool) or a new boat (grants_boat).
##
## Price of the next level: base_cost x growth ^ level (divided by the game's
## global pace).

enum Category { TOOLS, HOLD, RECYCLER, BOAT, AUTOMATION, CREW, OCEAN_PLUS }

@export var id: StringName = &"bigger_pockets"
@export var display_name: String = "Bigger Pockets"
@export_multiline var description: String = ""
## Which little picture the card draws (see scripts/ui/ShopIcons.gd).
@export var icon: StringName = &"pockets"
@export var category: Category = Category.HOLD

@export_group("Price")
@export var base_cost: float = 50.0
## Each level costs this many times the last one (the spec says 1.15 .. 1.35).
@export_range(1.0, 3.0, 0.01) var growth: float = 1.3
@export var max_level: int = 10

@export_group("Effect")
## The stat this upgrade sets (see Progress.gd for who reads which stat).
@export var stat: StringName = &""
## A refit multiplies an existing upgrade instead of replacing its levels.
## Its value starts at 1 (no change until the first purchase).
@export var multiplies_stat: bool = false
## Stat value at level 0, 1, 2, ... (if the list is shorter than max_level,
## the last steps keep adding the last difference). Leave empty to use
## value_start + value_step x level instead.
@export var values: PackedFloat32Array = PackedFloat32Array()
@export var value_start: float = 0.0
@export var value_step: float = 1.0
## After this level each new level adds a bit less than the one before
## (0 = every level adds the same). Keeps high levels sensible: no 40 m arms.
@export var taper_from: int = 0
## How much of the previous step the next level after `taper_from` adds
## (0.9 = each one adds 90% of the one before).
@export_range(0.5, 1.0, 0.01) var taper: float = 1.0
## How the card shows the effect: "<label> <now><suffix> -> <next><suffix>".
@export var stat_label: String = ""
@export var value_suffix: String = ""
## 0 = whole numbers, 1 = one decimal, ...
@export_range(0, 3) var value_decimals: int = 0
## Show the value as a percentage (x100, with a % sign).
@export var as_percent: bool = false
## Show the value as a multiplier ("x1.25").
@export var as_multiplier: bool = false

@export_group("Gives you")
## A new tool, bought once.
@export var grants_tool: ToolDef
## A new boat, bought once (plays the "NEW BOAT!" show).
@export var grants_boat: BoatDef
## A new Recycler model, bought once (it swaps in on deck).
@export var grants_recycler: RecyclerDef

@export_group("Unlocks when")
## Ocean+ refits stay open on later seas, even before a fresh map's first catch.
@export var requires_ocean: int = 1
## A charter is an optional rental, not permanent gear. Only one per map.
## Its price grows at the same rate as New Ocean+ Recycler earnings.
@export var charter: bool = false
## Needs another upgrade first (its id), at least at requires_level.
@export var requires: StringName = &""
@export var requires_level: int = 1
## Needs at least this boat tier.
@export_range(1, 10) var requires_boat_tier: int = 1
## Needs this much of the ocean cleaned (0..100).
@export var requires_percent: float = 0.0


## The stat's value at `level` (level 0 = not bought yet).
func value_at(level: int) -> float:
	if values.is_empty():
		if taper_from <= 0 or level <= taper_from or taper >= 1.0:
			return value_start + value_step * float(level)
		# Full steps up to taper_from, then each step shrinks by `taper`:
		# step x (taper + taper^2 + ... + taper^extra), a geometric series.
		var extra: int = level - taper_from
		var shrunk: float = taper * (1.0 - pow(taper, float(extra))) / (1.0 - taper)
		return value_start + value_step * (float(taper_from) + shrunk)
	var n: int = values.size()
	if level < n:
		return values[level]
	# Past the end of the list: keep the last step going.
	var last_step: float = values[n - 1] - values[n - 2] if n >= 2 else 0.0
	return values[n - 1] + last_step * float(level - n + 1)


## True for things you buy once (a tool, a boat, or a one-level switch).
func is_one_time() -> bool:
	return max_level <= 1


## The value as the card shows it ("12", "1.5 m", "x1.25", "15%").
func format_value(v: float) -> String:
	if as_percent:
		return ("%." + str(value_decimals) + "f%%") % (v * 100.0)
	var text: String = ("%." + str(value_decimals) + "f") % v
	if as_multiplier:
		return "x" + text
	return text + value_suffix
