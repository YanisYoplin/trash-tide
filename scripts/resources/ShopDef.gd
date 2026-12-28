class_name ShopDef
extends Resource
## Everything for sale (res://data/shop.tres), in the order the cards appear.
## To add an upgrade: make a new UpgradeDef .tres in data/upgrades/ and drag
## it into this list in the Inspector.

@export var upgrades: Array[UpgradeDef] = []
## The tool you start with (always owned, always in slot 1).
@export var starting_tool: ToolDef
## The boat you start with.
@export var starting_boat: BoatDef
## Each step up from the dinghy includes cargo space without buying gear.
@export_range(0, 20) var hold_per_tier: int = 2
## The Recycler you start with.
@export var starting_recycler: RecyclerDef


## Keep the Rig tab out of the way until there's something to buy.
func first_rig_ocean() -> int:
	var first: int = 0x7fffffff
	for u: UpgradeDef in upgrades:
		if u.category == UpgradeDef.Category.RIG:
			first = mini(first, u.requires_ocean)
	return first


## The upgrade with this id, or null.
func find(upgrade_id: StringName) -> UpgradeDef:
	for u: UpgradeDef in upgrades:
		if u.id == upgrade_id:
			return u
	return null
