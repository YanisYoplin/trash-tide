class_name LateGameDef
extends Resource
## The numbers behind the late game (spec Phase 5): the Cleaner Drones, the
## Sweeper Booms, the Whirlpool Generator, the Orbital Cleanup Laser, big
## clears, the Sonar Ping, the light pillars and the mini-map.
## Lives in data/late_game.tres.
##
## Each tool's reach, area, piece limit and cooldown live in its ToolDef
## (data/tools/*.tres) like every other tool; this file holds how they move,
## look and pay.

@export_group("Big clears")
## Most pieces the big tools take out of the sea per frame. Spreading a big
## clear over a few frames keeps it smooth (more than ~250 at once makes the
## trash renderer rebuild whole chunks).
@export_range(10, 250) var pieces_per_frame: int = 180
## Big hauls are paid in one lump this often (s): one "+12.3K" popup, not hundreds.
@export var payout_seconds: float = 0.3
## Above this many pieces per second the Recycler pays in lumps too.
@export var lump_above_per_second: float = 12.0
## Nothing waits in the Recycler longer than about this (s): when more comes in
## than it can crunch at its normal speed, it hurries. (Recycler Overclock
## divides this, so your coins come even sooner.)
@export_range(0.5, 30.0) var pay_within_seconds: float = 4.0

@export_group("Cleaner Drones")
## Drones you start with (the Drone Count upgrade replaces this).
@export var drone_count: int = 3
## Hard limit, however many upgrades and skills you stack.
@export var max_drones: int = 16
## Cruising speed (m/s) before upgrades, and how quickly they speed up / turn.
@export var drone_speed: float = 7.5
@export var drone_acceleration: float = 14.0
@export var drone_turn_rate_deg: float = 320.0
## How high they fly (m above the water) and how low they dip to grab.
@export var drone_cruise_height: float = 3.4
@export var drone_dip_height: float = 0.55
## Seconds spent dipping (claw down, grab, up again) and dropping into the hopper.
@export var drone_dip_seconds: float = 0.55
@export var drone_drop_seconds: float = 0.35
## Seconds between two drones taking off (they all go, a short stagger apart).
@export var drone_launch_gap: float = 0.15
## How much distance counts against a spot when drones pick where to go:
## score = pieces / (1 + metres x this). Bigger = they stick closer to the boat.
@export var drone_distance_cost: float = 0.08
## Two drones never pick spots closer than this (m).
@export var drone_spacing: float = 3.0
## Seconds a drone with nothing to do waits on its pad before looking again.
@export var drone_rest_seconds: float = 0.8
## How much one grabbed piece adds to the combo.
@export_range(0.0, 1.0, 0.005) var drone_combo_weight: float = 0.05

@export_group("Sweeper Booms")
## Pieces per second the booms can funnel in at full speed.
@export var boom_rate: float = 140.0
## The booms only sweep while you sail at least this fast (m/s) or hold W.
@export var boom_min_speed: float = 0.35
## Angle of each arm away from straight ahead (degrees).
@export_range(5.0, 80.0, 0.5) var boom_angle_deg: float = 34.0
## Floats per arm (looks only).
@export_range(4, 32) var boom_floats: int = 14
## Swept pieces shown skidding along the boom into the hull (per second).
@export var boom_flights_per_second: float = 14.0
## The arms rock with the waves this much (looks only, 0..1).
@export_range(0.0, 1.0, 0.01) var boom_wave_follow: float = 0.85
@export_range(0.0, 1.0, 0.005) var boom_combo_weight: float = 0.01

@export_group("Wake Net")
## Minimum sailing speed (m/s). Pushing on a blockage doesn't tow the nets.
@export var wake_min_speed: float = 0.35
## One splash and its sound per gap (seconds), even with both nets full.
@export var wake_splash_gap: float = 0.75
@export var wake_splash_strength: float = 0.6

@export_group("Depth Charge Racks (Phase 5.5)")
## Seconds between volleys on each side (before Reload Speed).
@export var charge_reload: float = 12.0
## Nothing worth a charge out there? Look again after this long (s).
@export var charge_retry_seconds: float = 1.0
## Targets sit at least this far (m) out from the hull's side.
@export var charge_range_min: float = 3.0
## Where each side looks for the thickest trash: a fan of spots this wide
## (degrees either side of straight out), in this many directions and rings.
@export_range(0.0, 89.0, 1.0) var charge_search_spread_deg: float = 60.0
@export_range(2, 16) var charge_search_angles: int = 7
@export_range(1, 8) var charge_search_rings: int = 4
## If large blasts crowd out a rack, retry with this spacing (m).
## Less than one angle step at the outer ring so all four racks fit.
@export var charge_spacing_cap: float = 6.5
## A volley only fires at spots with at least this many pieces in the blast.
@export var charge_min_pieces: int = 12
## The barrel's lob: seconds in the air, and how high (share of the distance
## plus a minimum, m).
@export var charge_flight_seconds: float = 0.9
@export var charge_arc_share: float = 0.3
@export var charge_arc_min: float = 1.2
## Barrels are drawn this much bigger than life, so you can follow them.
@export var charge_barrel_scale: float = 1.7
## It sinks this long (s) and this deep (m) before it goes off.
@export var charge_sink_seconds: float = 0.7
@export var charge_sink_depth: float = 1.4
## Blasted pieces leave the sea this many per frame (keeps it smooth).
@export_range(10, 200) var charge_pieces_per_frame: int = 60
## Pieces per blast that visibly arc into the hopper (the rest go straight in).
@export var charge_flights: int = 14
@export_range(0.0, 1.0, 0.005) var charge_combo_weight: float = 0.01
## The BOOM: splash size, ripple size, camera shake, the white geyser.
@export var charge_splash: float = 3.5
## Size of the toon spray blast (puffs, flash) per metre of blast radius.
@export var charge_fx_scale: float = 0.4
@export var charge_ripple: float = 3.0
@export var charge_shake: float = 0.45
@export var charge_geyser_height: float = 5.5
@export var charge_geyser_seconds: float = 1.3
## A split second of slow motion (s, and how slow), at most once per gap (s).
@export var charge_hitstop: float = 0.06
@export_range(0.05, 1.0, 0.01) var charge_hitstop_scale: float = 0.2
@export var charge_hitstop_gap: float = 2.5
## Phase 6 (spec 15): the same split-second freeze when the whirlpool's last
## gulp lands and when the laser hits the sea (s, and how slow).
@export var big_clear_hitstop: float = 0.08
@export_range(0.05, 1.0, 0.01) var big_clear_hitstop_scale: float = 0.15

@export_group("Whirlpool Generator")

## Seconds the giant whirlpool spins (it swallows from the middle out).
@export var vortex_seconds: float = 3.4
## Pieces shown spiralling in (the rest just sink).
@export var vortex_flights: int = 36
## How far the trash around it is dragged round (turns, at the middle).
@export var vortex_spin_turns: float = 1.6
@export_range(0.0, 1.0, 0.005) var vortex_combo_weight: float = 0.004

@export_group("Orbital Cleanup Laser")
## The aim ring blinks on the water this long before the beam comes down (s).
@export var laser_charge_seconds: float = 0.35
## The beam burns for this long, the circle clearing from the middle out (s).
@export var laser_burn_seconds: float = 0.55
## The beam fades over this long (s).
@export var laser_fade_seconds: float = 0.4
## Where the beam comes from (m above the water).
@export var laser_height: float = 160.0
## Beam width as a share of the blast radius.
@export_range(0.05, 1.0, 0.01) var laser_width_share: float = 0.42
## Camera shake (0..1) for a full-size blast.
@export_range(0.0, 1.0, 0.01) var laser_shake: float = 0.45
@export_range(0.0, 1.0, 0.005) var laser_combo_weight: float = 0.003

## A full Hot Swap refund takes this many hose or magnet catches.
@export_range(1, 5000) var hot_swap_pieces: int = 500

@export_group("Sonar Ping")
## Sonar unlocks once this share of the trash (or less) is left (0.02 = the last 2%).
@export_range(0.0, 0.2, 0.001) var sonar_unlock_share: float = 0.02
## Seconds between pings.
@export var sonar_cooldown: float = 8.0
## How often a ping checks for a closer piece as the boat moves (per second).
@export_range(1.0, 10.0, 0.5) var sonar_updates: float = 5.0
## How fast the ping ring races out (m/s) and how far it goes (m).
@export var sonar_ring_speed: float = 120.0
@export var sonar_range: float = 420.0
## Most beacons one ping puts up (the biggest clumps win).
@export var sonar_max_beacons: int = 40
## A clump smaller than this many pieces gets no beacon.
@export var sonar_min_clump: int = 1
## How tall the beacon poles are (m).
@export var beacon_height: float = 7.0

@export_group("Light pillars")
## Below this many pieces left, every spot (1 m cell) that still holds trash gets a
## tall light pillar.
@export var pillar_threshold: int = 1000
## How tall and wide a pillar is (m).
@export var pillar_height: float = 46.0
@export var pillar_width: float = 0.32
## Far away, beacons and pillars are never thinner than this (metres of radius per
## metre of distance: 0.003 = about 5 pixels wide at 1080p, however far).
@export var beam_min_radius_per_meter: float = 0.003
## How often the pillars are re-checked (per second).
@export var pillar_updates: float = 4.0

@export_group("Mini-map")
## Size of the round map in the corner (pixels, before UI scale), and when big (M).
@export var minimap_size: float = 176.0
@export var minimap_big_size: float = 520.0
