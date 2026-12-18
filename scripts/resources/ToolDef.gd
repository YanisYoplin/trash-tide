class_name ToolDef
extends Resource
## One collection tool (spec section 7). Lives in res://data/tools/*.tres.
## Phase 1 uses Bare Hands; the shop adds the rest in Phase 3.

@export var id: StringName = &"bare_hands"
@export var display_name: String = "Bare Hands"
@export var tier: int = 0
## How far from the edge of your boat you can grab (m). Your stretchy cartoon
## arms reach anything inside the dashed line around the hull.
@export var reach: float = 1.5
## Pieces grabbed per click.
@export var pieces_per_action: int = 1
## Seconds between grabs.
@export var cooldown: float = 0.28
## Grabbed trash goes straight to the recycler (no manual deposit).
@export var auto_deposit: bool = false
