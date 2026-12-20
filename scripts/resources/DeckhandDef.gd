class_name DeckhandDef
extends Resource
## The Deckhand (spec section 14.5): the chibi sailor you play. In first
## person you only see their hands; from the camera behind the boat (V) and
## in the big moments you see all of them. Lives in data/deckhand.tres.

@export_group("Look")
## Overall size (1 = about 1.35 m tall, big head included).
@export var body_scale: float = 1.0
## Nudges the body from the boat's helm spot (where your eyes are in first
## person), so boots don't poke through the back of the hull (m).
@export var deck_offset: Vector3 = Vector3(0.0, 0.0, -0.16)

@export_group("Idle")
## Seconds between blinks, and between glances around.
@export var blink_every: Vector2 = Vector2(2.2, 5.0)
@export var glance_every: Vector2 = Vector2(1.5, 4.0)
## Breaths per second.
@export var breathe_speed: float = 0.35

@export_group("Moves (seconds)")
@export var reach_time: float = 0.45
@export var toss_time: float = 0.5
@export var cheer_time: float = 2.4
@export var wipe_time: float = 2.2
@export var flinch_time: float = 0.7
@export var panic_time: float = 3.0
@export var dance_time: float = 7.0
## How far the rubber-hose arms stretch for a far-away piece (x normal length).
@export var max_arm_stretch: float = 3.5

@export_group("Tired (early game)")
## After this many bare-hand grabs, the deckhand wipes their brow...
@export var tired_after_grabs: int = 25
## ...but only in the first this-many minutes (it's a tedium joke).
@export var tired_until_minutes: float = 12.0
