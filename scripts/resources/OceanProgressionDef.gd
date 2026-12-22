class_name OceanProgressionDef
extends Resource
## New Ocean+ (spec section 18). The map stops growing at a safe size, but
## the coin bonus and the supply of new layouts keep going.

@export_range(0.01, 1.0, 0.01) var bonus_per_clear: float = 0.25
@export_range(1, 128) var cells_per_clear: int = 32
@export_range(384, 512) var max_side: int = 512
## Enough room to turn even the Ocean Ark around at the start. This stays
## the same after buying a bigger boat, so a save regenerates the same sea.
@export var starting_bay_meters: float = 16.0


func multiplier(number: int) -> float:
	return 1.0 + float(maxi(number, 1) - 1) * bonus_per_clear


## The noise layers use four consecutive seeds. Step past all four, wrapping
## within signed 32-bit noise seeds. No random state is needed in the save.
func next_seed(current: int) -> int:
	return posmod(current + 4, 0x7ffffffc)


## Never edit the shared balance resource. Each new sea grows from the first
## sea's size, with the same number of pieces per square metre on average.
func for_ocean(base: BalanceDef, number: int, layout_seed: int, grid_override: int = 0) -> BalanceDef:
	var result := base.duplicate() as BalanceDef
	result.field_seed = layout_seed
	if number <= 1:
		return result
	var growth: int = mini(number - 1, max_side) * cells_per_clear
	result.grid_size = clampi(base.grid_size + growth, base.grid_size, maxi(base.grid_size, max_side))
	# An imported Phase 9 map can be larger than a native map at the same
	# ocean number. Keep that footprint instead of shrinking the saved sea.
	if grid_override > 0:
		result.grid_size = clampi(grid_override, base.grid_size, maxi(base.grid_size, max_side))
	var ratio: float = float(result.grid_size) / float(base.grid_size)
	result.total_trash = roundi(float(base.total_trash) * ratio * ratio)
	result.start_pocket_radius = maxf(base.start_pocket_radius, starting_bay_meters)
	if base.lucky_duck_distance > 0.0:
		result.lucky_duck_distance = result.start_pocket_radius + base.lucky_duck_distance
	return result
