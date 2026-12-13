extends Node3D

## Ground warning for boss attacks. A dim red area shows where the attack will land and a brighter
## fill grows inside it until the hit, so the player can read exactly when to move.
## Shapes: "circle" {radius}, "rect" {dir, width, length} (starts at origin, extends along dir),
## "cone" {dir, radius, half_angle}.

var kind: String = "circle"
var params: Dictionary = {}
var duration: float = 1.0
var _t: float = 0.0
var _fill: Node3D
var _base_mat: StandardMaterial3D
var _fill_mat: StandardMaterial3D

static func spawn(parent: Node, k: String, pos: Vector3, p: Dictionary, dur: float) -> Node3D:
	var t = load("res://scripts/level3/telegraph.gd").new()
	t.kind = k
	t.params = p
	t.duration = dur
	parent.add_child(t)
	t.position = Vector3(pos.x, 0.06, pos.z)
	return t

func _ready() -> void:
	_base_mat = _mat(Color(0.9, 0.08, 0.05, 0.14))
	_fill_mat = _mat(Color(1.0, 0.25, 0.1, 0.26))
	var outline_mat := _mat(Color(1.0, 0.55, 0.2, 0.85))
	match kind:
		"circle":
			var r: float = params.get("radius", 1.0)
			_disc(r, _base_mat, 0.0)
			_ring(r, outline_mat)
			_fill = _disc(r, _fill_mat, 0.004)
			_fill.scale = Vector3(0.01, 1, 0.01)
		"annulus":
			# a ring of danger between inner and outer radius; the middle is safe
			var ri: float = params.get("inner", 3.0)
			var ro: float = params.get("outer", 6.0)
			_band(ri, ro, _base_mat, 0.0)
			_ring(ro, outline_mat)
			_ring(ri + 0.07, outline_mat)
			_fill = _band(ri, ro, _fill_mat, 0.004)
			_fill.scale = Vector3(1, 1, 1)
			params["fill_band"] = true
		"rect":
			var dir: Vector3 = params.get("dir", Vector3.FORWARD)
			rotation.y = atan2(dir.x, dir.z)
			var w: float = params.get("width", 2.0)
			var l: float = params.get("length", 6.0)
			_box(Vector3(w, 0.01, l), Vector3(0, 0, l * 0.5), _base_mat)
			_box(Vector3(0.08, 0.012, l), Vector3(-w * 0.5, 0.002, l * 0.5), outline_mat)
			_box(Vector3(0.08, 0.012, l), Vector3(w * 0.5, 0.002, l * 0.5), outline_mat)
			# the fill sweeps from the boss end to the far end
			var holder := Node3D.new()
			add_child(holder)
			_fill = _box(Vector3(w, 0.012, l), Vector3(0, 0.004, l * 0.5), _fill_mat, holder)
			holder.scale = Vector3(1, 1, 0.01)
			_fill = holder as Node3D
		"cone":
			var dir: Vector3 = params.get("dir", Vector3.FORWARD)
			rotation.y = atan2(dir.x, dir.z)
			var r: float = params.get("radius", 4.0)
			var ha: float = params.get("half_angle", 30.0)
			_fan(r, ha, _base_mat, 0.0)
			_fill = _fan(r, ha, _fill_mat, 0.004)
			_fill.scale = Vector3(0.01, 1, 0.01)

func _process(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / maxf(duration, 0.01), 0.0, 1.0)
	if _fill:
		match kind:
			"rect":
				_fill.scale = Vector3(1, 1, maxf(k, 0.01))
			"annulus":
				(_fill as MeshInstance3D).transparency = 1.0 - k
			_:
				_fill.scale = Vector3(maxf(k, 0.01), 1, maxf(k, 0.01))
	# urgent pulse in the last third
	var pulse: float = 0.14 + (0.16 * (0.5 + 0.5 * sin(_t * 30.0)) if k > 0.66 else 0.0)
	_base_mat.albedo_color.a = pulse
	if _t >= duration + 0.08:
		queue_free()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = false
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _disc(r: float, m: Material, y: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.01
	c.radial_segments = 32
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position.y = y
	add_child(mi)
	return mi

func _band(ri: float, ro: float, m: Material, y: float) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 40
	t.ring_segments = 3
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.scale = Vector3(1, 0.01 / maxf(ro - ri, 0.01), 1)
	mi.position.y = y
	add_child(mi)
	return mi

func _ring(r: float, m: Material) -> void:
	var t := TorusMesh.new()
	t.inner_radius = r - 0.07
	t.outer_radius = r
	t.rings = 32
	t.ring_segments = 3
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.scale = Vector3(1, 0.1, 1)
	mi.position.y = 0.006
	add_child(mi)

func _box(size: Vector3, pos: Vector3, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi

func _fan(r: float, half_angle: float, m: Material, y: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 16
	for i in steps:
		var a0 := deg_to_rad(-half_angle + 2.0 * half_angle * i / steps)
		var a1 := deg_to_rad(-half_angle + 2.0 * half_angle * (i + 1) / steps)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * r, 0, cos(a1) * r))
		st.add_vertex(Vector3(sin(a0) * r, 0, cos(a0) * r))
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = y
	add_child(mi)
	return mi
