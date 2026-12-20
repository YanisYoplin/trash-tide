class_name RecyclerDef
extends Resource
## One recycler model (spec section 8.1). Lives in res://data/recyclers/*.tres.

@export var id: StringName = &"rusty_compactor"
@export var display_name: String = "Rusty Compactor"
## 1 = the one you start with. A higher tier replaces a lower one (Phase 5:
## Rusty Compactor -> Shredder -> Steam -> Plasma -> Black Hole).
@export_range(1, 5) var tier: int = 1
## Which procedural model to build (see scripts/entities/RecyclerModels.gd).
@export var model_builder: StringName = &"rusty_compactor"
## Pieces processed per second.
@export var process_speed: float = 2.5
## Coins per piece are multiplied by this.
@export var value_multiplier: float = 1.0
## How many pieces can wait inside the machine at once.
@export var queue_capacity: int = 10
