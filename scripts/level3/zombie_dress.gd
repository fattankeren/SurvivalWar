extends Object

## Static helpers to restyle the stock zombie for Level 3: retint the skin and hang props
## (roots, bark, moss, reeds, seaweed, glowing eyes, weapons) on bones so they follow the animation.
##
## mount() returns a holder whose local space equals the zombie's *model* space at rest
## (y up, +Z forward, ~1.36 units tall, scaled with the zombie), so props are placed in simple
## model coordinates regardless of how the rig's bones are oriented.

const TEX := "res://assets/textures/city/"
const NAME := "L3Dress"

static var _mats: Dictionary = {}

static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"bark":
			m.albedo_texture = load(TEX + "bark.png")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 2.0
			m.roughness = 0.95
		"bark_light":
			m.albedo_texture = load(TEX + "bark.png")
			m.albedo_color = Color(0.85, 0.78, 0.65)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 2.0
		"moss", "ivy", "seaweed", "reed_strand":
			var file: String = {"moss": "moss_patch.png", "ivy": "ivy.png", "seaweed": "ivy_strand.png", "reed_strand": "ivy_strand.png"}[key]
			m.albedo_texture = load(TEX + file)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if key == "seaweed":
				m.albedo_color = Color(0.35, 0.55, 0.5)
			elif key == "reed_strand":
				m.albedo_color = Color(0.6, 0.55, 0.35)
		"eye_green":
			m.albedo_color = Color(0.6, 1.0, 0.45)
			m.emission_enabled = true
			m.emission = Color(0.5, 1.0, 0.35)
			m.emission_energy_multiplier = 3.0
		"eye_amber":
			m.albedo_color = Color(1.0, 0.7, 0.3)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.6, 0.2)
			m.emission_energy_multiplier = 2.5
		"eye_teal":
			m.albedo_color = Color(0.5, 1.0, 0.95)
			m.emission_enabled = true
			m.emission = Color(0.35, 1.0, 0.95)
			m.emission_energy_multiplier = 3.0
		"mud":
			m.albedo_texture = load(TEX + "mud.png")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 3.0
			m.roughness = 0.3
		"reed":
			m.albedo_color = Color(0.35, 0.38, 0.2)
		"iron":
			m.albedo_color = Color(0.22, 0.2, 0.19)
			m.metallic = 0.7
			m.roughness = 0.5
		"rust":
			m.albedo_texture = load(TEX + "rust.png")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 2.0
	_mats[key] = m
	return m

# Replace the zombie's skin material with a tinted copy (kept per tint so clones share it)
static func skin(en: Node3D, tint: Color, rough: float, emission: Color = Color.BLACK, emission_energy: float = 0.25) -> void:
	var key := "skin_%s_%.2f" % [tint.to_html(), rough]
	for mi in en.find_children("*", "MeshInstance3D", true, false):
		if mi.get_parent() and String(mi.get_parent().name).begins_with(NAME):
			continue
		if not mi.has_meta("orig_override"):
			mi.set_meta("orig_override", mi.material_override)
		if not _mats.has(key):
			var base: Material = mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			var m: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
			m.albedo_color = tint
			m.roughness = rough
			if emission != Color.BLACK:
				m.emission_enabled = true
				m.emission = emission
				m.emission_energy_multiplier = emission_energy
			_mats[key] = m
		mi.material_override = _mats[key]

# Remove all props + restore the stock skin
static func strip(en: Node3D) -> void:
	for n in en.find_children(NAME + "*", "", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()
	for mi in en.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("orig_override"):
			mi.material_override = mi.get_meta("orig_override")

# Holder on `bone` whose local space = the zombie's model space at rest (see header)
static func mount(en: Node3D, bone_name: String) -> Node3D:
	var skel: Skeleton3D = en.find_child("Skeleton3D", true, false)
	if not skel:
		return null
	var bone := skel.find_bone(bone_name)
	if bone == -1:
		return null
	var att := BoneAttachment3D.new()
	att.name = NAME + "_" + bone_name
	att.bone_name = bone_name
	skel.add_child(att)
	var holder := Node3D.new()
	holder.name = NAME + "_holder"
	att.add_child(holder)
	var bone_world: Transform3D = skel.global_transform * skel.get_bone_global_rest(bone)
	holder.transform = bone_world.affine_inverse() * en.global_transform
	return holder

# ---- small mesh builders (model-space units)

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	return _mi(p, b, pos, rot)

static func cyl(p: Node3D, rt: float, rb: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, seg: int = 6) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	c.material = m
	return _mi(p, c, pos, rot)

static func sphere(p: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	s.material = m
	return _mi(p, s, pos, Vector3.ZERO)

static func between(p: Node3D, a: Vector3, b: Vector3, r_a: float, r_b: float, m: Material) -> MeshInstance3D:
	var d := b - a
	var mi := cyl(p, r_b, r_a, d.length(), (a + b) * 0.5, m)
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if abs(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up)).orthonormalized()
	return mi

static func card(p: Node3D, h: float, w: float, center: Vector3, normal: Vector3, m: Material) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(h, w)
	pm.material = m
	var mi := _mi(p, pm, center, Vector3.ZERO)
	var n := normal.normalized()
	mi.basis = Basis(Vector3.UP, n, Vector3.UP.cross(n))
	return mi

static func strand(p: Node3D, top: Vector3, length: float, m: Material) -> void:
	var c := top - Vector3(0, length * 0.5, 0)
	var a := randf() * PI
	card(p, length, 0.14, c, Vector3(cos(a), 0, sin(a)), m)
	card(p, length, 0.14, c, Vector3(-sin(a), 0, cos(a)), m)

static func _mi(p: Node3D, mesh: PrimitiveMesh, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi

# ---- per-theme outfits (model space: head ~1.0-1.36 high, chest ~0.75, hands at the arm ends)

static func eyes(en: Node3D, key: String) -> void:
	var head := mount(en, "Head")
	if head:
		for s in [-1.0, 1.0]:
			sphere(head, 0.028, Vector3(s * 0.075, 1.13, 0.19), mat(key))

static func dress_forest(en: Node3D, boss: bool) -> void:
	# Brownish-green rotting wood: warm brown multiply + a dull brown emission wash over the green skin
	skin(en, Color(0.78, 0.58, 0.38), 0.95, Color(0.2, 0.12, 0.05), 0.7)
	eyes(en, "eye_green")
	var torso := mount(en, "Torso")
	if torso:
		# bark plates over chest/back + moss + roots wrapping the torso
		for k in (6 if boss else 3):
			box(torso, Vector3(0.16, 0.18, 0.05), Vector3(randf_range(-0.14, 0.14), randf_range(0.62, 0.86), 0.17 if k % 2 == 0 else -0.16), mat("bark"), Vector3(randf_range(-20, 20), 0, randf_range(-25, 25)))
		card(torso, 0.3, 0.35, Vector3(0.0, 0.8, -0.18), Vector3(0, 0, -1), mat("moss"))
		between(torso, Vector3(-0.2, 0.55, 0.1), Vector3(0.2, 0.95, 0.15), 0.025, 0.018, mat("bark"))
		between(torso, Vector3(0.2, 0.55, -0.12), Vector3(-0.18, 0.92, -0.15), 0.025, 0.018, mat("bark"))
	var head := mount(en, "Head")
	if head:
		# twigs / antlers sprouting from the skull, ivy hanging down
		var n := 5 if boss else 2
		for k in n:
			var a := TAU * k / n + randf() * 0.4
			var base := Vector3(cos(a) * 0.12, 1.3, sin(a) * 0.1)
			var tip := base + Vector3(cos(a) * randf_range(0.15, 0.32), randf_range(0.15, 0.35) * (1.6 if boss else 1.0), sin(a) * randf_range(0.1, 0.2))
			between(head, base, tip, 0.025, 0.008, mat("bark"))
		card(head, 0.25, 0.3, Vector3(0.0, 1.2, -0.12), Vector3(0, 0, -1), mat("ivy"))
	for side in ["L", "R"]:
		var arm := mount(en, "LowerArm." + side)
		if not arm:
			continue
		var sx := 1.0 if side == "L" else -1.0
		if boss:
			# huge root hands: a thick root over the forearm splitting into gnarled fingers
			var elbow := Vector3(sx * 0.42, 0.85, 0.0)
			var wrist := Vector3(sx * 0.62, 0.85, 0.0)
			between(arm, elbow, wrist, 0.07, 0.09, mat("bark"))
			sphere(arm, 0.1, wrist, mat("bark"))
			for f in 5:
				var dir := Vector3(sx * randf_range(0.6, 1.0), randf_range(-0.6, 0.3), randf_range(-0.6, 0.6)).normalized()
				var mid := wrist + dir * 0.14
				var tip := mid + (dir + Vector3(0, -0.4, 0)).normalized() * randf_range(0.12, 0.22)
				between(arm, wrist, mid, 0.04, 0.03, mat("bark"))
				between(arm, mid, tip, 0.03, 0.006, mat("bark"))
		else:
			between(arm, Vector3(sx * 0.42, 0.85, 0.02), Vector3(sx * 0.6, 0.83, -0.02), 0.025, 0.02, mat("bark"))

static func dress_swamp(en: Node3D) -> void:
	skin(en, Color(0.32, 0.4, 0.24), 0.25)
	eyes(en, "eye_amber")
	var torso := mount(en, "Torso")
	if torso:
		for k in 4:
			box(torso, Vector3(0.12, 0.1, 0.04), Vector3(randf_range(-0.15, 0.15), randf_range(0.55, 0.9), 0.17), mat("mud"), Vector3(0, 0, randf_range(-30, 30)))
		for k in 3:
			strand(torso, Vector3(randf_range(-0.15, 0.15), 0.9, randf_range(-0.12, 0.12)), randf_range(0.25, 0.45), mat("reed_strand"))
	var head := mount(en, "Head")
	if head:
		for k in 4: # reeds sprouting from the head
			var a := randf() * TAU
			cyl(head, 0.004, 0.008, randf_range(0.2, 0.4), Vector3(cos(a) * 0.08, 1.42, sin(a) * 0.06), mat("reed"), Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), 4)
		strand(head, Vector3(0.0, 1.3, -0.1), 0.35, mat("reed_strand"))

static func dress_river(en: Node3D, boss: bool) -> void:
	# Drowned look: a pale blue-grey wash (emission) over the green stock skin, wet and glossy
	# (pale greenish, long-drowned; the boss variant keeps the stronger pale wash)
	if boss:
		skin(en, Color(0.7, 0.78, 0.8), 0.25, Color(0.32, 0.4, 0.44), 0.85)
	else:
		skin(en, Color(0.62, 0.74, 0.6), 0.3, Color(0.1, 0.16, 0.13), 0.6)
	eyes(en, "eye_teal")
	var torso := mount(en, "Torso")
	if torso:
		for k in (6 if boss else 3):
			strand(torso, Vector3(randf_range(-0.18, 0.18), 0.92, randf_range(-0.15, 0.15)), randf_range(0.3, 0.55), mat("seaweed"))
		if boss:
			# rusted chain draped across the chest
			for k in 7:
				var t := k / 6.0
				box(torso, Vector3(0.05, 0.03, 0.02), Vector3(lerpf(-0.18, 0.18, t), lerpf(0.92, 0.6, t), 0.18), mat("iron"), Vector3(0, 0, 40 if k % 2 == 0 else -40))
	var head := mount(en, "Head")
	if head:
		strand(head, Vector3(0.05, 1.33, 0.0), 0.4, mat("seaweed"))
		strand(head, Vector3(-0.06, 1.33, -0.05), 0.5, mat("seaweed"))
	if boss:
		var hand := mount(en, "LowerArm.R")
		if hand:
			# ship's anchor hanging from the right hand on a chain
			var grip := Vector3(-0.62, 0.84, 0.0)
			between(hand, grip, grip + Vector3(0, -0.35, 0.05), 0.012, 0.012, mat("iron"))
			var a := grip + Vector3(0, -0.35, 0.05)
			between(hand, a, a + Vector3(0, -0.4, 0), 0.03, 0.03, mat("rust"))
			between(hand, a + Vector3(0, -0.4, 0), a + Vector3(0.18, -0.28, 0), 0.025, 0.02, mat("rust"))
			between(hand, a + Vector3(0, -0.4, 0), a + Vector3(-0.18, -0.28, 0), 0.025, 0.02, mat("rust"))
			box(hand, Vector3(0.22, 0.03, 0.03), a + Vector3(0, -0.05, 0), mat("rust"))
