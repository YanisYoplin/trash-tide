extends Resource
## Fleet Command. Each column follows the permanent ship order in FleetLog.Ship.
## The shipyard is separate from boat purchases: it never replaces the flagship.

@export_group("Shipyard")
@export var names: PackedStringArray
@export var icons: Array[StringName]
@export var colors: PackedColorArray
@export var roles: PackedStringArray
@export var specials: PackedStringArray
@export var order_names: PackedStringArray
@export var order_tips: PackedStringArray
@export var min_tier: int
@export var oceans: PackedInt32Array
@export var hull_prices: PackedFloat64Array
## Base prices as fractions of this ship's launch cost, in FleetLog.Part order.
@export var cost_factors: PackedFloat64Array
@export var cost_growth: float
@export var max_rank: int
## Real pieces taken by this vessel, across all oceans, to earn its special.
@export var sea_trials: PackedInt64Array

@export_group("Outfitting")
@export var speeds: PackedFloat64Array
@export var rates: PackedFloat64Array
@export var radii: PackedFloat64Array
@export var speed_step: float
@export var rate_step: float
@export var radius_step: float
@export var special_mult: float
@export var sprint_distance: float

@export_group("Orders and work limits")
@export var think_seconds: float
@export var sweep_seconds: float
@export var scan_budget: int
@export var take_budget: int
@export var escort_distance: float
@export var separation: float
@export var spread: float
@export var approach: float
@export var stray_limit: int
@export var dense_limit: int
