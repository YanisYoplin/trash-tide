class_name Boat
extends Node3D
## The player's boat.
##
## Phase 0: it floats. Every physics tick it samples the water height under
## its bow, stern and both sides (WaveMath, the same math the ocean shader
## uses), then springs toward that height and tilt. Physics interpolation
## smooths it to any frame rate. Sailing arrives in Phase 2.

@export var boat_def: BoatDef

var heading: float = 0.0 ## Compass heading in radians (0 = bow toward -Z).

var _mesh_instance: MeshInstance3D
var _heave: float = 0.0
var _heave_vel: float = 0.0
var _pitch: float = 0.0
var _pitch_vel: float = 0.0
var _roll: float = 0.0
var _roll_vel: float = 0.0


func _ready() -> void:
	add_to_group(&"player_boat")
	if boat_def == null:
		boat_def = BoatDef.new()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "Model"
	_mesh_instance.mesh = BoatModels.build(boat_def.model_builder)
	_mesh_instance.material_override = ToonMaterials.toon_outlined()
	add_child(_mesh_instance)
	RenderingServer.global_shader_parameter_set(&"boat_hull",
			Vector4(boat_def.waterline_half_width, boat_def.waterline_half_length,
				boat_def.waterline_bow_pinch, boat_def.waterline_center_offset))
	# Start already sitting on the water (no spring "drop" on frame one).
	_heave = WaveMath.height_at(global_position.x, global_position.z, WaveMath.sim_time) + boat_def.waterline_offset
	_apply_transform()
	reset_physics_interpolation()
	EventBus.boat_changed.emit(boat_def)


func _physics_process(delta: float) -> void:
	var t: float = WaveMath.sim_time
	var d: BoatDef = boat_def
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var right := Vector3(cos(heading), 0.0, -sin(heading))
	var p: Vector3 = global_position
	var reach_l: float = d.hull_half_length * 0.8
	var reach_w: float = d.hull_half_width * 0.9
	var h_bow: float = WaveMath.height_at(p.x + fwd.x * reach_l, p.z + fwd.z * reach_l, t)
	var h_stern: float = WaveMath.height_at(p.x - fwd.x * reach_l, p.z - fwd.z * reach_l, t)
	var h_star: float = WaveMath.height_at(p.x + right.x * reach_w, p.z + right.z * reach_w, t)
	var h_port: float = WaveMath.height_at(p.x - right.x * reach_w, p.z - right.z * reach_w, t)

	var target_heave: float = (h_bow + h_stern + h_star + h_port) * 0.25 + d.waterline_offset
	var max_tilt: float = deg_to_rad(d.max_tilt_deg)
	var rock: float = deg_to_rad(d.idle_rock_deg)
	var target_pitch: float = atan2(h_bow - h_stern, reach_l * 2.0) * d.pitch_scale + sin(t * 0.73) * rock * 0.5
	var target_roll: float = atan2(h_star - h_port, reach_w * 2.0) * d.roll_scale + sin(t * 0.91 + 1.7) * rock
	target_pitch = clampf(target_pitch, -max_tilt, max_tilt)
	target_roll = clampf(target_roll, -max_tilt, max_tilt)

	var s: Vector2 = _spring(_heave, _heave_vel, target_heave, d.heave_frequency, d.damping_ratio, delta)
	_heave = s.x
	_heave_vel = s.y
	s = _spring(_pitch, _pitch_vel, target_pitch, d.tilt_frequency, d.damping_ratio, delta)
	_pitch = s.x
	_pitch_vel = s.y
	s = _spring(_roll, _roll_vel, target_roll, d.tilt_frequency, d.damping_ratio, delta)
	_roll = s.x
	_roll_vel = s.y
	_apply_transform()


func _process(_delta: float) -> void:
	# Tell the ocean shader where the hull is (for the foam ring), using the
	# same smoothed transform that is drawn this frame.
	var gt: Transform3D = get_global_transform_interpolated()
	RenderingServer.global_shader_parameter_set(&"boat_pose",
			Vector4(gt.origin.x, gt.origin.z, heading, 1.0))


func _apply_transform() -> void:
	var b := Basis.from_euler(Vector3(_pitch, heading, _roll), EULER_ORDER_YXZ)
	global_transform = Transform3D(b, Vector3(global_position.x, _heave, global_position.z))


## One step of a damped spring. Returns (new position, new velocity).
static func _spring(x: float, v: float, target: float, frequency: float, damping: float, dt: float) -> Vector2:
	var omega: float = TAU * frequency * 0.25
	var accel: float = omega * omega * (target - x) - 2.0 * damping * omega * v
	var nv: float = v + accel * dt
	return Vector2(x + nv * dt, nv)
