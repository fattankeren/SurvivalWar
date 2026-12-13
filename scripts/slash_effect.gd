extends Node3D

@export var duration: float = 0.40
@export var slash_radius: float = 1.38
@export var slash_width: float = 0.22
@export var slash_arc_deg: float = 126.0

var _mesh_inst: MeshInstance3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _sparks: CPUParticles3D

func _ready():
	_build_slash_arc()
	_build_sparks()
	_build_light()
	
	# Solid initial presence with forward crescent slash projection
	scale = Vector3(0.75, 0.75, 0.75)
	var tw = create_tween()
	tw.set_parallel(true)
	# Rapid energetic slice expansion during active swing (maintaining sleek razor profile)
	tw.tween_property(self, "scale", Vector3(1.22, 0.95, 1.25), 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position:z", position.z - 0.85, duration).set_ease(Tween.EASE_OUT)
	# Stays visibly bright and solid, then smoothly dissolves into air
	tw.tween_property(_mat, "albedo_color:a", 0.0, 0.22).set_delay(0.18)
	if _light:
		tw.tween_property(_light, "light_energy", 0.0, 0.35).set_delay(0.05)
	tw.chain().tween_callback(queue_free)

func _build_slash_arc() -> void:
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "SlashArcMesh"
	
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = Color(1, 1, 1, 1)
	
	_mesh_inst.material_override = _mat
	_mesh_inst.mesh = _generate_diagonal_crescent_mesh(slash_radius, slash_width, slash_arc_deg)
	add_child(_mesh_inst)

func _generate_diagonal_crescent_mesh(radius: float, max_width: float, arc_degrees: float) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var segments = 36
	var half_arc = deg_to_rad(arc_degrees * 0.5)
	
	# Angle facing upward towards camera line of sight (~34 degrees)
	var cam_tilt = deg_to_rad(34.0)
	var cos_cam = cos(cam_tilt)
	
	for i in range(segments + 1):
		var t = float(i) / segments
		var angle = lerpf(-half_arc, half_arc, t)
		var env = sin(t * PI)
		var profile = pow(env, 0.72)
		
		var r_out = radius + (profile * max_width * 0.42)
		var r_mid = radius - (profile * max_width * 0.08)
		var r_in  = radius - (profile * max_width * 0.58)
		
		# Downward diagonal cut: left side is higher (+0.32m), right side is lower (-0.32m)
		# Exactly matching the axe swing path from high-left to low-right
		var slant_y = -sin(angle) * (radius * 0.32)
		
		# Outer cutting edge (pure white razor crest)
		var x_out = sin(angle) * r_out
		var z_out = -cos(angle) * r_out + (radius * 0.50)
		var y_out = slant_y + (cos_cam * (profile * max_width * 0.28))
		var p_out = Vector3(x_out, y_out, z_out)
		
		# Mid energy band (vibrant cyan core)
		var x_mid = sin(angle) * r_mid
		var z_mid = -cos(angle) * r_mid + (radius * 0.50)
		var y_mid = slant_y
		var p_mid = Vector3(x_mid, y_mid, z_mid)
		
		# Inner edge (dissolves to soft translucent cyan)
		var x_in = sin(angle) * r_in
		var z_in = -cos(angle) * r_in + (radius * 0.50)
		var y_in = slant_y - (cos_cam * (profile * max_width * 0.35))
		var p_in = Vector3(x_in, y_in, z_in)
		
		var col_out = Color(1.0, 1.0, 1.0, profile * 0.98)
		var col_mid = Color(0.35, 0.90, 1.0, profile * 0.90)
		var col_in  = Color(0.12, 0.60, 1.0, 0.0)
		
		st.set_color(col_out)
		st.add_vertex(p_out)
		st.set_color(col_mid)
		st.add_vertex(p_mid)
		st.set_color(col_in)
		st.add_vertex(p_in)
		
	for i in range(segments):
		var b = i * 3
		var n = (i + 1) * 3
		# Outer quad
		st.add_index(b + 0)
		st.add_index(n + 0)
		st.add_index(n + 1)
		
		st.add_index(b + 0)
		st.add_index(n + 1)
		st.add_index(b + 1)
		
		# Inner quad
		st.add_index(b + 1)
		st.add_index(n + 1)
		st.add_index(n + 2)
		
		st.add_index(b + 1)
		st.add_index(n + 2)
		st.add_index(b + 2)
		
	return st.commit()

func _build_sparks() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.name = "SlashSparks"
	_sparks.amount = 20
	_sparks.lifetime = 0.28
	_sparks.one_shot = true
	_sparks.explosiveness = 0.92
	_sparks.direction = Vector3(0.0, -0.2, -1.0)
	_sparks.spread = 36.0
	_sparks.gravity = Vector3(0, -3.5, 0)
	_sparks.initial_velocity_min = 3.8
	_sparks.initial_velocity_max = 7.5
	
	var spark_mat = StandardMaterial3D.new()
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.95)
	
	var spark_mesh = SphereMesh.new()
	spark_mesh.material = spark_mat
	spark_mesh.radius = 0.02
	spark_mesh.height = 0.04
	spark_mesh.radial_segments = 4
	spark_mesh.rings = 3
	_sparks.mesh = spark_mesh
	
	add_child(_sparks)
	_sparks.emitting = true

func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "SlashFlash"
	_light.light_color = Color(0.70, 0.92, 1.0)
	_light.light_energy = 2.6
	_light.omni_range = 3.8
	add_child(_light)
