class_name ToolDef
extends Resource
## One collection tool (spec section 7). Lives in res://data/tools/*.tres.
## You buy tools in the shop (Tools tab); each one is an UpgradeDef that
## "grants" this tool. Shop upgrades (Longer Arms, Quick Hands, Net Size...)
## then make every tool better.

## What one use of the tool grabs:
##   SINGLE = the one piece you aim at
##   CIRCLE = every piece in a circle around where you aim (nets, cranes, magnets)
##   CONE   = every piece in a cone in front of you (the vacuum hose)
enum Area { SINGLE, CIRCLE, CONE }

@export var id: StringName = &"bare_hands"
@export var display_name: String = "Bare Hands"
## One short line for the shop card.
@export_multiline var description: String = "Grab one piece at a time. Slow and tedious, on purpose."
@export var tier: int = 0
## Which tool script runs it AND which prop your hands hold in first person:
## hands, stick, net, crane, magnet, vacuum, whirlpool, laser or cutter.
## Drones, booms, charges and wake_net are passive deck gear.
@export var kind: StringName = &"hands"
## Which little picture the shop and hotbar draw (see scripts/ui/ShopIcons.gd).
@export var icon: StringName = &"hands"
## The smallest boat that can carry it (the crane needs a deck to stand on).
@export_range(1, 10) var min_boat_tier: int = 1

@export_group("Reach and speed")
## How far from the edge of your boat you can grab (m). Your stretchy cartoon
## arms reach anything inside the dashed line around the hull.
@export var reach: float = 1.5
## Most pieces one use can take (for Wake Net: pieces per second).
@export var pieces_per_action: int = 1
## Seconds between uses (for the vacuum: 1 / the pieces it sucks up per second
## before upgrades; see CleanupTool.suction_rate).
@export var cooldown: float = 0.28
## Hold the mouse button to keep using it (the vacuum hose).
@export var hold_to_use: bool = false
## Grabbed trash goes straight into the Recycler (no trip to the hold).
@export var auto_deposit: bool = false
## Deck gear that works all by itself once you own it (the Cleaner Drones, the
## Sweeper Booms): it never takes a hotbar slot.
@export var passive: bool = false

@export_group("Area")
@export var area: Area = Area.SINGLE
## Radius of the circle (m), or the length of the cone (m, measured from you).
@export var area_radius: float = 0.0
## Half the opening angle of the cone (degrees).
@export_range(1.0, 89.0, 0.5) var cone_half_angle_deg: float = 22.0
## Only metal trash (the magnet).
@export var metal_only: bool = false
## Shop stat that makes the area bigger (a multiplier; pieces per use grow
## with the area, so x1.2 radius = x1.44 pieces). Empty = none.
@export var size_stat: StringName = &""

@export_group("Feel")
## How much one grabbed piece adds to the combo (big tools grab lots at once,
## so each piece counts for less).
@export_range(0.0, 2.0, 0.01) var combo_weight: float = 1.0
## Seconds from the click until the trash leaves the water (the reach / swing /
## claw drop). The pace simulator also uses it.
@export_range(0.0, 3.0, 0.01) var strike_time: float = 0.2
## Seconds the tool takes to come back after a use.
@export_range(0.0, 3.0, 0.01) var recover_time: float = 0.3
