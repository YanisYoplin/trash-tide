class_name TrashLookDef
extends Resource
## How the floating trash is drawn (res://data/trash_look.tres).
## Gameplay never depends on these: they only trade looks for speed.

@export_group("Near field (3D pieces)")
## Pieces shrink away over this many meters at the edge of the near field,
## where the painted "crust" on the sea takes over (no popping).
@export var near_fade_width: float = 6.0
## Re-pick which chunks get 3D pieces once the boat has moved this far (m).
@export var near_rebuild_distance: float = 4.0
## Also re-check every this many seconds (cleaning frees up budget over time).
@export var near_recheck_seconds: float = 1.0
## Milliseconds per frame spent building chunks while sailing (keeps it smooth).
@export var chunk_build_budget_ms: float = 2.0
## More pieces than this vanishing in one frame rebuilds whole chunks instead.
@export var mass_removal_threshold: int = 256
## Ploughing: trash shoved aside shows up in its new spot within this long
## (s). Shorter = snappier, longer = fewer uploads while you plough.
@export var plough_upload_seconds: float = 0.2
## Tidying (Phase 8): a near chunk whose lists hold this many gaps (pieces
## taken) plus late arrivals (pieces dumped or shoved in)...
@export var compact_min_waste: int = 300
## ...and at least this share of its live pieces is rebuilt from the field,
## so the GPU never draws piles of invisible leftovers.
@export var compact_waste_share: float = 0.3
## At most one chunk is tidied every this many seconds.
@export var compact_gap: float = 0.25

@export_group("Outlines")
## Ink outline thickness for small pieces (1 = same as boats).
@export var outline_scale_small: float = 0.7
## Ink outline thickness for big pieces.
@export var outline_scale_big: float = 0.95
## Distances from the boat (m) over which small trash loses its outline. Past this
## the line would be thinner than a pixel, and skipping it saves lots of GPU time.
@export var small_outline_fade: Vector2 = Vector2(12.0, 18.0)
## The same for big trash (crates and up), which stays readable further out.
@export var big_outline_fade: Vector2 = Vector2(70.0, 110.0)
## Chunks closer to the boat than this (m) are drawn with outlines on every
## piece; further out, small pieces skip their outline. Keep this at least
## as big as the end of small_outline_fade so no outline is ever cut off.
@export var detail_radius: float = 18.0

@export_group("Sparkles")
## Star sparkles circling each jackpot piece (golden duck).
@export var sparkles_per_jackpot: int = 5
@export var sparkle_orbit_radius: float = 0.24
@export var sparkle_height: float = 0.22
@export var sparkle_size: float = 0.17

@export_group("Clean water")
## Seconds a freshly cleaned cell takes to fade from murky to blue (spec: about 1 s).
@export_range(0.05, 10.0, 0.05) var clean_fade_time: float = 1.0
## How many times a second fading cells are redrawn (lower = cheaper).
@export_range(5.0, 144.0, 1.0) var clean_fade_updates: float = 30.0
## Big clears (Phase 6): when lots of cells empty at once, each one turns blue
## quickly but at its own moment (from a smooth noise pattern), so the clean
## water rolls across in waves with a foam edge instead of the whole area
## fading together (which made big white foam blotches).
## Cells emptied within a quarter second before the rolling kicks in.
@export_range(1, 1000, 1) var clean_roll_batch: int = 24
## Share of the fade each rolling cell takes to turn blue (smaller = sharper waves).
@export_range(0.05, 1.0, 0.01) var clean_roll_window: float = 0.28
## Size of the rolling pattern (cells per noise blob).
@export_range(1.0, 40.0, 0.5) var clean_roll_scale: float = 5.0
## Most sparkle rings started in one frame (a huge clear would flood the screen).
@export_range(0, 64) var cleaned_sparkles_per_frame: int = 6
