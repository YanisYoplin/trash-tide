class_name PerksDef
extends Resource
## The numbers behind the skill tree's tricks (the perk_... stats) and a few
## other Phase 4 bonuses. Lives in data/perks.tres.

@export_group("Collector")
## A CRIT grab pays this many times the coins (Critical Haul adds to it).
@export var crit_multiplier: float = 3.0
## Magnetic Mesh: the metal ring reaches this many times the net's radius.
@export var net_magnet_radius: float = 2.5
## Magnetic Mesh: at most this many extra metal pieces per swing.
@export var net_magnet_pieces: int = 10
## Maelstrom Hands: a mini-whirlpool every this many pieces you grab.
@export var whirlpool_every: int = 100
## Mini-whirlpool size (m) and how many pieces it can swallow.
@export var whirlpool_radius: float = 3.2
@export var whirlpool_pieces: int = 40
## How long it spins, and how far past your reach it may appear (m).
@export var whirlpool_seconds: float = 2.4
@export var whirlpool_distance: float = 3.0

@export_group("Recycler")
## Coin Fountain: a lucky crunch pays this many times its coins.
@export var bonus_coin_multiplier: float = 3.0
## Golden Grinder: every Nth crunch pays this many times.
@export var grinder_every: int = 50
@export var grinder_multiplier: float = 10.0

@export_group("Navigator")
## Nitro Gust: top speed multiplier, how long it lasts, recharge time.
@export var nitro_speed: float = 2.0
@export var nitro_seconds: float = 1.5
## ...and how many times quicker the boat picks up speed while it blows.
@export var nitro_punch: float = 5.0
@export var nitro_recharge: float = 8.0
## Ram Scoop: pieces this close to where you bumped jump aboard (m).
@export var ram_radius: float = 1.5
@export var ram_pieces: int = 6
## Bumps softer than this (0..1 of top speed) don't scoop anything.
@export var ram_min_strength: float = 0.15
## Shortest time between two scoops (s).
@export var ram_seconds: float = 0.35
## Trade Winds: how much of the wind's slow-down is removed (1 = all of it).
@export_range(0.0, 1.0, 0.01) var trade_winds: float = 1.0

@export_group("Automation")
## Sticky Hull: one piece sticks every this many seconds while you sail.
@export var sticky_seconds: float = 0.5
## Sticky Hull: how close to the hull a piece must float (m).
@export var sticky_margin: float = 0.5
## Sticky Hull: only while faster than this (m/s).
@export var sticky_min_speed: float = 0.8
## Crane Autopilot: seconds between groups of jobs, including the swing.
@export var autocrane_seconds: float = 3.5
## Crane Autopilot with several cranes: the next idle one follows this soon (s).
@export var autocrane_stagger: float = 0.4
## Crane Autopilot: how many spots it compares to find the biggest clump.
@export var autocrane_spots: int = 16

@export_group("Popups")
## Shortest time between two "CRIT!" popups (s). Every CRIT still pays.
@export var crit_popup_gap: float = 0.3

@export_group("Lucky Duck")
## The Lucky Duck upgrade's chance per piece is its shop value; this caps it.
@export_range(0.0, 0.05, 0.0005) var max_duck_chance: float = 0.01
