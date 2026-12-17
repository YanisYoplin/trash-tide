class_name WaveDef
extends Resource
## One Gerstner wave. The ocean sums up to 4 of these (see OceanDef.waves).
## The CPU (boat buoyancy) and the GPU (ocean / trash shaders) use the exact
## same numbers, so everything bobs together.

## Compass direction the wave travels toward, in degrees (0 = toward -Z / "north").
@export_range(-180.0, 180.0, 1.0) var direction_degrees: float = 0.0
## Distance between two crests, in meters.
@export_range(0.5, 200.0, 0.1) var wavelength: float = 20.0
## Crest height above the calm water line, in meters.
@export_range(0.0, 2.0, 0.005) var amplitude: float = 0.2
## 0 = round rolling sine wave, 1 = sharp peaky crest.
@export_range(0.0, 1.0, 0.01) var steepness: float = 0.5
