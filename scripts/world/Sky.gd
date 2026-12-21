class_name SkyDome
extends Node3D
## The sky: builds the sky shader material (gradient, sun, horizon cloud bank)
## and a MultiMesh of puffy billboard clouds with spiral-curl ends that drift
## with the wind and wrap around the camera forever.
## (Named SkyDome because Godot already has a built-in class called "Sky".)

const SKY_SHADER: Shader = preload("res://shaders/sky.gdshader")
const CLOUD_SHADER: Shader = preload("res://shaders/cloud_billboard.gdshader")
## Horizon bank drift speed in radians per second at wind strength 1.
const BANK_DRIFT_BACK: float = 0.0016
const BANK_DRIFT_FRONT: float = 0.0028

var look: WorldLook
var sky_material: ShaderMaterial
var _clouds: MultiMeshInstance3D
var _cloud_material: ShaderMaterial
var _cloud_count: int = -1
var _drift_x: float = 0.0
var _drift_z: float = 0.0
var _bank_back: float = 0.0
var _bank_front: float = 0.0


func setup(world_look: WorldLook, cloud_count: int) -> void:
	look = world_look
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter(&"zenith_color", look.sky_zenith)
	sky_material.set_shader_parameter(&"mid_color", look.sky_mid)
	sky_material.set_shader_parameter(&"horizon_color", look.sky_horizon)
	sky_material.set_shader_parameter(&"mid_height", look.sky_mid_height)
	sky_material.set_shader_parameter(&"sun_disc_color", look.sun_disc_color)
	sky_material.set_shader_parameter(&"sun_disc_size", deg_to_rad(look.sun_disc_size_deg))
	sky_material.set_shader_parameter(&"halo_inner_color", look.sun_halo_inner_color)
	sky_material.set_shader_parameter(&"halo_inner_size", deg_to_rad(look.sun_halo_inner_deg))
	sky_material.set_shader_parameter(&"halo_outer_color", look.sun_halo_outer_color)
	sky_material.set_shader_parameter(&"halo_outer_size", deg_to_rad(look.sun_halo_outer_deg))
	sky_material.set_shader_parameter(&"cloud_color", look.cloud_color)
	sky_material.set_shader_parameter(&"cloud_shade_color", look.cloud_shade_color)
	sky_material.set_shader_parameter(&"cloud_edge_color", look.cloud_edge_color)
	sky_material.set_shader_parameter(&"bank_height", deg_to_rad(look.horizon_cloud_height_deg))
	sky_material.set_shader_parameter(&"back_layer_tint", look.horizon_back_layer_tint)
	sky_material.set_shader_parameter(&"sun_direction", DayMath.direction(look.sun_elevation_deg, look.sun_azimuth_deg))

	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = CLOUD_SHADER
	_cloud_material.set_shader_parameter(&"cloud_color", look.cloud_color)
	_cloud_material.set_shader_parameter(&"shade_color", look.cloud_shade_color)
	_cloud_material.set_shader_parameter(&"edge_color", look.cloud_edge_color)
	_cloud_material.set_shader_parameter(&"haze_color", look.fog_color)
	_cloud_material.set_shader_parameter(&"wrap_radius", look.cloud_radius_max)

	_clouds = MultiMeshInstance3D.new()
	_clouds.name = "Clouds"
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_clouds.material_override = _cloud_material
	# The shader moves clouds around the camera, so never frustum-cull the batch.
	var r: float = look.cloud_radius_max * 3.0
	_clouds.custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(2.0 * r, 2.0 * r, 2.0 * r))
	add_child(_clouds)
	set_cloud_count(cloud_count)


## The day/night cycle (Phase 6) recolors the sky and the clouds and moves the
## sun and moon. `sun_dir` / `moon_dir` point toward them (may be below the horizon).
func apply_look(d: DayLook, sun_dir: Vector3, moon_dir: Vector3) -> void:
	sky_material.set_shader_parameter(&"zenith_color", d.sky_zenith)
	sky_material.set_shader_parameter(&"mid_color", d.sky_mid)
	sky_material.set_shader_parameter(&"horizon_color", d.sky_horizon)
	sky_material.set_shader_parameter(&"sun_disc_color", d.sun_disc_color)
	sky_material.set_shader_parameter(&"halo_inner_color", d.sun_halo_inner_color)
	sky_material.set_shader_parameter(&"halo_outer_color", d.sun_halo_outer_color)
	sky_material.set_shader_parameter(&"sun_size_scale", d.sun_size_scale)
	sky_material.set_shader_parameter(&"sun_direction", sun_dir)
	sky_material.set_shader_parameter(&"moon_direction", moon_dir)
	sky_material.set_shader_parameter(&"moon_amount", d.moon_amount)
	sky_material.set_shader_parameter(&"star_amount", d.star_amount)
	sky_material.set_shader_parameter(&"cloud_color", d.cloud_color)
	sky_material.set_shader_parameter(&"cloud_shade_color", d.cloud_shade_color)
	sky_material.set_shader_parameter(&"cloud_edge_color", d.cloud_edge_color)
	_cloud_material.set_shader_parameter(&"cloud_color", d.cloud_color)
	_cloud_material.set_shader_parameter(&"shade_color", d.cloud_shade_color)
	_cloud_material.set_shader_parameter(&"edge_color", d.cloud_edge_color)
	_cloud_material.set_shader_parameter(&"haze_color", d.fog_color)


func set_cloud_count(count: int) -> void:
	if count == _cloud_count:
		return
	_cloud_count = count
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = look.cloud_seed
	for i: int in count:
		var ang: float = rng.randf() * TAU
		# sqrt() spreads clouds evenly over the ring's area.
		var rad: float = sqrt(rng.randf_range(
				look.cloud_radius_min * look.cloud_radius_min,
				look.cloud_radius_max * look.cloud_radius_max))
		var alt: float = rng.randf_range(look.cloud_altitude_min, look.cloud_altitude_max)
		var width: float = rng.randf_range(look.cloud_width_min, look.cloud_width_max)
		var aspect: float = rng.randf_range(look.cloud_aspect_min, look.cloud_aspect_max)
		var height: float = width / aspect
		var xf := Transform3D(Basis.from_scale(Vector3(width, height, 1.0)),
				Vector3(cos(ang) * rad, alt, sin(ang) * rad))
		mm.set_instance_transform(i, xf)
		mm.set_instance_custom_data(i, Color(rng.randf() * 100.0, rng.randf(), rng.randf(), aspect))
	_clouds.multimesh = mm
	_clouds.visible = count > 0


## Called every frame by World with the wind vector (world XZ, m/s).
func advance(delta: float, wind_velocity: Vector2, wind_strength: float) -> void:
	var wrap_len: float = look.cloud_radius_max * 2.0
	_drift_x = fposmod(_drift_x + wind_velocity.x * delta, wrap_len)
	_drift_z = fposmod(_drift_z + wind_velocity.y * delta, wrap_len)
	_cloud_material.set_shader_parameter(&"drift_offset", Vector2(_drift_x, _drift_z))
	_bank_back = fposmod(_bank_back + BANK_DRIFT_BACK * wind_strength * delta, TAU)
	_bank_front = fposmod(_bank_front + BANK_DRIFT_FRONT * wind_strength * delta, TAU)
	RenderingServer.global_shader_parameter_set(&"sky_drift", Vector2(_bank_back, _bank_front))
