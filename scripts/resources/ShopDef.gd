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


## Keep gear and its upgrades together. On later voyages, show families
## with a new purchase first. Prices and ownership never shuffle the cards.
func page(tab: int, ocean: int) -> Array[UpgradeDef]:
	var cards: Array[UpgradeDef] = []
	var families: Dictionary[StringName, Array] = {}
	var fresh: Dictionary[StringName, bool] = {}
	var groups: Dictionary[StringName, StringName] = {}
	var preview: Array[UpgradeDef] = []
	for u: UpgradeDef in upgrades:
		if u.category != tab:
			continue
		if ocean == 1:
			if u.requires_ocean == 1:
				cards.append(u)
			continue
		if u.requires_ocean > ocean:
			if u.requires_ocean == ocean + 1:
				preview.append(u)
			continue
		# Storm Coil needs the hose but powers several tools, so give its
		# lightning upgrades their own group, like a standalone tool.
		var family: StringName = u.id
		if u.grants_tool == null and u.id != &"storm_coil" and groups.has(u.requires):
			family = groups[u.requires]
		if u.id == &"early_sonar":
			family = &"echo_salvage"
		groups[u.id] = family
		if not families.has(family):
			families[family] = []
		families[family].append(u)
		if u.requires_ocean == ocean:
			fresh[family] = true
	for family: StringName in fresh:
		cards.append_array(families[family])
	for family: StringName in families:
		if not fresh.has(family):
			cards.append_array(families[family])
	cards.append_array(preview)
	return cards


## The upgrade with this id, or null.
func find(upgrade_id: StringName) -> UpgradeDef:
	for u: UpgradeDef in upgrades:
		if u.id == upgrade_id:
			return u
	return null
