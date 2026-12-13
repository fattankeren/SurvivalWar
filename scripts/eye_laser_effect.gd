class_name EyeLaserEffect
extends Node3D

var left_beam_outer: MeshInstance3D
var left_beam_core: MeshInstance3D
var right_beam_outer: MeshInstance3D
var right_beam_core: MeshInstance3D

var left_flare: MeshInstance3D
var right_flare: MeshInstance3D
var impact_sparks: CPUParticles3D
var impact_light: OmniLight3D

var _timer: float = 0.0
const TOTAL_DURATION: float = 0.45

var _left_eye: Vector3
var _right_eye: Vector3
var _target_pos: Vector3
var _target_node: Node3D = null

func _ready() -> void:
	pass

static func create_laser(parent: Node, left_eye: Vector3, right_eye: Vector3, target: Vector3, target_enemy: Node3D = null) -> Node3D:
	var script = load("res://scripts/eye_laser_effect.gd") as GDScript
	var effect = script.new()
	parent.add_child(effect)
	effect._left_eye = left_eye
	effect._right_eye = right_eye
	effect._target_pos = target
	effect._target_node = target_enemy
	effect._build_laser_nodes()
	return effect

func _build_laser_nodes() -> void:
	# Shared glowing cyan outer aura material
	var mat_aura = StandardMaterial3D.new()
	mat_aura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_aura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_aura.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_aura.albedo_color = Color(0.25, 0.88, 1.0, 0.85)

	# Shared blinding white inner core material
	var mat_core = StandardMaterial3D.new()
	mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_core.albedo_color = Color(1.0, 1.0, 1.0, 1.0)

	# Build Left & Right Beams: balanced medium-sized laser beams
	left_beam_outer = _create_beam_mesh(mat_aura, 0.030, 0.040)
	left_beam_core = _create_beam_mesh(mat_core, 0.010, 0.014)
	right_beam_outer = _create_beam_mesh(mat_aura, 0.030, 0.040)
	right_beam_core = _create_beam_mesh(mat_core, 0.010, 0.014)

	add_child(left_beam_outer)
	add_child(left_beam_core)
	add_child(right_beam_outer)
	add_child(right_beam_core)

	# Muzzle Eye Flares: balanced ocular glow flares
	var sphere_mesh = SphereMesh.new()
	sphere_mesh.radius = 0.024
	sphere_mesh.height = 0.048
	sphere_mesh.material = mat_core

	left_flare = MeshInstance3D.new()
	left_flare.mesh = sphere_mesh
	add_child(left_flare)
	left_flare.global_position = _left_eye

	right_flare = MeshInstance3D.new()
	right_flare.mesh = sphere_mesh
	add_child(right_flare)
	right_flare.global_position = _right_eye

	# Impact illumination light
	impact_light = OmniLight3D.new()
	impact_light.light_color = Color(0.35, 0.85, 1.0)
	impact_light.light_energy = 2.4
	impact_light.omni_range = 3.5
	add_child(impact_light)
	impact_light.global_position = _target_pos

	# Impact plasma sparks
	impact_sparks = CPUParticles3D.new()
	impact_sparks.amount = 18
	impact_sparks.lifetime = 0.30
	impact_sparks.one_shot = true
	impact_sparks.explosiveness = 0.95
	impact_sparks.direction = Vector3(0.0, 0.6, 1.0)
	impact_sparks.spread = 65.0
	impact_sparks.gravity = Vector3(0, -8.0, 0)
	impact_sparks.initial_velocity_min = 2.2
	impact_sparks.initial_velocity_max = 4.8
	impact_sparks.scale_amount_min = 0.4
	impact_sparks.scale_amount_max = 1.0

	var spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.95)

	var s_mesh = SphereMesh.new()
	s_mesh.material = spark_mat
	s_mesh.radius = 0.020
	s_mesh.height = 0.040
	s_mesh.radial_segments = 4
	s_mesh.rings = 3
	impact_sparks.mesh = s_mesh

	add_child(impact_sparks)
	impact_sparks.global_position = _target_pos
	impact_sparks.emitting = true

	# Orient beams initially
	_update_beam_orientation(left_beam_outer, left_beam_core, _left_eye, _target_pos, 1.0)
	_update_beam_orientation(right_beam_outer, right_beam_core, _right_eye, _target_pos, 1.0)

func _create_beam_mesh(mat: Material, r_top: float, r_bottom: float) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bottom
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	cyl.material = mat
	mi.mesh = cyl
	return mi

func _update_beam_orientation(outer: MeshInstance3D, core: MeshInstance3D, eye_pos: Vector3, target: Vector3, alpha: float) -> void:
	var delta_vec: Vector3 = target - eye_pos
	var beam_len: float = delta_vec.length()
	if beam_len < 0.05:
		return

	var mid_point: Vector3 = (eye_pos + target) * 0.5
	var up_dir: Vector3 = delta_vec.normalized()
	
	# Cylinder mesh in Godot is aligned along Y axis by default.
	# Up vector is along delta_vec. We construct an orthonormal basis.
	var temp_axis = Vector3.FORWARD if abs(up_dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var side = up_dir.cross(temp_axis).normalized()
	var forward = side.cross(up_dir).normalized()
	
	# Set position at midpoint and basis with height = beam_len and width = alpha
	if outer and is_instance_valid(outer):
		outer.global_position = mid_point
		outer.global_transform.basis = Basis(side * alpha, up_dir * beam_len, forward * alpha)
		
	if core and is_instance_valid(core):
		core.global_position = mid_point
		core.global_transform.basis = Basis(side * alpha, up_dir * beam_len, forward * alpha)

func _process(delta: float) -> void:
	_timer += delta
	var progress = _timer / TOTAL_DURATION

	if progress >= 1.0:
		queue_free()
		return

	# If target enemy is still alive and moving, update target position dynamically
	if _target_node and is_instance_valid(_target_node):
		_target_pos = _target_node.global_position + Vector3(0.0, 1.25, 0.0)

	# Dynamic beam animation:
	# Rapid bloom in first 0.06s, sustained burn up to 0.32s, smooth fade-out to 0.45s
	var alpha_factor: float = 1.0
	if progress < 0.12:
		alpha_factor = progress / 0.12
	elif progress > 0.65:
		alpha_factor = (1.0 - progress) / 0.35

	# Subtle high-voltage jitter
	var jitter = (randf() - 0.5) * 0.005

	if left_beam_outer and is_instance_valid(left_beam_outer):
		_update_beam_orientation(left_beam_outer, left_beam_core, _left_eye, _target_pos + Vector3(jitter, jitter, 0.0), alpha_factor)

	if right_beam_outer and is_instance_valid(right_beam_outer):
		_update_beam_orientation(right_beam_outer, right_beam_core, _right_eye, _target_pos + Vector3(-jitter, jitter, 0.0), alpha_factor)

	if left_flare and is_instance_valid(left_flare):
		left_flare.global_position = _left_eye
		left_flare.scale = Vector3.ONE * (alpha_factor * 1.0)

	if right_flare and is_instance_valid(right_flare):
		right_flare.global_position = _right_eye
		right_flare.scale = Vector3.ONE * (alpha_factor * 1.0)

	if impact_light and is_instance_valid(impact_light):
		impact_light.global_position = _target_pos
		impact_light.light_energy = 2.4 * alpha_factor
