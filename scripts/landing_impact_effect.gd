class_name LandingImpactEffect
extends Node3D

var _lifetime: float = 0.42
var _time: float = 0.0
var _ring: MeshInstance3D
var _particles: CPUParticles3D
var _light: OmniLight3D

static func spawn(parent: Node, pos: Vector3) -> Node3D:
	var script_res = load("res://scripts/landing_impact_effect.gd")
	var effect = script_res.new()
	effect.position = pos
	parent.add_child(effect)
	return effect

func _ready() -> void:
	# Expanding golden-blue shockwave ring
	var torus = TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.45
	torus.rings = 24
	torus.ring_segments = 12
	
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3, 0.9)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = mat
	_ring.position = Vector3(0, 0.04, 0)
	add_child(_ring)
	
	# Radial spark/dust explosion
	_particles = CPUParticles3D.new()
	_particles.amount = 28
	_particles.lifetime = 0.38
	_particles.one_shot = true
	_particles.explosiveness = 0.95
	_particles.direction = Vector3(0, 0.7, 0)
	_particles.spread = 85.0
	_particles.gravity = Vector3(0, -9.8, 0)
	_particles.initial_velocity_min = 3.5
	_particles.initial_velocity_max = 6.5
	
	var s_mesh = SphereMesh.new()
	s_mesh.radius = 0.035
	s_mesh.height = 0.07
	s_mesh.radial_segments = 4
	s_mesh.rings = 3
	
	var p_mat = StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_color = Color(0.4, 0.85, 1.0, 0.9)
	p_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s_mesh.material = p_mat
	
	_particles.mesh = s_mesh
	_particles.position = Vector3(0, 0.08, 0)
	add_child(_particles)
	_particles.emitting = true
	
	# Light burst
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.9, 0.5)
	_light.light_energy = 3.2
	_light.omni_range = 6.0
	_light.position = Vector3(0, 0.6, 0)
	add_child(_light)

func _process(delta: float) -> void:
	_time += delta
	var progress = _time / _lifetime
	
	if _ring:
		var scale_val = 1.0 + progress * 5.0
		_ring.scale = Vector3(scale_val, 1.0, scale_val)
		if _ring.material_override:
			_ring.material_override.albedo_color.a = pow(1.0 - progress, 1.4) * 0.9
			
	if _light:
		_light.light_energy = 3.2 * (1.0 - progress)
		
	if _time >= _lifetime:
		queue_free()
