class_name FxDef
extends Resource
## The toon effects kit (res://data/fx.tres): puffy smoke with curly tails,
## cartoon explosions, impact flashes and the white wind streaks (spec 14.3, 14.4).
## Everything here only changes how things LOOK; none of it touches the economy.

@export_group("Pools")
## The most smoke puffs alive at once (one shared batch for the whole game).
@export var puff_pool: int = 320
## The most curly smoke tails alive at once.
@export var curl_pool: int = 48
## The most impact flashes alive at once.
@export var flash_pool: int = 12
## The most wind streaks alive at once.
@export var streak_pool: int = 14

@export_group("Smoke colors")
## Light side of each smoke kind (the shadow side gets the usual cool toon tint).
## 0 = white steam / sea spray, 1 = grey smoke, 2 = dark soot, 3 = fire (glows
## yellow, then orange, then turns into grey smoke), 4 = dust (dry, sandy).
@export var steam_color: Color = Color("fbfaf4")
@export var smoke_color: Color = Color("c9c6d2")
@export var soot_color: Color = Color("5d5870")
@export var fire_hot_color: Color = Color("fff3a0")
@export var fire_warm_color: Color = Color("ff9a3c")
@export var dust_color: Color = Color("e9d3a6")
## Share of a fire puff's life spent glowing before it turns to smoke.
@export_range(0.05, 0.9, 0.01) var fire_glow_share: float = 0.32

@export_group("Smoke motion")
## How fast a puff swells to full size (share of its life).
@export_range(0.02, 0.6, 0.01) var puff_swell_share: float = 0.14
## How much bigger a puff grows over its life after the first swell.
@export var puff_growth: float = 0.6
## How fast puffs slow down after being thrown (higher = sooner).
@export var puff_drag: float = 3.2
## How hard the wind pushes drifting smoke (m/s at full wind).
@export var puff_wind_drift: float = 0.9
## Share of puffs that get a curly tail.
@export_range(0.0, 1.0, 0.01) var curl_share: float = 0.35
## A curly tail is this many times the size of its puff.
@export var curl_scale: float = 1.5

@export_group("Explosions")
## Puffs in a size-1 boom (bigger booms get more, up to the pool).
@export var boom_puffs: int = 14
## Puff size in a size-1 boom (m).
@export var boom_puff_size: float = 0.75
## How fast boom puffs are thrown out (m/s at size 1).
@export var boom_speed: float = 4.5
## Seconds a boom puff lives.
@export var boom_life: float = 1.5
## Camera shake for a size-1 boom right next to the camera (fades with distance).
@export var boom_shake: float = 0.35
## Booms further away than this (m) don't shake the camera.
@export var boom_shake_range: float = 60.0

@export_group("Impact flash")
## Seconds an impact flash lasts.
@export var flash_time: float = 0.3
## Size (m) of a size-1 flash.
@export var flash_size: float = 1.6
@export var flash_color: Color = Color("fffbe3")
@export var flash_ring_color: Color = Color("ffd23f")

@export_group("Wind streaks")
## Average seconds between wind streaks on a normal day (0 = never).
@export var streak_gap: float = 2.6
## Seconds one streak takes to draw on, fly and draw off.
@export var streak_life: float = 1.6
## Length (m) of a streak.
@export var streak_length: float = 7.0
## Width (m) of a streak at its fattest.
@export var streak_width: float = 0.07
## How fast a streak travels along the wind (m/s).
@export var streak_speed: float = 9.0
## Streaks appear between these distances from the camera (m).
@export var streak_near: float = 5.0
@export var streak_far: float = 22.0
## Height range (m above the sea) for streaks.
@export var streak_height_min: float = 0.8
@export var streak_height_max: float = 6.0
## Share of streaks that loop-the-loop.
@export_range(0.0, 1.0, 0.01) var streak_loop_share: float = 0.45
## Streaks during a Nitro Gust: this many per second, rushing past the boat.
@export var gust_streaks_per_second: float = 9.0
## A big event (boom, milestone, new boat) throws this many streaks at once.
@export var event_streaks: int = 5
@export var streak_color: Color = Color("ffffff")

@export_group("Speed lines")
## Seconds the comic speed lines take to fade after a big event.
@export var speed_lines_fade: float = 0.5
