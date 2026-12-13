extends Node3D

## Live broken power line: the node sits at the severed cable end. It throws spark showers at random
## intervals with a jagged electric arc to the ground, a blue-white flash, sparks skittering on the
## ground, and keeps a small fire + smoke burning where the arc lands.
## Everything is built in code so scenes only need this script on an empty Node3D.

@export var ground_point: Vector3 = Vector3(0.0, -1.6, 0.0) ## where the arc hits, relative to this node
@export var min_gap: float = 0.7
@export var max_gap: float = 2.4
@export var with_fire: bool = true
@export var sound_radius: float = 14.0

var _shower: CPUParticles3D
var _skitter: CPUParticles3D
var _flash: OmniLight3D
var _glow: OmniLight3D
var _arc: MeshInstance3D
var _arc_mesh: ImmediateMesh
var _arc_mat: StandardMaterial3D
var _timer: float = 0.0
var _burst: float = 0.0
var _t: float = 0.0

func _ready() -> void:
	# Build once the whole tile has finished entering the scene tree (particles need a valid transform)
	_build.call_deferred()

func _build() -> void:
	_timer = randf_range(0.1, max_gap)
	_shower = _make_particles(44, 0.6, Vector3(0, -0.2, 0), 70.0, 2.5, 6.5, Vector3(0, -14, 0), 0.02, Color(1.0, 0.97, 0.8), Color(1.0, 0.5, 0.12), true)
	add_child(_shower)
	_skitter = _make_particles(26, 0.45, Vector3(0, 0.15, 0), 85.0, 1.5, 3.5, Vector3(0, -6, 0), 0.016, Color(1.0, 0.88, 0.45), Color(1.0, 0.3, 0.05), true)
	_skitter.position = ground_point + Vector3(0, 0.03, 0)
	add_child(_skitter)

	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.72, 0.85, 1.0)
	_flash.light_energy = 0.0
	_flash.omni_range = 9.0
	add_child(_flash)

	_arc_mesh = ImmediateMesh.new()
	_arc_mat = StandardMaterial3D.new()
	_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat.albedo_color = Color(1, 1, 1)
	_arc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arc_mat.vertex_color_use_as_albedo = true
	_arc = MeshInstance3D.new()
	_arc.mesh = _arc_mesh
	_arc.material_override = _arc_mat
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arc)

	if with_fire:
		var fire := _make_particles(22, 0.7, Vector3(0, 1, 0), 18.0, 0.4, 1.0, Vector3(0, 1.2, 0), 0.07, Color(1.0, 0.8, 0.35, 0.9), Color(0.7, 0.12, 0.02, 0.0))
		fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fire.emission_sphere_radius = 0.18
		fire.explosiveness = 0.0
		fire.position = ground_point + Vector3(0, 0.05, 0)
		add_child(fire)
		fire.emitting = true # only after entering the tree
		var smoke := _make_particles(14, 3.0, Vector3(0, 1, 0), 12.0, 0.5, 0.9, Vector3(0.25, 0.4, 0), 0.18, Color(0.18, 0.17, 0.16, 0.5), Color(0.3, 0.3, 0.3, 0.0))
		smoke.explosiveness = 0.0
		smoke.scale_amount_max = 3.0
		smoke.position = ground_point + Vector3(0, 0.4, 0)
		add_child(smoke)
		smoke.emitting = true
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.55, 0.2)
		_glow.light_energy = 1.2
		_glow.omni_range = 4.0
		_glow.position = ground_point + Vector3(0, 0.4, 0)
		add_child(_glow)

func _make_particles(amount: int, life: float, dir: Vector3, spread: float, vmin: float, vmax: float, grav: Vector3, size: float, c0: Color, c1: Color, streak: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = false
	p.explosiveness = 0.85
	p.emitting = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var m: PrimitiveMesh
	if streak:
		# Thin bar stretched along the particle's velocity: reads as a glowing welding spark
		p.particle_flag_align_y = true
		var bar := BoxMesh.new()
		bar.size = Vector3(size * 0.7, size * 9.0, size * 0.7)
		m = bar
	else:
		var ball := SphereMesh.new()
		ball.radius = size
		ball.height = size * 2.0
		ball.radial_segments = 4
		ball.rings = 2
		m = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	return p

func _process(delta: float) -> void:
	if _shower == null:
		return # not built yet (see _ready)
	_t += delta
	if _glow:
		_glow.light_energy = 1.0 + sin(_t * 13.0) * 0.25 + randf_range(-0.15, 0.15)
	if _burst > 0.0:
		_burst -= delta
		_flash.light_energy = randf_range(2.5, 7.0) if randf() < 0.7 else 0.4
		_draw_arc()
		if _burst <= 0.0:
			_shower.emitting = false
			_skitter.emitting = false
			_flash.light_energy = 0.0
			_arc_mesh.clear_surfaces()
			_timer = randf_range(min_gap, max_gap)
	else:
		_timer -= delta
		if _timer <= 0.0:
			_start_burst()

func _start_burst() -> void:
	_burst = randf_range(0.12, 0.38)
	_shower.restart()
	_shower.emitting = true
	_skitter.restart()
	_skitter.emitting = true
	var cam := get_viewport().get_camera_3d()
	if cam and is_inside_tree():
		var d: float = cam.global_position.distance_to(global_position)
		if d < sound_radius:
			SoundManager.play_zap(self, lerpf(-4.0, -22.0, d / sound_radius))

# Jagged lightning-like bolt from the cable end down to the ground, re-randomised every frame.
# Drawn as camera-facing ribbons (a bright core + a wider blue halo) so it stays visible at any distance.
func _draw_arc() -> void:
	_arc_mesh.clear_surfaces()
	if randf() < 0.25:
		return # flicker
	var cam := get_viewport().get_camera_3d()
	var to_cam := Vector3.BACK
	if cam:
		to_cam = (global_transform.affine_inverse() * cam.global_position).normalized()
	_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 2:
		var pts: Array[Vector3] = [Vector3.ZERO]
		var steps := 7
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var p := Vector3.ZERO.lerp(ground_point, t)
			if i < steps:
				p += Vector3(randf_range(-0.2, 0.2), randf_range(-0.06, 0.06), randf_range(-0.2, 0.2))
			pts.append(p)
		# halo first, core on top
		_ribbon(pts, to_cam, 0.07, Color(0.35, 0.55, 1.0, 1.0))
		_ribbon(pts, to_cam, 0.022, Color(0.92, 0.97, 1.0) if strand == 0 else Color(0.75, 0.85, 1.0))
	_arc_mesh.surface_end()

func _ribbon(pts: Array[Vector3], to_cam: Vector3, width: float, col: Color) -> void:
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var side := (b - a).cross(to_cam).normalized() * width
		for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
			_arc_mesh.surface_set_color(col)
			_arc_mesh.surface_add_vertex(v)
