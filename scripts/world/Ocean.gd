class_name Ocean
extends MeshInstance3D
## The sea surface: one big procedural mesh that follows the camera.
##
## The mesh is dense in the middle (smooth waves up close) and gets coarser
## ring by ring out to the horizon (outer_radius), where fog hides the edge.
## It snaps to its own grid spacing as it follows the camera, so vertices never
## "swim" across the waves. All the looks live in shaders/ocean.gdshader.

const OCEAN_SHADER: Shader = preload("res://shaders/ocean.gdshader")
const FOAM_NOISE_SIZE: int = 512
const WARP_NOISE_SIZE: int = 256
## Step (in texels) used to measure the foam noise slope for even stroke widths.
const FOAM_SLOPE_STEP_TEXELS: float = 2.5

## Ripple rings that can be on the water at once (matches the shader's array).
const MAX_RIPPLES: int = 8
## Trash types the crust can show (matches the shader's arrays).
const MAX_CRUST_TYPES: int = 16
## Crust colors per trash type (matches the shader: crust_colors[type * 4 + k]).
const CRUST_PAINTS: int = 4

var def: OceanDef
var _material: ShaderMaterial
var _spacing: float = -1.0
var _ripples := PackedVector4Array()
var _next_ripple: int = 0


func setup(ocean_def: OceanDef, spacing: float, foam_detail: int) -> void:
	def = ocean_def
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # moved every frame in _process
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = OCEAN_SHADER
	_apply_look()
	material_override = _material
	set_quality(spacing, foam_detail)


## Rebuilds the mesh only if the vertex spacing actually changed.
func set_quality(spacing: float, foam_detail: int) -> void:
	_material.set_shader_parameter(&"foam_detail", foam_detail)
	if is_equal_approx(spacing, _spacing):
		return
	_spacing = spacing
	mesh = _build_mesh(spacing)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = cam.global_position
	global_position = Vector3(snappedf(p.x, _spacing), 0.0, snappedf(p.z, _spacing))


func _apply_look() -> void:
	var m := _material
	m.set_shader_parameter(&"color_near", def.color_near)
	m.set_shader_parameter(&"color_deep", def.color_deep)
	m.set_shader_parameter(&"color_crest", def.color_crest)
	m.set_shader_parameter(&"color_trough", def.color_trough)
	m.set_shader_parameter(&"near_distance", def.near_distance)
	m.set_shader_parameter(&"far_distance", def.far_distance)
	m.set_shader_parameter(&"crest_threshold", def.crest_threshold)
	m.set_shader_parameter(&"crest_strength", def.crest_strength)
	m.set_shader_parameter(&"trough_threshold", def.trough_threshold)
	m.set_shader_parameter(&"trough_strength", def.trough_strength)
	m.set_shader_parameter(&"band_fade_start", def.band_fade_start)
	m.set_shader_parameter(&"band_fade_end", def.band_fade_end)
	m.set_shader_parameter(&"amp_fade_start", def.amplitude_fade_start)
	m.set_shader_parameter(&"amp_fade_end", def.amplitude_fade_end)
	m.set_shader_parameter(&"foam_color", def.foam_color)
	m.set_shader_parameter(&"foam_tile_meters", def.foam_tile_meters)
	m.set_shader_parameter(&"foam_lift", Vector3(def.foam_lift.r, def.foam_lift.g, def.foam_lift.b))
	m.set_shader_parameter(&"foam_stroke_width", def.foam_stroke_width)
	m.set_shader_parameter(&"foam_layer_b_width_scale", def.foam_layer_b_width_scale)
	m.set_shader_parameter(&"foam_min_slope", def.foam_min_slope)
	m.set_shader_parameter(&"foam_slope_step", FOAM_SLOPE_STEP_TEXELS / float(FOAM_NOISE_SIZE))
	m.set_shader_parameter(&"foam_fleck_distance", def.foam_fleck_distance)
	m.set_shader_parameter(&"foam_warp_strength", def.foam_warp_strength)
	m.set_shader_parameter(&"foam_coverage", def.foam_coverage)
	m.set_shader_parameter(&"foam_fade_start", def.foam_fade_start)
	m.set_shader_parameter(&"foam_fade_end", def.foam_fade_end)
	m.set_shader_parameter(&"glint_color", def.glint_color)
	m.set_shader_parameter(&"glint_cells_per_meter", def.glint_cells_per_meter)
	m.set_shader_parameter(&"glint_chance", def.glint_chance)
	m.set_shader_parameter(&"glint_size", def.glint_size)
	m.set_shader_parameter(&"glint_twinkle_speed", def.glint_twinkle_speed)
	m.set_shader_parameter(&"glint_max_distance", def.glint_max_distance)
	m.set_shader_parameter(&"hull_foam_width", def.hull_foam_width)
	m.set_shader_parameter(&"hull_ripple_speed", def.hull_ripple_speed)
	m.set_shader_parameter(&"hull_ripple_reach", def.hull_ripple_reach)
	m.set_shader_parameter(&"bow_wave_width", def.bow_wave_width)
	m.set_shader_parameter(&"shore_band", def.shore_band)
	m.set_shader_parameter(&"shore_breathe", def.shore_breathe)
	m.set_shader_parameter(&"shore_breathe_speed", def.shore_breathe_speed)
	m.set_shader_parameter(&"shore_scallop", def.shore_scallop)
	m.set_shader_parameter(&"shore_line_level", def.shore_line_level)
	m.set_shader_parameter(&"shore_line_width", def.shore_line_width)
	m.set_shader_parameter(&"shore_ink", def.shore_ink)
	m.set_shader_parameter(&"foam_noise", _make_noise(FOAM_NOISE_SIZE, def.foam_noise_seed,
			def.foam_noise_frequency, 2))
	m.set_shader_parameter(&"warp_noise", _make_noise(WARP_NOISE_SIZE, def.foam_noise_seed + 101,
			3.0, 3))
	# Trash water, crust, ripples and the reach circle.
	m.set_shader_parameter(&"murk_near", def.murk_near)
	m.set_shader_parameter(&"murk_far", def.murk_far)
	m.set_shader_parameter(&"murk_swirl", def.murk_swirl)
	m.set_shader_parameter(&"murk_sheen", def.murk_sheen)
	m.set_shader_parameter(&"murk_min", def.murk_min)
	m.set_shader_parameter(&"murk_full_density",
			def.murk_full_pieces * float(TrashRenderer.DENSITY_SCALE) / 255.0)
	m.set_shader_parameter(&"crust_cell", def.crust_cell_size)
	m.set_shader_parameter(&"crust_coverage", def.crust_coverage)
	m.set_shader_parameter(&"crust_ink", def.crust_ink)
	m.set_shader_parameter(&"crust_min_pixels", def.crust_min_pixels)
	m.set_shader_parameter(&"ripple_time", def.ripple_time)
	m.set_shader_parameter(&"ripple_radius", def.ripple_radius)
	m.set_shader_parameter(&"ripple_color", def.ripple_color)
	m.set_shader_parameter(&"reach_color", def.reach_color)
	m.set_shader_parameter(&"reach_warn_color", def.reach_warn_color)
	_ripples.resize(MAX_RIPPLES)
	_ripples.fill(Vector4.ZERO)
	m.set_shader_parameter(&"ripples", _ripples)


## Hooks the trash grid up to the sea: the density texture, the colors of
## the far-away "crust" (4 paint jobs per trash type, so the distant carpet
## is as colorful as the pieces up close) and the odds of each type.
func set_trash(density: Texture2D, grid_size: int, types: Array[TrashType], dominant_share: float) -> void:
	var colors := PackedVector3Array()
	var cdf := PackedFloat32Array()
	var total: float = 0.0
	var mean := Vector3.ZERO
	for t: TrashType in types:
		total += maxf(t.rarity_weight, 0.0)
	var acc: float = 0.0
	for i: int in MAX_CRUST_TYPES:
		if i >= types.size():
			for _k: int in CRUST_PAINTS:
				colors.append(Vector3.ONE)
			cdf.append(1.0)
			continue
		var t: TrashType = types[i]
		var w: float = maxf(t.rarity_weight, 0.0) / maxf(total, 1e-6)
		acc += w
		cdf.append(acc)
		for k: int in CRUST_PAINTS:
			var c: Color = _crust_paint(t, k).srgb_to_linear()
			colors.append(Vector3(c.r, c.g, c.b))
			mean += Vector3(c.r, c.g, c.b) * (w / float(CRUST_PAINTS))
	_material.set_shader_parameter(&"trash_density", density)
	_material.set_shader_parameter(&"grid_texels", float(grid_size))
	_material.set_shader_parameter(&"crust_colors", colors)
	_material.set_shader_parameter(&"crust_cdf", cdf)
	_material.set_shader_parameter(&"crust_type_count", mini(types.size(), MAX_CRUST_TYPES))
	_material.set_shader_parameter(&"crust_dominant_share", dominant_share)
	_material.set_shader_parameter(&"crust_mean", mean)


## A toon ripple ring spreading from `where` (strength 1 = normal).
func add_ripple(where: Vector3, strength: float = 1.0) -> void:
	var start: float = fposmod(WaveMath.shader_time, World.WORLD_TIME_WRAP)
	_ripples[_next_ripple] = Vector4(where.x, where.z, start, strength)
	_next_ripple = (_next_ripple + 1) % MAX_RIPPLES
	_material.set_shader_parameter(&"ripples", _ripples)


## A seamless (tileable) noise texture, generated by Godot in a background thread.
func _make_noise(tex_size: int, noise_seed: int, features_per_tile: float, octaves: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = features_per_tile / float(tex_size)
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	var tex := NoiseTexture2D.new()
	tex.width = tex_size
	tex.height = tex_size
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.normalize = true
	tex.noise = noise
	return tex


## Grid coordinates along one axis: even spacing inside inner_radius, then
## rings that grow geometrically until outer_radius.
func _axis_coords(spacing: float) -> PackedFloat32Array:
	var inner_cells: int = maxi(ceili(def.inner_radius / spacing), 1)
	var half := PackedFloat32Array()
	for i: int in inner_cells + 1:
		half.append(float(i) * spacing)
	var r_inner: float = float(inner_cells) * spacing
	var rings: int = def.outer_rings
	var growth: float = _solve_growth(spacing, rings, maxf(def.outer_radius - r_inner, spacing))
	var x: float = r_inner
	var step_len: float = spacing
	for _i: int in rings:
		step_len *= growth
		x += step_len
		half.append(x)
	var coords := PackedFloat32Array()
	for i: int in range(half.size() - 1, 0, -1):
		coords.append(-half[i])
	coords.append_array(half)
	return coords


## Finds g so that spacing * (g + g^2 + ... + g^n) == distance.
static func _solve_growth(spacing: float, n: int, distance: float) -> float:
	var lo: float = 1.0001
	var hi: float = 4.0
	for _i: int in 60:
		var g: float = (lo + hi) * 0.5
		var total: float = spacing * g * (pow(g, n) - 1.0) / (g - 1.0)
		if total > distance:
			hi = g
		else:
			lo = g
	return (lo + hi) * 0.5


func _build_mesh(spacing: float) -> ArrayMesh:
	var coords: PackedFloat32Array = _axis_coords(spacing)
	var n: int = coords.size()
	var verts := PackedVector3Array()
	verts.resize(n * n)
	var normals := PackedVector3Array()
	normals.resize(n * n)
	for j: int in n:
		for i: int in n:
			verts[j * n + i] = Vector3(coords[i], 0.0, coords[j])
			normals[j * n + i] = Vector3.UP
	var indices := PackedInt32Array()
	indices.resize((n - 1) * (n - 1) * 6)
	var k: int = 0
	for j: int in n - 1:
		for i: int in n - 1:
			var a: int = j * n + i
			var b: int = a + 1
			var c: int = a + n
			var d: int = c + 1
			# Clockwise when seen from above = facing up in Godot.
			indices[k] = a
			indices[k + 1] = b
			indices[k + 2] = c
			indices[k + 3] = b
			indices[k + 4] = d
			indices[k + 5] = c
			k += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Waves move vertices up/down, so give culling a generous box.
	var r: float = def.outer_radius
	m.custom_aabb = AABB(Vector3(-r, -10.0, -r), Vector3(2.0 * r, 20.0, 2.0 * r))
	return m


## The crust color for paint job k of a trash type: its main color with a
## touch of its label/cap color. Jackpots keep their special crust color.
func _crust_paint(t: TrashType, k: int) -> Color:
	if t.is_jackpot or t.paint_primary.is_empty():
		return t.crust_color
	var prim: Color = t.paint_primary[k % t.paint_primary.size()]
	if t.paint_secondary.is_empty():
		return prim
	var sec: Color = t.paint_secondary[k % t.paint_secondary.size()]
	return prim.lerp(sec, def.crust_label_mix)
