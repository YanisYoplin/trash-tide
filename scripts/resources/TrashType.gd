class_name TrashType
extends Resource
## One kind of floating trash (spec section 4.2). Lives in res://data/trash_types/*.tres.
##
## The ORDER of the types matters: BalanceDef.trash_types lists them, and a
## type's position in that list is its "type index" everywhere in the game.

@export var id: StringName = &"plastic_bottle"
@export var display_name: String = "Plastic Bottle"
## Coins this piece is worth before any multipliers.
@export var value: float = 1.0
## How common it is compared to the other types (bigger = more common).
@export var rarity_weight: float = 40.0
## Which procedural model to build (see scripts/entities/TrashModels.gd).
@export var mesh_builder: StringName = &"plastic_bottle"
## What it sounds like: "can" means the sounds grab_can (picked up), drop_can
## (landing in the hopper) and crush_can (in the grinder).
@export var sound: StringName = &"bottle"

@export_group("Look")
## Paint variants: each piece picks one variant. "Primary" and "secondary" are
## the two paintable areas of the model (e.g. a can's body and its stripe).
@export var paint_primary: PackedColorArray = PackedColorArray([Color("9fd8e6")])
@export var paint_secondary: PackedColorArray = PackedColorArray([Color("e8503a")])
## Random size range for individual pieces (1 = model size).
@export var scale_range: Vector2 = Vector2(0.9, 1.15)
## How far up/down the piece bobs on top of the waves (m).
@export var bob_amplitude: float = 0.03
## Bobbing speed (radians per second).
@export var bob_speed: float = 2.2
## How strongly the piece tilts to follow the wave slope (0 = stays level, 1 = fully).
@export_range(0.0, 1.0, 0.01) var tilt_follow: float = 0.75
## Height of the piece's center above the calm water line (m). Negative = half sunk.
@export var waterline_offset: float = 0.02
## Radius (m) used for mouse picking, at scale 1.
@export var pick_radius: float = 0.2
## Height (m, at scale 1) of the piece's middle above its water line, for picking.
@export var pick_height: float = 0.03
## Color used for this type in the far-away "trash crust" painted on the sea.
@export var crust_color: Color = Color("9fd8e6")
## Self-glow strength (the golden duck shines; 0 for ordinary trash).
@export var emission_strength: float = 0.0

@export_group("Rendering")
## Small trash can skip ink outlines on low presets (QualityPreset.small_trash_outlines).
@export var is_small: bool = true
## Big pieces cast shadows; tiny ones don't (saves a lot of GPU time).
@export var casts_shadow: bool = false

## Metal trash: the Magnet Pulse pulls it in.
@export var is_metal: bool = false

@export_group("Distribution")
## Can this type be the "dominant" type of a cell (most pieces in that cell)?
@export var can_dominate: bool = true
## Weight for being the dominant type inside a rare "valuable cache" area (0 = never).
@export var cache_weight: float = 0.0

@export_group("Jackpot")
## Golden-duck style jackpot: sparkles + "JACKPOT!" popup when grabbed.
@export var is_jackpot: bool = false
