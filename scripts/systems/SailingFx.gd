class_name SailingFx
extends Node3D
## Everything that makes SAILING look and feel good (spec section 9):
##   * the wake: two white foam lines spreading out behind the boat in a V,
##     with a churned stripe between them (drawn by shaders/wake.gdshader)
##   * bow spray: droplets flicking off the bow at speed
##   * the BUMP when the boat runs into trash: a splash, a jolt of the boat,
##     a camera kick and a ring of bobbing trash
##   * star bursts where water turns clean (shaders/clean_sparkle.gdshader)
##
## Nothing here is created or freed while you play: the wake is one fixed
## strip mesh whose shape lives in a small number array, the spray is a pool
## of droplets, and the stars are a pool of camera-facing quads.

## Wake points kept (newest first). Must match TRAIL_POINTS in wake.gdshader.
const TRAIL_POINTS: int = 48
## Ribbons in the wake: left foam line, middle wash, right foam line.
const RIBBONS: int = 3
const SPRAY_POOL: int = 64
const STAR_POOL: int = 192
## Bow spray starts this far to each side of the bow tip (m).
const SPRAY_SIDE_OFFSET: float = 0.16
## A wake point this far from the last one means the boat was teleported.
const TELEPORT_DISTANCE: float = 3.0
const WAKE_SHADER: Shader = preload("res://shaders/wake.gdshader")
const STAR_SHADER: Shader = preload("res://shaders/clean_sparkle.gdshader")
const ZERO_XFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var def: SailingDef
var boat: Boat
var juice: Juice
var view: FirstPersonCamera
var rig: CameraRig

## Seconds since the game started (only runs while playing). The wake and
## the stars are timed with it.
var _clock: float = 0.0
## Ploughing hops we may still play this moment (refills plough_hops_per_second).
var _hops: float = 0.0

# Wake
var _wake: MeshInstance3D
var _wake_mat: ShaderMaterial
var _trail := PackedVector4Array()
var _trail_strength := PackedFloat32Array()
var _wake_visible_until: float = -1.0

# Spray
var _spray: MultiMeshInstance3D
var _spray_pos := PackedVector3Array()
var _spray_vel := PackedVector3Array()
var _spray_age := PackedFloat32Array()
var _spray_alive: int = 0
var _spray_next: int = 0
var _spray_due: float = 0.0
var _rng := RandomNumberGenerator.new()

# Bumps
var _bump_cooldown: float = 0.0
var _push_age: float = 1000.0
var _push_at := Vector2.ZERO
var _push_height: float = 0.0

# Clean-water stars
var _stars: MultiMesh
var _star_mat: ShaderMaterial
var _star_next: int = 0
var _stars_until: float = -1.0


func setup(sailing_def: SailingDef, the_boat: Boat, the_juice: Juice, renderer: TrashRenderer,
		the_view: FirstPersonCamera, the_rig: CameraRig) -> void:
	def = sailing_def
	boat = the_boat
	juice = the_juice
	view = the_view
	rig = the_rig
	name = "SailingFx"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Run after the boat has published where it is this frame.
	process_priority = 10
	_rng.seed = 11
	_build_wake()
	_build_spray()
	_build_stars()
	RenderingServer.global_shader_parameter_set(&"trash_push_shape",
			Vector4(def.wobble_radius, def.wobble_time, def.pass_radius, def.pass_bob))
	EventBus.boat_bumped.connect(_on_boat_bumped)
	renderer.water_cleaned.connect(_on_water_cleaned)
	renderer.piece_shoved.connect(_on_piece_shoved)


func _process(delta: float) -> void:
	_clock += delta
	_hops = minf(_hops + juice.feel.plough_hops_per_second * delta, juice.feel.plough_hops_per_second * 0.2)
	var bt: Transform3D = boat.get_global_transform_interpolated()
	var heading: float = LookMath.heading_of(bt.basis)
	_update_wake(bt.origin, heading)
	_update_spray(delta, bt.origin, heading)
	_update_push(delta)
	if _clock <= _stars_until:
		_star_mat.set_shader_parameter(&"now", _clock)


# =============================================================================
# Wake
# =============================================================================

func _build_wake() -> void:
	# A strip of vertices per ribbon. Each vertex only says which trail point,
	# which ribbon and which edge it is (x, y, z); the shader does the rest.
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for r: int in RIBBONS:
		var base: int = verts.size()
		for i: int in TRAIL_POINTS:
			verts.append(Vector3(i, r, 0.0))
			verts.append(Vector3(i, r, 1.0))
		for i: int in TRAIL_POINTS - 1:
			var a: int = base + i * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The shader moves the vertices anywhere on the sea: never cull it.
	mesh.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	_wake_mat = ShaderMaterial.new()
	_wake_mat.shader = WAKE_SHADER
	_wake_mat.set_shader_parameter(&"life", def.wake_life)
	_wake_mat.set_shader_parameter(&"start_width", def.wake_start_width)
	_wake_mat.set_shader_parameter(&"spread", def.wake_spread)
	_wake_mat.set_shader_parameter(&"line_width", def.wake_line_width)
	_wake = MeshInstance3D.new()
	_wake.name = "Wake"
	_wake.mesh = mesh
	_wake.material_override = _wake_mat
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_wake)
	_trail.resize(TRAIL_POINTS)
	_trail_strength.resize(TRAIL_POINTS)
	reset_wake()


## Forgets the wake (the boat was moved somewhere new).
func reset_wake() -> void:
	_trail.fill(Vector4(0.0, 0.0, 0.0, -1000.0))
	_trail_strength.fill(0.0)
	_wake_visible_until = -1.0


func _update_wake(origin: Vector3, heading: float) -> void:
	var back := Vector2(sin(heading), cos(heading))
	var stern := Vector2(origin.x, origin.z) + back * boat.boat_def.waterline_half_length
	var strength: float = clampf(absf(boat.forward_speed()) / maxf(def.wake_full_speed, 0.01), 0.0, 1.0)
	var last: Vector4 = _trail[1]
	var from_last: float = stern.distance_to(Vector2(last.x, last.y))
	if last.w > -1.0 and from_last > TELEPORT_DISTANCE:
		reset_wake()
		last = _trail[1]
	# Point 0 rides with the stern; every `wake_spacing` meters it leaves a
	# copy behind (everything older shifts down one slot, the oldest drops off).
	if last.w <= -1.0 or from_last >= def.wake_spacing:
		for i: int in range(TRAIL_POINTS - 1, 1, -1):
			_trail[i] = _trail[i - 1]
			_trail_strength[i] = _trail_strength[i - 1]
		_trail[1] = Vector4(stern.x, stern.y, heading, _clock)
		_trail_strength[1] = strength
	_trail[0] = Vector4(stern.x, stern.y, heading, _clock)
	_trail_strength[0] = strength
	if strength > 0.001:
		_wake_visible_until = _clock + def.wake_life
	# Nothing to draw: skip the upload (and the whole draw call).
	_wake.visible = _clock <= _wake_visible_until
	if _wake.visible:
		_wake_mat.set_shader_parameter(&"trail", _trail)
		_wake_mat.set_shader_parameter(&"trail_strength", _trail_strength)
		_wake_mat.set_shader_parameter(&"now", _clock)


# =============================================================================
# Bow spray
# =============================================================================

func _build_spray() -> void:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE, 3, 6, Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kit.commit()
	mm.instance_count = SPRAY_POOL
	for k: int in SPRAY_POOL:
		mm.set_instance_transform(k, ZERO_XFORM)
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	_spray = MultiMeshInstance3D.new()
	_spray.name = "BowSpray"
	_spray.multimesh = mm
	_spray.material_override = ToonMaterials.toon_plain()
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_spray)
	_spray_pos.resize(SPRAY_POOL)
	_spray_vel.resize(SPRAY_POOL)
	_spray_age.resize(SPRAY_POOL)
	_spray_age.fill(INF)


func _update_spray(delta: float, origin: Vector3, heading: float) -> void:
	var d: BoatDef = boat.boat_def
	var speed: float = boat.forward_speed()
	var share: float = clampf((speed - def.spray_min_speed) / maxf(d.max_speed - def.spray_min_speed, 0.01), 0.0, 1.0)
	_spray_due += def.spray_rate * share * delta
	if share <= 0.0:
		_spray_due = 0.0
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var right := Vector3(cos(heading), 0.0, -sin(heading))
	while _spray_due >= 1.0:
		_spray_due -= 1.0
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		# Just outside the hull at the bow, so no droplet starts inside the boat.
		var at: Vector3 = origin + fwd * d.waterline_half_length + right * side * SPRAY_SIDE_OFFSET
		at.y = WaveMath.height_at(at.x, at.z, WaveMath.shader_time) + 0.08
		var k: int = _spray_next
		_spray_next = (_spray_next + 1) % SPRAY_POOL
		if _spray_age[k] >= def.spray_life:
			_spray_alive += 1
		_spray_pos[k] = at
		_spray_vel[k] = right * side * def.spray_side_speed * _rng.randf_range(0.5, 1.0) * (0.5 + share) \
				+ Vector3.UP * def.spray_up_speed * _rng.randf_range(0.6, 1.0) * (0.4 + share * 0.6) \
				+ fwd * speed * 0.95
		_spray_age[k] = 0.0
	if _spray_alive <= 0:
		return
	var mm: MultiMesh = _spray.multimesh
	for k: int in SPRAY_POOL:
		var age: float = _spray_age[k]
		if age >= def.spray_life:
			continue
		age += delta
		_spray_age[k] = age
		if age >= def.spray_life:
			_spray_alive -= 1
			mm.set_instance_transform(k, ZERO_XFORM)
			continue
		var v: Vector3 = _spray_vel[k]
		v.y -= def.spray_gravity * delta
		_spray_vel[k] = v
		var p: Vector3 = _spray_pos[k] + v * delta
		_spray_pos[k] = p
		var s: float = def.spray_size * (1.0 - age / def.spray_life * 0.7)
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s, s * 1.3, s)), p))


# =============================================================================
# Bumps
# =============================================================================

## A ring of bobbing spreads out through the trash from `where` (bumps,
## depth charges). `height` = how high the trash bobs (m).
func push_ring(where: Vector3, height: float) -> void:
	_push_at = Vector2(where.x, where.z)
	_push_height = height
	_push_age = 0.0


func _on_boat_bumped(where: Vector3, strength: float) -> void:
	if _bump_cooldown > 0.0:
		return
	_bump_cooldown = def.bump_cooldown
	# Even a slow bump should be felt a little.
	var s: float = clampf(strength, 0.3, 1.0)
	var at := Vector3(where.x, WaveMath.height_at(where.x, where.z, WaveMath.shader_time), where.z)
	juice.splash(at, def.bump_splash * s)
	# A toon impact flash and a puff of spray where the hull hit.
	if juice.fx != null:
		juice.fx.flash(at + Vector3.UP * 0.3, def.bump_flash * s)
		juice.fx.smoke(at + Vector3.UP * 0.2, ToonFx.Smoke.STEAM, 3, 0.35 * s, 0.7, 1.2, 0.4, 0.2)
	boat.jolt(where, def.bump_kick * s)
	if view.is_active():
		view.kick(def.bump_kick * s * 0.5)
	else:
		rig.shake(def.bump_shake * s)
	# A ring of bobbing spreads out through the trash from the impact.
	_push_at = Vector2(where.x, where.z)
	_push_height = def.wobble_height * s
	_push_age = 0.0


func _update_push(delta: float) -> void:
	_bump_cooldown = maxf(_bump_cooldown - delta, 0.0)
	if _push_age > def.wobble_time:
		return
	_push_age += delta
	# Past its time, the shader skips the ring entirely.
	var age: float = _push_age if _push_age <= def.wobble_time else 1000.0
	RenderingServer.global_shader_parameter_set(&"trash_push",
			Vector4(_push_at.x, _push_at.y, age, _push_height))


# =============================================================================
# Clean-water stars
# =============================================================================

func _build_stars() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = STAR_SHADER
	_star_mat.set_shader_parameter(&"life", def.sparkle_life)
	quad.material = _star_mat
	_stars = MultiMesh.new()
	_stars.transform_format = MultiMesh.TRANSFORM_3D
	_stars.use_custom_data = true
	_stars.mesh = quad
	_stars.instance_count = STAR_POOL
	for k: int in STAR_POOL:
		_stars.set_instance_transform(k, Transform3D.IDENTITY)
		_stars.set_instance_custom_data(k, Color(-1000.0, 0.0, 0.0, 0.0))
	_stars.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CleanWaterStars"
	mmi.multimesh = _stars
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


## Ploughing: some of the shoved pieces visibly hop aside.
func _on_piece_shoved(from: Vector3, to: Vector3, type_index: int, paint: float, seed_value: float,
		piece_scale: float) -> void:
	if _hops < 1.0 or juice.free_flights() <= juice.feel.plough_hop_reserve:
		return
	_hops -= 1.0
	juice.launch_hop(type_index, paint, seed_value, piece_scale, from, to)


func _on_water_cleaned(where: Vector3) -> void:
	var n: int = def.sparkle_stars
	var turn: float = _rng.randf() * TAU
	for i: int in n:
		var k: int = _star_next
		_star_next = (_star_next + 1) % STAR_POOL
		var ang: float = turn + TAU * (float(i) + _rng.randf() * 0.5) / float(maxi(n, 1))
		_stars.set_instance_transform(k, Transform3D(Basis.IDENTITY, where))
		_stars.set_instance_custom_data(k, Color(_clock + _rng.randf() * 0.12, ang,
				def.sparkle_spread * _rng.randf_range(0.6, 1.0), _rng.randf_range(0.7, 1.25)))
	_stars_until = _clock + def.sparkle_life + 0.2
	_star_mat.set_shader_parameter(&"now", _clock)
