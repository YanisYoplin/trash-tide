class_name StreamEventDef
extends Resource
## One chat event tier (spec section 13.2 / 13.3), e.g. "Seagull Squad" (help,
## tier 1) or "TRASHNADO" (sabotage, tier 5). Lives inside
## data/stream_events.tres (StreamDef). Not every number is used by every
## event: each one says below which events read it.

## Short name the code knows it by (&"seagull_squad", &"trashnado"...).
@export var id: StringName = &""
## &"help" (chat cleans) or &"sabotage" (chat dumps).
@export var kind: StringName = &"help"
## 1..5: small to big. What it costs is min_amount.
@export_range(1, 5) var tier: int = 1
## The name on the alert banner ("Seagull Squad").
@export var display_name: String = ""
## The big shout on the banner ("SEAGULL SQUAD!").
@export var shout: String = ""
## Type this as the first word of a chat message to trigger the event for free.
@export var chat_command: String = ""
## The game's own price: Bits, TikTok coins, KICKs, Stars or cents. Streamers
## set their own per platform in the price menu (ChatPrices, Settings).
@export var min_amount: int = 1

@export_group("Size")
## Help: the most pieces it may clean. Sabotage: how many pieces it dumps.
@export var pieces: int = 100
## Metres: the bomb's blast, the gulls' hunting ground, a dump's splat, the
## tornado's skirt, the whale's mouth...
@export var radius: float = 8.0
## Metres: the whale's swim, the fleet's lanes, the wave's sweep, the plane's
## bottle trail, the cargo ship's slick.
@export var length: float = 60.0
## Metres: the wave front, the cargo slick, the gap between the fleet's lanes.
@export var width: float = 10.0
## Pieces per 1 m cell a dump aims for (sabotage). More = thicker trash.
@export_range(1, 32) var per_cell: int = 4
## Which kinds of trash a dump is made of (trash type ids, picked at random).
@export var trash_ids: Array[StringName] = []

@export_group("Show")
## Seconds the main act lasts (fleet sailing, tornado roaming, wave sweeping...).
@export var duration: float = 6.0
## How many: gulls, meteors, boats in the fleet, dives per gull...
@export var count: int = 1
## How far from your boat it happens (m), nearest and farthest.
@export var distance_min: float = 15.0
@export var distance_max: float = 45.0
## Metres per second it travels (plane, whale, fleet, ship, tornado, wave).
@export var speed: float = 8.0
## Metres above the water it flies or falls from.
@export var height: float = 30.0
## How big the model is drawn (1 = its built size).
@export var model_scale: float = 1.0
