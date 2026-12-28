extends Resource
## The shop sets capacity, range and reload. These numbers control how the
## passive bow wave travels and how often it looks ahead on empty water.

@export var base_range: float = 18.0
@export var base_reload: float = 6.0
@export var retry_seconds: float = 0.2
@export var min_throttle: float = 0.05
@export var metres_per_second: float = 36.0
## Even a short, capacity-limited burst should be visible at the bow.
@export var min_travel_seconds: float = 0.4
@export var splash_strength: float = 1.6
