class_name NewOceanDef
extends Resource
## New Ocean+ (spec section 18): after you clean an ocean you can sail to a
## fresh one. It's bigger, you start over, but every coin is worth more for
## good. res://data/new_ocean.tres

## Ocean size (cells per side) for ocean 1, 2, 3... (the last one repeats).
## Ocean 1 always uses the size in balance.tres.
@export var grid_sizes: PackedInt32Array = PackedInt32Array([384, 448, 512])
## Every ocean you've cleaned adds this to the coin multiplier (1 = +100%:
## ocean 2 pays x2, ocean 3 pays x3...).
@export var coin_bonus_per_ocean: float = 1.0
## Each ocean gets its own trash layout: this is added to the layout seed.
@export var seed_step: int = 7919


## Cells per side of ocean number `ocean` (1 = the first).
func grid_size(ocean: int, first: int) -> int:
	if ocean <= 1 or grid_sizes.is_empty():
		return first
	return maxi(grid_sizes[mini(ocean, grid_sizes.size()) - 1], 8)


func coin_multiplier(ocean: int) -> float:
	return 1.0 + coin_bonus_per_ocean * float(maxi(ocean, 1) - 1)


## The balance sheet for ocean number `ocean`: same rules, a bigger sea with
## the same thickness of trash, and its own layout.
func balance_for(base: BalanceDef, ocean: int) -> BalanceDef:
	if ocean <= 1:
		return base
	var b := base.duplicate() as BalanceDef
	b.grid_size = grid_size(ocean, base.grid_size)
	var bigger: float = float(b.grid_size * b.grid_size) / float(maxi(base.grid_size * base.grid_size, 1))
	b.total_trash = int(round(float(base.total_trash) * bigger))
	b.field_seed = base.field_seed + seed_step * (ocean - 1)
	return b
