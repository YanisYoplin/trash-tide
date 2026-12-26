class_name FeelDef
extends Resource
## "Game feel" timings: how things fly, bounce and pop (res://data/feel.tres).
## None of these change the economy; they only change how actions FEEL.

@export_group("Controller menus")
## Holding a direction waits before the second step. After that it repeats faster.
@export_range(0.1, 1.0, 0.01) var pad_repeat_delay: float = 0.38
@export_range(0.05, 0.5, 0.01) var pad_repeat_every: float = 0.13

@export_group("Live rates")
## Long enough to smooth single grabs and staggered Recycler payouts.
@export_range(1.0, 60.0, 0.5) var rate_window_seconds: float = 8.0
@export_range(0.1, 1.0, 0.05) var rate_update_seconds: float = 0.25

@export_group("Hover")
## How far hovered trash lifts out of the water (m).
@export var hover_lift: float = 0.16
## Hovered trash grows by this factor.
@export var hover_scale: float = 1.12
@export var hover_outline_color: Color = Color("ffd93b")
## Seconds for the hover lift to rise (it falls a bit faster).
@export var hover_fade_time: float = 0.14

@export_group("Grab flight")
## Seconds for a grabbed piece to fly into the boat.
@export var grab_flight_time: float = 0.42
## Peak height of the arc above the straight line (m).
@export var grab_arc_height: float = 1.4
## Seconds for a held piece to hop into the recycler.
@export var deposit_flight_time: float = 0.32
@export var deposit_arc_height: float = 0.7
## Delay between pieces hopping in when depositing many at once (s).
@export var deposit_stagger: float = 0.07
## First person: how long a piece you let go of takes to fall into the funnel (s),
## and how high it bounces up first (m).
@export var drop_fall_time: float = 0.2
@export var drop_arc_height: float = 0.04
## How many flying pieces can be in the air at once (pool size).
@export var flying_pool_size: int = 96

## How many times a grabbed piece tumbles head over heels on its way in.
@export var grab_spin_turns: float = 1.25

@export_group("Splash")
## Seconds a splash crown lasts.
@export var splash_time: float = 0.5
## Size of the splash crown (m).
@export var splash_size: float = 0.5
## Splashes at least this strong use the big splash sound (Phase 7).
@export var big_splash_strength: float = 1.6
## Water droplets thrown up per splash.
@export var splash_droplets: int = 7
## Launch speed of the droplets (m/s) and how hard they fall back.
@export var droplet_speed: float = 2.4
@export var droplet_gravity: float = 9.0

@export_group("Reach ring")
## How strongly the dashed reach circle shows on the water (0..1).
@export var reach_ring_alpha: float = 0.7
## Seconds the circle flashes orange after "too far" or "hold full".
@export var reach_warn_time: float = 0.7

@export_group("Recycler")
## Squash amount when the recycler swallows or spits something (0..1).
@export var recycler_squash: float = 0.22
@export var recycler_squash_time: float = 0.32
## Extra glow of the recycler core while it works.
@export var recycler_glow_boost: float = 2.5

@export_group("Coins & popups")
## With at least this many pieces waiting in the Recycler, a quiet
## "+3.4K on the way" shows next to your coins...
@export var on_the_way_pieces: int = 8
## ...updated this often (s), and gone this long (s) after the last coins came.
@export var on_the_way_gap: float = 0.15
@export var on_the_way_hold: float = 0.8
## Most coin icons that pop out of the Recycler for one payout.
@export var max_coins_per_payout: int = 3
## Seconds a coin takes to pop out of the Recycler's chute and fade (they
## don't fly across the screen: the coin counter just counts up).
@export var coin_pop_time: float = 0.6
## How high coins pop above the chute, and how far sideways (pixels).
@export var coin_pop_height: float = 70.0
@export var coin_pop_spread: float = 50.0
@export var popup_time: float = 0.9
## How far number popups rise (pixels at 1080p).
@export var popup_rise: float = 70.0
## Most small popups on screen at once; more are skipped (busy late game).
@export var max_small_popups: int = 5
## Seconds the rolling coin counter waits for the next payout to add on.
@export var coin_tally_hold: float = 0.7
## Where the counter parks while it counts (share of its rise and life).
@export_range(0.1, 0.6) var coin_tally_park: float = 0.4
## The next announcement waits until the current one is this far through.
@export_range(0.1, 1.0) var announce_overlap: float = 0.55
## When the next one shows, the old one jumps to this point of its life
## (0.93 = nearly faded, gone a moment later).
@export_range(0.5, 1.0) var announce_cut: float = 0.93
## Most announcements waiting in line (extra ones are dropped).
@export var announce_queue: int = 4

@export_group("Ploughing (Phase 5.5)")
## A shoved piece hops aside over the water in this long (s)...
@export var plough_hop_time: float = 0.3
## ...this high (m).
@export var plough_hop_arc: float = 0.3
## Most hops per second (the rest just move; it's a lot of trash).
@export var plough_hops_per_second: float = 30.0
## Hops never take the last few flights (grabs and tools need them).
@export var plough_hop_reserve: int = 8
## Counter "bump" size when it changes.
@export var counter_bump_scale: float = 1.16
## Seconds between two bumps of the same counter (a busy Recycler would
## otherwise keep it wobbling all the time).
@export var counter_bump_gap: float = 0.35

@export_group("Jackpot")
## Hit-stop: the game slows to this speed for a split second on a jackpot.
@export var jackpot_time_scale: float = 0.12
## Real seconds the hit-stop lasts.
@export var jackpot_hitstop: float = 0.14
## The full JACKPOT! show (big popup, hit-stop, speed lines) plays at most once
## in this many seconds; ducks found sooner (big hauls in the late game) just
## flash gold. Every duck still pays its Eco Points.
@export var jackpot_show_gap: float = 20.0
## Coin icons that pop out for a jackpot (a bigger, higher fountain).
@export var jackpot_coins: int = 10

@export_group("Tools (Phase 3)")
## Seconds between pieces leaving the net (they hop out one after another).
@export var net_stagger: float = 0.025
## The magnet's pulse ring: how long it takes to spread out (s).
@export var magnet_pulse_time: float = 0.55
## How wide metal pieces spiral on their way to the deck (m).
@export var magnet_swirl_radius: float = 0.35
## Turns they spiral.
@export var magnet_swirl_turns: float = 1.25
## Magnet flights take this many times longer than a normal grab flight.
@export var magnet_flight_stretch: float = 1.6
## Seconds a piece takes to get sucked into the vacuum nozzle.
@export var vacuum_flight_time: float = 0.3
## The vacuum can pull hundreds of pieces a second: at most this many a second
## are shown flying into the nozzle (the rest just vanish into the suction).
@export var vacuum_shown_per_second: float = 45.0
## Most pieces the vacuum takes in one frame (keeps big upgrades smooth).
@export_range(1, 120) var vacuum_max_per_frame: int = 40
## Most pieces of one magnet pulse shown swirling into the Recycler.
@export_range(1, 96) var magnet_shown_pieces: int = 28
## Crane: seconds between pieces dropping from the claw into the hopper.
@export var crane_drop_stagger: float = 0.04
## Crane: most pieces of one load shown tumbling into the hopper (a big claw
## carries hundreds; the rest drop in unseen, paid the same).
@export_range(1, 96) var crane_shown_pieces: int = 24
## Conveyor: seconds a piece takes to ride the belt into the hopper.
@export var belt_ride_time: float = 0.6

@export_group("Combo (Phase 3)")
## Colors of the combo meter as it climbs (x1 .. x3).
@export var combo_colors: PackedColorArray = PackedColorArray([
	Color("fff4d8"), Color("ffd23f"), Color("ff9a3c"), Color("ff5a3c"), Color("ff3cac"),
])

@export_group("NEW BOAT! show (Phase 3)")
## Seconds the camera circles your new boat.
@export var show_seconds: float = 2.2
## How far round the boat the camera travels in that time (degrees).
@export var show_orbit_degrees: float = 200.0
## Camera distance from the boat (grows with the boat's camera zoom).
@export var show_distance: float = 6.5
## Camera height above the water.
@export var show_height: float = 2.6
## Smoke puffs in the "poof" that hides the old boat.
@export var show_puffs: int = 22
## Confetti pieces.
@export var show_confetti: int = 180
## How far the new boat squashes and springs back when it appears (0..1).
@export var show_bounce: float = 0.45
