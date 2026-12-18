class_name BalanceDef
extends Resource
## The game's economy and world-size numbers (res://data/balance.tres).
## Change these in the Inspector to rebalance the game without touching code.

@export_group("Pace")
## Scales the whole game's speed of progress (spec section 12). 1 = designed pace.
@export var global_pace: float = 1.0

@export_group("Trash field")
## The ocean is GRID_SIZE x GRID_SIZE cells.
@export var grid_size: int = 384
## Size of one cell (m).
@export var cell_size: float = 1.0
## Total pieces of trash in the ocean at the start (100% = all of these removed).
@export var total_trash: int = 1_000_000
## Most pieces one cell can hold (hard limit 32: each piece has its own "slot").
@export_range(1, 32) var max_per_cell: int = 32
## Every trash cell outside the starting pocket gets at least this many pieces.
@export_range(0, 32) var min_per_cell: int = 1
## A cell counts as open water when it holds this many pieces or fewer.
@export var navigable_threshold: int = 0
## Radius (in cells) of the clear circle you start in.
@export var start_pocket_radius: float = 2.0
## Seed for the trash layout. Same seed = same ocean.
@export var field_seed: int = 20261217
## Trash render chunks are CHUNK_SIZE x CHUNK_SIZE cells.
@export var chunk_size: int = 16
## Every type in the game, in type-index order.
@export var trash_types: Array[TrashType] = []

@export_group("Trash layout noise")
## Big garbage patches: size of a patch is roughly 1 / frequency meters.
@export var patch_frequency: float = 0.012
@export_range(1, 8) var patch_octaves: int = 4
## Higher = denser patches and emptier gaps between them.
@export var patch_contrast: float = 2.2
## Thinner channels winding through the trash.
@export var channel_frequency: float = 0.008
## How wide the channels are (0..1 of the noise range).
@export var channel_width: float = 0.09
## Trash density left inside a channel (0 = none, 1 = no channel).
@export_range(0.0, 1.0, 0.01) var channel_floor: float = 0.25
## Rare caches of valuable trash.
@export var cache_frequency: float = 0.05
## Noise value above which a cell belongs to a cache (higher = rarer).
@export_range(0.0, 1.0, 0.01) var cache_threshold: float = 0.86
## Random per-cell variation (0 = smooth, 1 = very speckled).
@export_range(0.0, 1.0, 0.01) var cell_jitter: float = 0.35
## Share of a cell's pieces that are its dominant type (the rest is a random mix).
@export_range(0.0, 1.0, 0.01) var dominant_share: float = 0.55
## Same, inside valuable caches.
@export_range(0.0, 1.0, 0.01) var cache_dominant_share: float = 0.3
## Extra density inside a cache (on top of the patch noise).
@export var cache_density_boost: float = 0.35
## Size of the "regions" where one trash type dominates (1 / frequency meters).
@export var type_region_frequency: float = 0.07
## Chance a cell follows its region's dominant type (otherwise it rolls its own).
@export_range(0.0, 1.0, 0.01) var type_region_purity: float = 0.75

@export_group("Start area")
## Inside this radius (m) the trash is an even, friendly field (no huge walls or gaps).
@export var spawn_area_radius: float = 14.0
## Density weight of that friendly field (0..1, like the patch noise).
@export_range(0.0, 1.0, 0.01) var spawn_area_density: float = 0.42
## A guaranteed golden duck this far from the start (m). 0 = no lucky duck.
@export var lucky_duck_distance: float = 7.5
## Compass direction of the lucky duck (degrees, 0 = ahead of the boat).
@export var lucky_duck_angle_deg: float = -35.0

@export_group("Hold")
## How many pieces the boat's hold carries at the very start.
@export var starting_hold_capacity: int = 1

@export_group("Combo")
## Grab again within this many seconds to keep your combo going.
@export var combo_window: float = 3.0
## Each grab adds this much to the coin multiplier (times the tool's combo weight).
@export var combo_step: float = 0.1
## The combo multiplier never goes above this.
@export var combo_max: float = 3.0
