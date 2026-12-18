class_name FeelDef
extends Resource
## "Game feel" timings: how things fly, bounce and pop (res://data/feel.tres).
## None of these change the economy; they only change how actions FEEL.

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
@export var flying_pool_size: int = 32

## How many times a grabbed piece tumbles head over heels on its way in.
@export var grab_spin_turns: float = 1.25

@export_group("Splash")
## Seconds a splash crown lasts.
@export var splash_time: float = 0.5
## Size of the splash crown (m).
@export var splash_size: float = 0.5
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
## Most coin icons spawned for one payout.
@export var max_coins_per_payout: int = 6
## Seconds for a coin to fly from the recycler to the coin counter.
@export var coin_fly_time: float = 0.65
@export var popup_time: float = 0.9
## How far number popups rise (pixels at 1080p).
@export var popup_rise: float = 70.0
## Counter "bump" size when it changes.
@export var counter_bump_scale: float = 1.16

@export_group("Jackpot")
## Hit-stop: the game slows to this speed for a split second on a jackpot.
@export var jackpot_time_scale: float = 0.12
## Real seconds the hit-stop lasts.
@export var jackpot_hitstop: float = 0.14
## Coin icons thrown for a jackpot.
@export var jackpot_coins: int = 14
