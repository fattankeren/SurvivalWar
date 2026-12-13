extends "res://scripts/level3/level3_director.gd"

## Runs Level 4 "CARNIVAL OF CHAOS" on top of gameplay_scene.gd, reusing the Level 3 phase flow
## (run -> BOSS INCOMING -> arena -> boss defeated -> next phase, strict order, checkpoints):
##   Phase 1 THE CLOWN CARNIVAL      -> boss THE CARNIVAL CLOWN (16 hits)          at 1000 phase points
##   Phase 2 THE MECHANICAL FUNHOUSE -> boss THE MECHANICAL RINGMASTER (32 hits)   at 1000 phase points
##   Phase 3 THE GRAND CARNIVAL      -> final boss THE FERRIS WHEEL TITAN (64 hits) at 1000 phase points
## The regular enemies are Ancient Unicycle Robots: the stock zombie rigs keep driving the chase /
## attack AI, but their meshes are hidden and a robot model rides on them, animated here (one wheel,
## two mechanical arms, balance wobble, hit jolts, sparks on death). Each phase rolls robot variants
## (fast, long-armed, armoured, zig-zag, jumping, mid-range shooter) with their own behaviour.

const L4 := "res://scenes/carnival/"
const TELE = preload("res://scripts/level3/telegraph.gd")

const PHASES4 := {
	1: {
		"title": "THE CLOWN CARNIVAL", "short": "GERBANG KARNAVAL",
		"boss_score": 1200, "boss_script": "res://scripts/level4/clown_boss.gd", "arena": "carnival_clown_arena.scn",
		"segments": ["carnival_clown_segment_a.scn", "carnival_clown_segment_b.scn", "carnival_clown_segment_c.scn"], "backdrop": "carnival_clown_backdrop.scn",
		"obstacles": ["carnival_obstacle_barrel.scn", "carnival_obstacle_cone.scn", "carnival_obstacle_crates.scn", "carnival_obstacle_fence.scn", "carnival_obstacle_barrel.scn", "carnival_obstacle_cone.scn", "carnival_obstacle_crates.scn", "carnival_obstacle_barrel.scn"],
		"zombie_scale": 1.0, "zombie_hp": 2, "zombie_reach": 1.35, "zombie_speed": 1.1, "zombies": Vector2i(3, 6), "contact_damage": 1,
		"variants": {"normal": 40, "fast": 35, "long": 25},
		"sky_top": Color(0.16, 0.1, 0.32), "sky_horizon": Color(0.95, 0.5, 0.35), "ambient": Color(0.62, 0.52, 0.58), "ambient_e": 0.75,
		"fog": Color(0.42, 0.26, 0.32), "fog_d": 0.012, "sun": Color(1.0, 0.72, 0.5), "sun_e": 0.85,
		"water": false,
	},
	2: {
		"title": "THE MECHANICAL FUNHOUSE", "short": "RUMAH CERMIN MEKANIK",
		"boss_score": 1600, "boss_script": "res://scripts/level4/ringmaster_boss.gd", "arena": "carnival_funhouse_arena.scn",
		"segments": ["carnival_funhouse_segment_a.scn", "carnival_funhouse_segment_b.scn", "carnival_funhouse_segment_c.scn"], "backdrop": "carnival_funhouse_backdrop.scn",
		"obstacles": ["carnival_obstacle_crates.scn", "carnival_obstacle_barrel.scn", "carnival_obstacle_fence.scn", "carnival_obstacle_cone.scn", "carnival_obstacle_crates.scn", "carnival_obstacle_barrel.scn", "carnival_obstacle_cone.scn", "carnival_obstacle_fence.scn"],
		"zombie_scale": 1.0, "zombie_hp": 2, "zombie_reach": 1.35, "zombie_speed": 1.15, "zombies": Vector2i(3, 7), "contact_damage": 1,
		"variants": {"armor": 25, "zigzag": 25, "jumper": 25, "ranged": 25},
		"sky_top": Color(0.06, 0.02, 0.13), "sky_horizon": Color(0.5, 0.16, 0.52), "ambient": Color(0.58, 0.42, 0.68), "ambient_e": 0.75,
		"fog": Color(0.26, 0.1, 0.3), "fog_d": 0.016, "sun": Color(0.75, 0.62, 1.0), "sun_e": 0.6,
		"water": false,
	},
	3: {
		"title": "THE GRAND CARNIVAL", "short": "KARNAVAL AGUNG",
		"boss_score": 2000, "boss_script": "res://scripts/level4/ferris_titan_boss.gd", "arena": "carnival_grand_arena.scn",
		"segments": ["carnival_grand_segment_a.scn", "carnival_grand_segment_b.scn", "carnival_grand_segment_c.scn"], "backdrop": "carnival_grand_backdrop.scn",
		"obstacles": ["carnival_obstacle_barrel.scn", "carnival_obstacle_fence.scn", "carnival_obstacle_crates.scn", "carnival_obstacle_cone.scn", "carnival_obstacle_barrel.scn", "carnival_obstacle_crates.scn", "carnival_obstacle_fence.scn", "carnival_obstacle_cone.scn"],
		"zombie_scale": 1.0, "zombie_hp": 2, "zombie_reach": 1.35, "zombie_speed": 1.2, "zombies": Vector2i(4, 8), "contact_damage": 1,
		"variants": {"armor": 30, "fast": 25, "ranged": 25, "jumper": 20},
		"sky_top": Color(0.03, 0.03, 0.11), "sky_horizon": Color(0.48, 0.22, 0.38), "ambient": Color(0.62, 0.52, 0.62), "ambient_e": 0.8,
		"fog": Color(0.22, 0.13, 0.22), "fog_d": 0.01, "sun": Color(1.0, 0.85, 0.7), "sun_e": 0.65,
		"water": false,
	},
}

var _bulbs: Array = []          # [material, base energy, phase offset]
var _spinners: Array = []       # [node, axis, speed]
var _bolts: Array = []          # ranged robot shots: {node, x, z, hit}
var robots_styled: int = 0      # tests

func _init() -> void:
	phases = PHASES4
	asset_dir = L4

func setup(g: Node3D) -> void:
	for f in ["carnival_bulb_a", "carnival_bulb_b", "carnival_bulb_c", "carnival_neon_pink", "carnival_neon_cyan", "carnival_robot_eye"]:
		var m: StandardMaterial3D = load("res://assets/materials/%s.tres" % f)
		_bulbs.append([m, m.emission_energy_multiplier, randf() * TAU])
	super.setup(g)
	# carnival-coloured phase progress bar
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.75, 0.15)
	fill.set_corner_radius_all(6)
	fill.border_color = Color(0.9, 0.2, 0.3)
	fill.set_border_width_all(2)
	_progress.add_theme_stylebox_override("fill", fill)

# ---------------------------------------------------------------- hooks

func _get_checkpoint() -> int:
	return Levels.level4_checkpoint

func _set_checkpoint(n: int) -> void:
	Levels.level4_checkpoint = n

func _phase_color(n: int) -> Color:
	return [Color(1.0, 0.8, 0.25), Color(1.0, 0.45, 0.85), Color(0.45, 0.85, 1.0)][clampi(n - 1, 0, 2)]

func _finish_level() -> void:
	_confetti_burst(game.player_rig.global_position + Vector3(0, 4.0, -3.0), 90)
	SoundManager.play_victory(game)
	_show_banner("LEVEL 4 COMPLETED", "CARNIVAL OF CHAOS telah ditaklukkan!", Color(1.0, 0.85, 0.25), 2.6, true)
	get_tree().create_timer(3.0).timeout.connect(func():
		if is_instance_valid(game) and not game.is_game_over:
			game._trigger_victory()
	)

func _apply_environment(cfg: Dictionary) -> void:
	super._apply_environment(cfg)
	_add_tile_props()

func _enter_arena() -> void:
	await super._enter_arena()
	if not arena_root or not is_instance_valid(arena_root):
		return
	# rides that keep turning on their own around the boss arenas
	match phase:
		2:
			_spin_prop(load(L4 + "carnival_carousel.scn").instantiate(), arena_root, Vector3(-14.0, 0, -12.0), Vector3.UP, 0.6, 0.0)
			for s in [-1.0, 1.0]:
				_spin_prop(load(L4 + "carnival_gear.scn").instantiate(), arena_root, Vector3(s * 10.2, 3.2, -6.0), Vector3(0, 0, 1), 1.2 * s, 90.0)
		3:
			_spin_prop(load(L4 + "carnival_carousel.scn").instantiate(), arena_root, Vector3(14.0, 0, -13.0), Vector3.UP, 0.5, 0.0)

# Gears on the funhouse walls and carousels beside the grand avenue, attached to the scrolling tiles
func _add_tile_props() -> void:
	_spinners = _spinners.filter(func(s): return is_instance_valid(s[0]))
	for tile in game.get_node("StreetTiles").get_children():
		if not String(tile.name).begins_with("Roadside"):
			continue
		var path: String = tile.scene_file_path
		if path.contains("funhouse"):
			for s in [-1.0, 1.0]:
				_spin_prop(load(L4 + "carnival_gear.scn").instantiate(), tile, Vector3(s * 6.45, 3.0, 2.0 * s), Vector3(0, 0, 1), 1.4 * s, 90.0)
		elif path.contains("grand_segment_b"):
			_spin_prop(load(L4 + "carnival_carousel.scn").instantiate(), tile, Vector3(-13.5, 0, 0.0), Vector3.UP, 0.55, 0.0)

func _spin_prop(n: Node3D, parent: Node, pos: Vector3, axis: Vector3, spd: float, face_y: float) -> void:
	var holder := Node3D.new()
	holder.name = "L4Spin"
	parent.add_child(holder)
	holder.position = pos
	holder.rotation_degrees.y = face_y
	holder.add_child(n)
	_spinners.append([n, axis, spd])

# Atmosphere: rising balloons (phase 1), mechanical sparks (2), falling confetti (3)
func _set_atmosphere(n: int) -> void:
	if _atmo and is_instance_valid(_atmo):
		_atmo.queue_free()
	_atmo = Node3D.new()
	_atmo.name = "L4Atmosphere"
	game.add_child(_atmo)
	var p := CPUParticles3D.new()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.5, 1), Color(0.3, 0.9, 0.4), Color(1, 0.4, 0.8), Color(1, 0.6, 0.2)])
	p.color_initial_ramp = ramp
	match n:
		1: # stray balloons drifting up into the dusk
			p.amount = 26
			p.lifetime = 12.0
			p.position = Vector3(0, 0.5, -20)
			p.emission_box_extents = Vector3(14, 0.5, 24)
			p.direction = Vector3(0, 1, 0)
			p.spread = 10
			p.gravity = Vector3(0.2, 0.25, 0.4)
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 0.8
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.55
			sm.radial_segments = 8
			sm.rings = 5
			sm.material = m
			p.mesh = sm
		2: # sparks spitting from broken machines
			p.amount = 40
			p.lifetime = 1.2
			p.position = Vector3(0, 3.0, -12)
			p.emission_box_extents = Vector3(6.4, 1.0, 16)
			p.direction = Vector3(0, -1, 0)
			p.spread = 60
			p.gravity = Vector3(0, -9, 1)
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 3.0
			ramp.colors = PackedColorArray([Color(1, 0.9, 0.5), Color(1, 0.7, 0.3), Color(1, 0.95, 0.7), Color(1, 0.6, 0.2), Color(1, 0.85, 0.4), Color(1, 0.75, 0.3)])
			var bm := BoxMesh.new()
			bm.size = Vector3(0.025, 0.025, 0.12)
			bm.material = m
			p.mesh = bm
		3: # confetti raining over the grand avenue
			p.amount = 90
			p.lifetime = 6.0
			p.position = Vector3(0, 7.0, -12)
			p.emission_box_extents = Vector3(10, 1.0, 18)
			p.direction = Vector3(0, -1, 0)
			p.spread = 30
			p.gravity = Vector3(0.1, -0.8, 0.6)
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.6
			p.angular_velocity_min = -300
			p.angular_velocity_max = 300
			var qm := BoxMesh.new()
			qm.size = Vector3(0.09, 0.005, 0.06)
			qm.material = m
			p.mesh = qm
	p.preprocess = p.lifetime
	_atmo.add_child(p)

# ---------------------------------------------------------------- Ancient Unicycle Robots

func _style_enemies() -> void:
	var cfg: Dictionary = phases[phase]
	for en in game.enemy_nodes:
		if not is_instance_valid(en):
			continue
		var styled_phase: int = en.get_meta("l4_phase", 0)
		var reroll: bool = en.get_meta("l4_dead", false) and not en.has_meta("is_hit")
		if styled_phase == phase and not reroll:
			continue
		en.set_meta("l4_dead", false)
		_make_robot(en, _roll_variant(cfg["variants"]))
		en.set_meta("l4_phase", phase)

func _roll_variant(table: Dictionary) -> String:
	var total := 0
	for k in table:
		total += int(table[k])
	var r := randi() % maxi(total, 1)
	for k in table:
		r -= int(table[k])
		if r < 0:
			return k
	return "normal"

func _make_robot(en: Node3D, variant: String) -> void:
	DRESS.strip(en)
	var old := en.get_node_or_null("L4Robot")
	if old:
		en.remove_child(old)
		old.queue_free()
	# the zombie rig stays (it drives the AI and animation timing) but is never drawn
	for mi in en.find_children("*", "MeshInstance3D", true, false):
		mi.visible = false
	var model_file: String = {"zigzag": "robot_normal", "fast": "robot_fast", "long": "robot_long", "armor": "robot_armor", "ranged": "robot_ranged", "jumper": "robot_jumper"}.get(variant, "robot_normal")
	var robot: Node3D = load(L4 + model_file + ".scn").instantiate()
	robot.name = "L4Robot"
	en.add_child(robot)
	en.set_meta("l4_variant", variant)
	var data: Dictionary = game.enemy_data.get(en, {})
	match variant:
		"fast":
			data["run_speed"] = data.get("run_speed", 1.65) * 1.4
			data["walk_speed"] = data.get("walk_speed", 0.8) * 1.3
			data["max_lateral_speed"] = data.get("max_lateral_speed", 1.3) * 1.35
		"armor":
			data["hp"] = game.enemy_max_hp + 1
	en.set_meta("l4_cd", randf_range(1.0, 3.0))
	robots_styled += 1

func _animate_enemies(delta: float) -> void:
	for en in game.enemy_nodes:
		if not is_instance_valid(en):
			continue
		var robot: Node3D = en.get_node_or_null("L4Robot")
		if robot == null:
			continue
		var data: Dictionary = game.enemy_data.get(en, {})
		var id: float = float(en.get_instance_id() % 97)
		var last_z: float = en.get_meta("l4_z", en.position.z)
		var vz: float = (en.position.z - last_z) / maxf(delta, 0.001)
		en.set_meta("l4_z", en.position.z)
		var wheel: Node3D = robot.get_node_or_null("Wheel")
		var body: Node3D = robot.get_node_or_null("Body")
		if en.has_meta("is_hit"):
			if not en.get_meta("l4_dead", false):
				en.set_meta("l4_dead", true)
				_robot_breaks(en)
			if body:
				body.rotation.z += delta * 8.0
			continue
		var variant: String = en.get_meta("l4_variant", "normal")
		var st: String = data.get("state", "idle")
		if wheel:
			wheel.rotation.x += vz / 0.5 * delta
		if body:
			# balancing on one wheel: lean with speed, wobble side to side
			var lean := clampf(vz * 0.02, -0.25, 0.25) + (0.2 if st == "attack" else 0.0)
			body.rotation.x = lerpf(body.rotation.x, lean, delta * 6.0)
			body.rotation.z = sin(game.game_clock * 3.2 + id) * 0.07
			# hit flinch: jolt back when the hp drops
			var hp: int = data.get("hp", 2)
			if hp < en.get_meta("l4_hp", hp):
				body.rotation.x = -0.55
				game._spawn_hit_sparks(en.global_position + Vector3(0, 2.0, 0))
			en.set_meta("l4_hp", hp)
			var head: Node3D = body.get_node_or_null("Head")
			if head:
				head.rotation.y = sin(game.game_clock * 1.3 + id) * 0.35 if st != "attack" else 0.0
				head.rotation.z = sin(game.game_clock * 7.0 + id) * 0.05 if st == "attack" else 0.0
			_animate_arms(body, st, id, delta)
		# variant behaviour
		match variant:
			"zigzag":
				if st == "chase" or st == "walk":
					en.position.x = clampf(en.position.x + sin(game.game_clock * 3.4 + id) * 2.4 * delta, -game.enemy_x_limit, game.enemy_x_limit)
			"jumper":
				_robot_hop(en, st, delta)
			"ranged":
				_robot_shoot(en, st, delta)

func _animate_arms(body: Node3D, st: String, id: float, delta: float) -> void:
	var t: float = game.game_clock
	for side in [-1.0, 1.0]:
		var sname := "L" if side > 0 else "R"
		var arm: Node3D = body.get_node_or_null("Arm" + sname)
		if arm == null:
			continue
		var fore: Node3D = arm.get_node_or_null("Forearm" + sname)
		var ax := 0.0
		var fx := -0.7
		match st:
			"attack": # alternating hammer punches
				var ph := t * 13.0 + (0.0 if side > 0 else PI)
				ax = -1.9 + sin(ph) * 0.9
				fx = -0.3 + cos(ph) * 0.3
			"chase": # claws out, snapping
				ax = -1.25 + sin(t * 6.0 + side) * 0.15
				fx = -0.5 + sin(t * 12.0 + id) * 0.2
			_:
				ax = -0.35 + sin(t * 1.5 + id + side) * 0.12
		arm.rotation.x = lerp_angle(arm.rotation.x, ax, delta * 12.0)
		if fore:
			fore.rotation.x = lerp_angle(fore.rotation.x, fx, delta * 12.0)

func _robot_hop(en: Node3D, st: String, delta: float) -> void:
	var hop_t: float = en.get_meta("l4_hop", -1.0)
	if hop_t < 0.0:
		var cd: float = en.get_meta("l4_cd", 2.0) - delta
		en.set_meta("l4_cd", cd)
		if cd <= 0.0 and (st == "chase" or st == "attack") and en.position.z > -14.0 and en.position.z < -3.0:
			en.set_meta("l4_hop", 0.0)
			en.set_meta("l4_cd", randf_range(2.2, 3.2))
		return
	hop_t += delta
	var k := hop_t / 0.7
	en.position.y = sin(clampf(k, 0, 1) * PI) * 1.5
	en.position.z += 3.2 * delta # leaps forward to ram the player
	if k >= 1.0:
		en.position.y = 0.0
		en.set_meta("l4_hop", -1.0)
		game.camera_shake_time = maxf(game.camera_shake_time, 0.05)
	else:
		en.set_meta("l4_hop", hop_t)

# Mid-range robots fire a bolt straight down their lane after a short line telegraph
func _robot_shoot(en: Node3D, st: String, delta: float) -> void:
	var cd: float = en.get_meta("l4_cd", 2.0) - delta
	en.set_meta("l4_cd", cd)
	var z := en.position.z
	if cd > 0.0 or z > -6.0 or z < -18.0 or st == "idle":
		return
	en.set_meta("l4_cd", randf_range(2.6, 3.6))
	var x := en.position.x
	var tele := TELE.spawn(game, "rect", Vector3(x, 0, z + 0.8), {"dir": Vector3(0, 0, 1), "width": 1.0, "length": -z + 1.5}, 0.65)
	tele.name = "L4BoltTelegraph"
	get_tree().create_timer(0.65).timeout.connect(func():
		if is_instance_valid(en) and not en.has_meta("is_hit") and not game.enemies_suspended:
			_fire_bolt(Vector3(en.position.x, 1.8, en.position.z + 0.8))
	)

func _fire_bolt(from: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.5, 0.15)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.15)
	m.emission_energy_multiplier = 4.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	mi.mesh = sm
	mi.name = "L4Bolt"
	game.add_child(mi)
	mi.position = from
	_bolts.append({"node": mi, "hit": false})
	SoundManager.play_zap(game, -6.0)

func _update_bolts(delta: float) -> void:
	for b in _bolts.duplicate():
		var n = b["node"]
		if not is_instance_valid(n):
			_bolts.erase(b)
			continue
		var prev_z: float = n.position.z
		n.position.z += 17.0 * delta
		n.position.y = move_toward(n.position.y, 1.1, delta)
		var pz: float = game.player_rig.global_position.z
		if not b["hit"] and prev_z <= pz and n.position.z > pz:
			b["hit"] = true
			if abs(game.player_rig.global_position.x - n.position.x) < 0.65:
				game._damage_player(1, 0.2)
				game._spawn_hit_sparks(n.global_position)
		if n.position.z > 6.0 or game.arena_mode:
			n.queue_free()
			_bolts.erase(b)

func _robot_breaks(en: Node3D) -> void:
	var pos := en.global_position + Vector3(0, 1.6, 0)
	_splash(pos, Color(1.0, 0.8, 0.2, 1.0))
	_splash(pos, Color(0.35, 0.33, 0.3, 1.0))
	SoundManager.play_zap(game, -10.0)

func _confetti_burst(world_pos: Vector3, n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 2.0
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -6, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.5, 1), Color(0.3, 0.9, 0.4), Color(1, 0.4, 0.8)])
	p.color_initial_ramp = ramp
	var qm := BoxMesh.new()
	qm.size = Vector3(0.14, 0.01, 0.09)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = m
	p.mesh = qm
	game.add_child(p)
	p.global_position = world_pos
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(p.queue_free)

# Public for bosses: everything blinks harder (Carnival Cyclone / deaths)
var light_frenzy: float = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if game.is_paused or game.is_game_over:
		return
	light_frenzy = maxf(0.0, light_frenzy - delta)
	# blinking carnival bulbs and flickering neon: animate the shared light materials
	for b in _bulbs:
		var m: StandardMaterial3D = b[0]
		var base: float = b[1]
		var ph: float = b[2]
		var speed := 18.0 if light_frenzy > 0.0 else 3.5
		var k := 0.55 + 0.45 * sin(_t * speed + ph)
		if randf() < 0.01:
			k = 0.15 # a dying bulb flickers out for a frame
		m.emission_energy_multiplier = base * (0.5 + k * (1.6 if light_frenzy > 0.0 else 0.8))
	for s in _spinners:
		var n = s[0]
		if is_instance_valid(n):
			n.rotate_object_local(s[1], s[2] * delta)
	_update_bolts(delta)

# Level 4 robots hit harder than Level 3 zombies in the grand carnival
func _apply_zombie_profile(cfg: Dictionary) -> void:
	super._apply_zombie_profile(cfg)
	game.enemy_contact_damage = cfg.get("contact_damage", 1)
