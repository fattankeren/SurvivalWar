extends Node3D

## Shared boss logic for Level 3: exact hit counting (every successful hit removes exactly one),
## per-source cooldowns so a single swing / burn tick can't count twice, and the defeated signal.
## Bosses live inside the arena root, so `position` is arena-local; the player's arena-local position
## comes from director.player_local().

signal defeated
signal hits_changed(left: int, total: int)

const TELEGRAPH = preload("res://scripts/level3/telegraph.gd")

var director: Node = null
var game: Node = null
var boss_name: String = "BOSS"
var max_hits: int = 16
var hits_left: int = 16
var hit_radius: float = 1.2      # body radius used by distance_to_point
var aim_height: float = 2.0      # where projectiles / sparks aim
var damage: int = 2              # HP removed from the player per landed attack
var arena_half_x: float = 7.5
var arena_min_z: float = -16.0
var arena_max_z: float = 9.0

var _alive: bool = true
var _active: bool = false
var _src_cd: Dictionary = {}
const SOURCE_COOLDOWN := {"melee": 0.12, "ranged": 0.1, "pistol": 0.1, "laser": 0.3, "lightning": 0.15, "fire": 1.0, "car": 0.8}

func is_alive() -> bool:
	return _alive

func start_fight() -> void:
	_active = true

func take_hit(source: String) -> bool:
	if not _alive or not _active:
		return false
	var now: float = game.game_clock if game else 0.0
	if now - _src_cd.get(source, -10.0) < SOURCE_COOLDOWN.get(source, 0.15):
		return false
	_src_cd[source] = now
	hits_left -= 1
	hits_changed.emit(hits_left, max_hits)
	_on_hit()
	if hits_left <= 0:
		_alive = false
		_active = false
		_on_death()
		defeated.emit()
	return true

# Distance from a world point to the boss's body surface (<= 0 means touching/inside)
func distance_to_point(p_world: Vector3) -> float:
	var c := global_position
	return Vector2(p_world.x - c.x, p_world.z - c.z).length() - hit_radius

# Direction (arena-local XZ) to push the player out of the body
func push_dir_from(p_local: Vector3) -> Vector3:
	var d := Vector3(p_local.x - position.x, 0, p_local.z - position.z)
	return d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)

func player_local() -> Vector3:
	return director.player_local()

func dist_to_player() -> float:
	var p := player_local()
	return Vector2(p.x - position.x, p.z - position.z).length()

func face_player(delta: float, turn_speed: float) -> void:
	var p := player_local()
	var target_yaw := atan2(p.x - position.x, p.z - position.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * turn_speed, 0.0, 1.0))

func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))

func clamp_to_arena() -> void:
	position.x = clampf(position.x, -arena_half_x, arena_half_x)
	position.z = clampf(position.z, arena_min_z, arena_max_z)

func hurt_player(amount: int = -1) -> void:
	if game and amount != 0:
		game._damage_player(damage if amount < 0 else amount)

# Telegraphs are placed in the arena (parent of the boss) in arena-local coordinates
func warn_circle(center: Vector3, radius: float, duration: float) -> Node3D:
	return TELEGRAPH.spawn(get_parent(), "circle", center, {"radius": radius}, duration)

func warn_rect(start: Vector3, dir: Vector3, width: float, length: float, duration: float) -> Node3D:
	return TELEGRAPH.spawn(get_parent(), "rect", start, {"dir": dir, "width": width, "length": length}, duration)

func warn_cone(apex: Vector3, dir: Vector3, radius: float, half_angle_deg: float, duration: float) -> Node3D:
	return TELEGRAPH.spawn(get_parent(), "cone", apex, {"dir": dir, "radius": radius, "half_angle": half_angle_deg}, duration)

# Geometry tests in arena-local space (player position from player_local())
static func in_circle(p: Vector3, c: Vector3, r: float) -> bool:
	return Vector2(p.x - c.x, p.z - c.z).length() <= r

static func in_rect(p: Vector3, start: Vector3, dir: Vector3, width: float, length: float) -> bool:
	var d := Vector2(dir.x, dir.z).normalized()
	var rel := Vector2(p.x - start.x, p.z - start.z)
	var along := rel.dot(d)
	var across: float = abs(rel.dot(Vector2(-d.y, d.x)))
	return along >= -0.4 and along <= length and across <= width * 0.5

static func in_cone(p: Vector3, apex: Vector3, dir: Vector3, radius: float, half_angle_deg: float) -> bool:
	var rel := Vector2(p.x - apex.x, p.z - apex.z)
	if rel.length() > radius:
		return false
	if rel.length() < 0.6:
		return true
	return rad_to_deg(abs(rel.angle_to(Vector2(dir.x, dir.z)))) <= half_angle_deg

func _on_hit() -> void:
	pass

func _on_death() -> void:
	pass

# ---- procedural rig: the boss models are trees of named pivot nodes (see generate_boss_models.gd).
# Pivots are registered by name; names that repeat on both sides (Knee, Elbow, Hand) get the side
# letter of their nearest L/R ancestor appended ("KneeL", "HandR").

var _rig: Dictionary = {}
var _rest: Dictionary = {}

func load_rig(path: String) -> Node3D:
	var m: Node3D = load(path).instantiate()
	add_child(m)
	var all: Array = m.find_children("*", "Node3D", true, false)
	var counts := {}
	for n in all:
		counts[n.name] = counts.get(n.name, 0) + 1
	for n in all:
		var key := String(n.name)
		if key.begins_with("@") or key.begins_with("MeshInstance"):
			continue
		if counts[n.name] > 1:
			var a: Node = n.get_parent()
			while a and a != m:
				var an := String(a.name)
				if an.length() > 1 and (an.ends_with("L") or an.ends_with("R")) and an != key:
					key += an.right(1)
					break
				a = a.get_parent()
		_rig[key] = n
		_rest[key] = [n.position, n.rotation, n.scale]
	return m

func rig(key: String) -> Node3D:
	return _rig.get(key)

# Ease a pivot toward rest + offset (degrees). rate ~ 1/seconds; rate <= 0 snaps.
func pose(key: String, deg: Vector3, rate: float = 12.0, delta: float = 0.016) -> void:
	var n: Node3D = _rig.get(key)
	if n == null:
		return
	var target: Vector3 = _rest[key][1] + deg * (PI / 180.0)
	if rate <= 0.0:
		n.rotation = target
	else:
		var w := 1.0 - exp(-rate * delta)
		n.rotation = Vector3(lerp_angle(n.rotation.x, target.x, w), lerp_angle(n.rotation.y, target.y, w), lerp_angle(n.rotation.z, target.z, w))

func pose_pos(key: String, offset: Vector3, rate: float = 12.0, delta: float = 0.016) -> void:
	var n: Node3D = _rig.get(key)
	if n == null:
		return
	var target: Vector3 = _rest[key][0] + offset
	n.position = target if rate <= 0.0 else n.position.lerp(target, 1.0 - exp(-rate * delta))

func rest_pos(key: String) -> Vector3:
	return _rest[key][0] if _rest.has(key) else Vector3.ZERO

# Apply a whole pose dictionary {key: Vector3 degrees}
func apply_pose(p: Dictionary, rate: float, delta: float) -> void:
	for k in p:
		pose(k, p[k], rate, delta)

# ---- shared attack VFX (placed in the arena, arena-local coordinates)

# Glowing claw / weapon trail: a flat arc swept in front of the boss
func slash_arc(center: Vector3, dir: Vector3, radius: float, half_angle_deg: float, color: Color, height: float = 1.2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := atan2(dir.x, dir.z)
	var n := 14
	var ha := deg_to_rad(half_angle_deg)
	for i in n:
		var a0 := base - ha + 2.0 * ha * i / n
		var a1 := base - ha + 2.0 * ha * (i + 1) / n
		var r_in := radius * 0.55
		var p := [Vector3(sin(a0) * r_in, 0, cos(a0) * r_in), Vector3(sin(a0) * radius, 0, cos(a0) * radius),
			Vector3(sin(a1) * r_in, 0, cos(a1) * r_in), Vector3(sin(a1) * radius, 0, cos(a1) * radius)]
		for k in [0, 1, 2, 1, 3, 2]:
			st.set_color(Color(color, 0.85 * (1.0 - abs(float(i) / n - 0.5))))
			st.add_vertex(p[k])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	get_parent().add_child(mi)
	mi.position = center + Vector3(0, height, 0)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_property(mi, "scale", Vector3(1.15, 1, 1.15), 0.3)
	tw.chain().tween_callback(mi.queue_free)

# Expanding shock / splash ring on the ground
func shock_ring(c: Vector3, color: Color, size: float = 4.0, dur: float = 0.5) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.6
	t.outer_radius = 0.9
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	get_parent().add_child(mi)
	mi.position = c + Vector3(0, 0.1, 0)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(size, 0.4, size), dur)
	tw.tween_property(m, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(mi.queue_free)

# Burst of debris chunks (dirt, splinters, water drops)
func debris(c: Vector3, color: Color, n: int = 14, power: float = 5.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = power * 0.5
	p.initial_velocity_max = power
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 0.14
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	b.material = m
	p.mesh = b
	get_parent().add_child(p)
	p.position = c + Vector3(0, 0.15, 0)
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(p.queue_free)

func warn_annulus(center: Vector3, inner: float, outer: float, duration: float) -> Node3D:
	return TELEGRAPH.spawn(get_parent(), "annulus", center, {"inner": inner, "outer": outer}, duration)

static func in_annulus(p: Vector3, c: Vector3, inner: float, outer: float) -> bool:
	var d := Vector2(p.x - c.x, p.z - c.z).length()
	return d >= inner and d <= outer
