class_name LightningStrikeEffect
extends Node3D

var target_position: Vector3 = Vector3.ZERO
var _lifetime: float = 0.38
var _time: float = 0.0
var _light: OmniLight3D
var _ring: MeshInstance3D
var _particles: CPUParticles3D
var _bolt_core: ImmediateMesh
var _bolt_glow: ImmediateMesh
var _core_mesh_inst: MeshInstance3D
var _glow_mesh_inst: MeshInstance3D

static func spawn(parent: Node, target_pos: Vector3) -> Node3D:
	var script_res = load("res://scripts/lightning_strike_effect.gd")
	var effect = script_res.new()
	effect.target_position = target_pos
	parent.add_child(effect)
	return effect

func _ready() -> void:
	global_position = target_position
	_build_lightning_bolt()
	_build_ground_shockwave()
	_build_sparks()
	_build_flash_light()

func _build_lightning_bolt() -> void:
	# Generate jagged bolt path points from high in the sky (Y = 16.0) to target ground (Y = 0.0)
	var points: Array[Vector3] = []
	var segments = 14
	var start_sky = Vector3(randf_range(-0.4, 0.4), 16.0, randf_range(-0.4, 0.4))
	points.append(start_sky)
	
	for i in range(1, segments):
		var frac = float(i) / float(segments)
		var p = start_sky.lerp(Vector3.ZERO, frac)
		# Jagged horizontal displacement that reduces near ground
		var jitter_mag = (1.0 - frac * 0.4) * 0.55
		p.x += randf_range(-jitter_mag, jitter_mag)
		p.z += randf_range(-jitter_mag, jitter_mag)
		points.append(p)
	points.append(Vector3.ZERO)
	
	# Generate cross-quad mesh for 3D visibility from any angle
	_bolt_core = _create_bolt_mesh(points, 0.075)
	_bolt_glow = _create_bolt_mesh(points, 0.22)
	
	# Inner blazing white core
	var mat_core = StandardMaterial3D.new()
	mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_core.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat_core.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mesh_inst = MeshInstance3D.new()
	_core_mesh_inst.mesh = _bolt_core
	_core_mesh_inst.material_override = mat_core
	add_child(_core_mesh_inst)
	
	# Outer glowing electric cyan / electric gold aura
	var mat_glow = StandardMaterial3D.new()
	mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_glow.albedo_color = Color(0.28, 0.85, 1.0, 0.85)
	mat_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mesh_inst = MeshInstance3D.new()
	_glow_mesh_inst.mesh = _bolt_glow
	_glow_mesh_inst.material_override = mat_glow
	add_child(_glow_mesh_inst)

func _create_bolt_mesh(pts: Array[Vector3], width: float) -> ImmediateMesh:
	var imesh = ImmediateMesh.new()
	imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	
	for i in range(pts.size() - 1):
		var p0 = pts[i]
		var p1 = pts[i + 1]
		
		# Plane A (X axis displacement)
		var off_a = Vector3(width, 0, 0)
		imesh.surface_add_vertex(p0 - off_a)
		imesh.surface_add_vertex(p0 + off_a)
		imesh.surface_add_vertex(p1 + off_a)
		
		imesh.surface_add_vertex(p0 - off_a)
		imesh.surface_add_vertex(p1 + off_a)
		imesh.surface_add_vertex(p1 - off_a)
		
		# Plane B (Z axis displacement for cross-section)
		var off_b = Vector3(0, 0, width)
		imesh.surface_add_vertex(p0 - off_b)
		imesh.surface_add_vertex(p0 + off_b)
		imesh.surface_add_vertex(p1 + off_b)
		
		imesh.surface_add_vertex(p0 - off_b)
		imesh.surface_add_vertex(p1 + off_b)
		imesh.surface_add_vertex(p1 - off_b)
		
	imesh.surface_end()
	return imesh

func _build_ground_shockwave() -> void:
	var torus = TorusMesh.new()
	torus.inner_radius = 0.15
	torus.outer_radius = 0.35
	torus.rings = 24
	torus.ring_segments = 12
	
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.35, 0.9, 1.0, 0.9)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = mat
	_ring.position = Vector3(0, 0.05, 0)
	add_child(_ring)

func _build_sparks() -> void:
	_particles = CPUParticles3D.new()
	_particles.amount = 32
	_particles.lifetime = 0.32
	_particles.one_shot = true
	_particles.explosiveness = 0.95
	_particles.direction = Vector3(0, 1, 0)
	_particles.spread = 80.0
	_particles.gravity = Vector3(0, -14.0, 0)
	_particles.initial_velocity_min = 4.5
	_particles.initial_velocity_max = 9.0
	
	var s_mesh = SphereMesh.new()
	s_mesh.radius = 0.03
	s_mesh.height = 0.06
	s_mesh.radial_segments = 4
	s_mesh.rings = 3
	
	var p_mat = StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_color = Color(1.0, 0.92, 0.45, 1.0)
	p_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s_mesh.material = p_mat
	
	_particles.mesh = s_mesh
	_particles.position = Vector3(0, 0.1, 0)
	add_child(_particles)
	_particles.emitting = true

func _build_flash_light() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(0.65, 0.92, 1.0)
	_light.light_energy = 4.8
	_light.omni_range = 9.5
	_light.omni_attenuation = 1.3
	_light.position = Vector3(0, 1.2, 0)
	add_child(_light)

func _process(delta: float) -> void:
	_time += delta
	var progress = _time / _lifetime
	
	# Rapid bolt fade out
	if progress > 0.4:
		var bolt_fade = 1.0 - ((progress - 0.4) / 0.6)
		if _core_mesh_inst and _core_mesh_inst.material_override:
			_core_mesh_inst.material_override.albedo_color.a = clampf(bolt_fade * 1.5, 0.0, 1.0)
		if _glow_mesh_inst and _glow_mesh_inst.material_override:
			_glow_mesh_inst.material_override.albedo_color.a = clampf(bolt_fade * 0.85, 0.0, 1.0)
	
	# Expanding ground shockwave ring
	if _ring:
		var scale_val = 1.0 + progress * 6.5 # Expands up to radius ~2.3m
		_ring.scale = Vector3(scale_val, 1.0, scale_val)
		if _ring.material_override:
			var ring_alpha = pow(1.0 - progress, 1.5) * 0.85
			_ring.material_override.albedo_color.a = ring_alpha
	
	# Light flash decay
	if _light:
		_light.light_energy = 4.8 * pow(1.0 - progress, 2.0)
		
	if _time >= _lifetime:
		queue_free()
