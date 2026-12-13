extends Node

## Runs Level 3 "THE CURSED WILDERNESS" on top of gameplay_scene.gd:
##   Phase 1 THE INFECTED FOREST -> boss FOREST ZOMBIE (16 hits) at 500 points
##   Phase 2 THE TOXIC SWAMP     -> boss SWAMP CROCODILE ZOMBIE (32 hits) at 1500 phase points
##   Phase 3 THE CURSED RIVER    -> boss GIANT ANACONDA ZOMBIE (64 hits) at 1500 phase points.
##                                  The player rides a boat down the river; zombies swim up beside it.
## Each phase is a run along a themed trail with its own zombies; reaching the score shows
## BOSS INCOMING, pauses regular zombies and moves the fight into an open arena where the player
## can walk freely (A/D + W/S). Beating the boss transitions to the next phase; beating the last
## one wins the level. Phases are strictly sequential; dying restarts the current phase (checkpoint).

const Levels = preload("res://scripts/level_manager.gd")
const DRESS = preload("res://scripts/level3/zombie_dress.gd")
const WATER_SHADER := preload("res://assets/shaders/water_flow.gdshader")
const WILD := "res://scenes/wilderness/"

const PHASES := {
	1: {
		"title": "THE INFECTED FOREST", "short": "HUTAN TERINFEKSI",
		"boss_score": 500, "boss_script": "res://scripts/level3/forest_boss.gd", "arena": "forest_arena.scn",
		"segments": ["forest_segment_a.scn", "forest_segment_b.scn", "forest_segment_c.scn"], "backdrop": "forest_backdrop.scn",
		"obstacles": ["obstacle_log.scn", "obstacle_stump.scn", "obstacle_mossrock.scn", "obstacle_log.scn", "obstacle_stump.scn", "obstacle_rock.scn", "obstacle_log.scn", "obstacle_mossrock.scn"],
		"zombie_scale": 2.6, "zombie_hp": 2, "zombie_reach": 2.0, "zombie_speed": 0.9, "zombies": Vector2i(3, 6),
		"sky_top": Color(0.04, 0.07, 0.05), "sky_horizon": Color(0.2, 0.26, 0.18), "ambient": Color(0.36, 0.46, 0.34), "ambient_e": 0.45,
		"fog": Color(0.12, 0.17, 0.12), "fog_d": 0.03, "sun": Color(1.0, 0.9, 0.7), "sun_e": 0.55,
		"water": false,
	},
	2: {
		"title": "THE TOXIC SWAMP", "short": "RAWA BERACUN",
		"boss_score": 1500, "boss_script": "res://scripts/level3/croc_boss.gd", "arena": "swamp_arena.scn",
		"segments": ["swamp_segment_a.scn", "swamp_segment_b.scn", "swamp_segment_c.scn"], "backdrop": "swamp_backdrop.scn",
		"obstacles": ["obstacle_stump.scn", "obstacle_mossrock.scn", "obstacle_log.scn", "obstacle_stump.scn", "obstacle_mossrock.scn", "obstacle_stump.scn", "obstacle_log.scn", "obstacle_mossrock.scn"],
		"zombie_scale": 1.55, "zombie_hp": 2, "zombie_reach": 1.35, "zombie_speed": 0.75, "zombies": Vector2i(4, 8),
		"sky_top": Color(0.07, 0.09, 0.05), "sky_horizon": Color(0.3, 0.34, 0.2), "ambient": Color(0.42, 0.47, 0.32), "ambient_e": 0.45,
		"fog": Color(0.2, 0.25, 0.15), "fog_d": 0.045, "sun": Color(0.75, 0.85, 0.55), "sun_e": 0.35,
		"water": true, "water_deep": Color(0.07, 0.1, 0.05), "water_shallow": Color(0.25, 0.27, 0.12), "water_flow": Vector2(0.02, 0.05), "water_x": Vector2(-70, 70), "water_y": -0.06,
	},
	3: {
		"title": "THE CURSED RIVER", "short": "SUNGAI TERKUTUK",
		"boss_score": 1500, "boss_script": "res://scripts/level3/anaconda_boss.gd", "arena": "river_pool_arena.scn",
		"segments": ["riverbank_segment_a.scn", "riverbank_segment_b.scn", "riverbank_segment_c.scn"], "backdrop": "riverbank_backdrop.scn",
		"obstacles": [], # on the boat: nothing to run into, the danger is in the water
		"zombie_scale": 1.25, "zombie_hp": 2, "zombie_reach": 1.3, "zombie_speed": 1.0, "zombies": Vector2i(4, 8),
		"sky_top": Color(0.05, 0.04, 0.08), "sky_horizon": Color(0.36, 0.17, 0.2), "ambient": Color(0.36, 0.33, 0.44), "ambient_e": 0.5,
		"fog": Color(0.16, 0.12, 0.16), "fog_d": 0.026, "sun": Color(0.85, 0.55, 0.55), "sun_e": 0.45,
		"water": true, "water_deep": Color(0.03, 0.06, 0.08), "water_shallow": Color(0.12, 0.2, 0.24), "water_flow": Vector2(0.0, -0.9), "water_x": Vector2(-80, 80), "water_y": -0.45,
		"boat": true, "boss_pos": Vector3.ZERO,
	},
}

var game: Node3D
var phase: int = 1
var state: String = "run"   # run | incoming | arena_intro | arena | boss_dead | transition | done
var phase_start_score: int = 0
var boss: Node3D = null
var arena_root: Node3D = null
var _pz: float = 6.0          # player's arena-local Z
var _backdrop: Node3D = null
var _water: MeshInstance3D = null
var _atmo: Node3D = null
var _base_env: Environment
var _t: float = 0.0
var _boat: Node3D = null       # phase 3: the boat the player rides (world origin = player row)
const BOAT_SCN := "res://scenes/wilderness/river_boat_model.scn"
const SWIM_X := 2.6            # river zombies swim along the boat's sides at this |x|
const BOAT_RUN_Z := -2.0       # boat centre ahead of the player while running: the player stands at the stern
var boss_spawned: int = 0     # tests
var last_boss_bonus: int = 0  # tests: BP paid by the last boss
var phases: Dictionary = PHASES   # subclasses (Level 4) swap in their own phase table
var asset_dir: String = WILD      # where phase tiles, arenas and obstacles are loaded from

# ---- hooks a subclass (another level built on this director) overrides
func _get_checkpoint() -> int:
	return Levels.level3_checkpoint

func _set_checkpoint(n: int) -> void:
	Levels.level3_checkpoint = n

func _phase_color(n: int) -> Color:
	return Color(0.75, 0.95, 0.6) if n == 1 else (Color(0.7, 0.85, 0.4) if n == 2 else Color(0.95, 0.5, 0.45))

func _finish_level() -> void:
	game._trigger_victory()

# UI
var _ui: CanvasLayer
var _phase_box: VBoxContainer
var _phase_label: Label
var _progress: ProgressBar
var _progress_label: Label
var _boss_box: VBoxContainer
var _boss_label: Label
var _boss_hits_label: Label
var _boss_segments: HBoxContainer
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _incoming_flash: ColorRect

func setup(g: Node3D) -> void:
	game = g
	_base_env = (game.get_node("WorldEnvironment") as WorldEnvironment).environment
	if game.has_node("DistantHills"):
		game.get_node("DistantHills").visible = false
	_build_ui()
	phase = clampi(_get_checkpoint(), 1, 3)
	_enter_phase(phase, true)

# ---------------------------------------------------------------- coordinates for bosses

func player_local() -> Vector3:
	return Vector3(game.lane_x, 0.0, _pz)

func player_world() -> Vector3:
	return game.player_rig.global_position

func shake(t: float) -> void:
	game.camera_shake_time = max(game.camera_shake_time, t)

# ---------------------------------------------------------------- phases

func _enter_phase(n: int, first: bool) -> void:
	phase = n
	_set_checkpoint(n)
	var cfg: Dictionary = phases[n]
	_apply_environment(cfg)
	_apply_obstacles(cfg)
	_apply_zombie_profile(cfg)
	phase_start_score = game.score
	game.phase_kill_bp = 0 # the boss of this phase doubles what is earned from here on
	game.survival_time = 0.0
	state = "run"
	_phase_box.visible = true
	_boss_box.visible = false
	_update_phase_ui()
	var delay := 3.2 if first else 0.4
	get_tree().create_timer(delay).timeout.connect(func():
		var sub: String = cfg["short"] if not (first and n > 1) else "CHECKPOINT - " + cfg["short"]
		_show_banner("FASE %d / 3" % n, cfg["title"] + "\n" + sub, _phase_color(n), 2.6)
	)

func _apply_environment(cfg: Dictionary) -> void:
	var segs: Array = []
	for s in cfg["segments"]:
		segs.append(load(asset_dir + s))
	game._swap_roadside_tiles(segs)
	game._rebuild_track_nodes()
	for child in game.get_node("StreetTiles").get_children():
		if String(child.name).begins_with("Street"):
			child.visible = false # the asphalt road tiles: the trail is part of the wilderness tiles
	if _backdrop and is_instance_valid(_backdrop):
		_backdrop.queue_free()
	_backdrop = load(asset_dir + cfg["backdrop"]).instantiate()
	game.add_child(_backdrop)
	var we: WorldEnvironment = game.get_node("WorldEnvironment")
	var env: Environment = _base_env.duplicate()
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material.duplicate()
	sky_mat.sky_top_color = cfg["sky_top"]
	sky_mat.sky_horizon_color = cfg["sky_horizon"]
	sky_mat.ground_horizon_color = cfg["sky_horizon"].darkened(0.4)
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.03)
	env.sky = env.sky.duplicate()
	env.sky.sky_material = sky_mat
	env.ambient_light_color = cfg["ambient"]
	env.ambient_light_energy = cfg["ambient_e"]
	env.fog_light_color = cfg["fog"]
	env.fog_density = cfg["fog_d"]
	env.glow_bloom = 0.15
	we.environment = env
	var sun: DirectionalLight3D = game.get_node("DirectionalLight3D")
	sun.light_color = cfg["sun"]
	sun.light_energy = cfg["sun_e"]
	# One long water plane (swamp all around / river on the right), scrolled with the ground
	if _water and is_instance_valid(_water):
		_water.queue_free()
		_water = null
	if cfg["water"]:
		var x0: float = cfg["water_x"].x
		var x1: float = cfg["water_x"].y
		var pm := PlaneMesh.new()
		pm.size = Vector2(x1 - x0, 260)
		var sm := ShaderMaterial.new()
		sm.shader = WATER_SHADER
		sm.set_shader_parameter("deep_color", cfg["water_deep"])
		sm.set_shader_parameter("shallow_color", cfg["water_shallow"])
		sm.set_shader_parameter("flow", cfg["water_flow"])
		pm.material = sm
		_water = MeshInstance3D.new()
		_water.name = "L3Water"
		_water.mesh = pm
		_water.position = Vector3((x0 + x1) * 0.5, cfg["water_y"], -100)
		game.add_child(_water)
	_set_atmosphere(phase)
	_setup_boat(cfg.get("boat", false))

# Phase 3: the player stands on a boat drifting down the river (the world scrolls past it)
func _setup_boat(on: bool) -> void:
	if _boat and is_instance_valid(_boat):
		_boat.queue_free()
	_boat = null
	game.boat_mode = on
	game.enemy_x_limit = SWIM_X + 0.05 if on else 2.1
	if not on:
		return
	_boat = load(BOAT_SCN).instantiate()
	_boat.name = "L3Boat"
	game.add_child(_boat)
	# bow wake and stern foam
	for side in [-1.0, 1.0]:
		var w := _spray(Vector3(side * 1.4, -0.4, -4.6), Vector3(side * 0.8, 0.5, 0.6), 26, 0.9)
		_boat.add_child(w)
	var foam := _spray(Vector3(0, -0.42, 3.4), Vector3(0, 0.25, 1.0), 30, 1.2)
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	foam.emission_box_extents = Vector3(2.0, 0.05, 0.3)
	_boat.add_child(foam)

func _spray(pos: Vector3, dir: Vector3, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Wake"
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.direction = dir.normalized()
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -6, 3.5)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.82, 0.85, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	return p

# Gentle rocking on the current; the boat follows the arena while the boss fight holds the world
func _animate_boat(delta: float) -> void:
	if not _boat or not is_instance_valid(_boat):
		return
	_boat.position.y = sin(_t * 1.3) * 0.045
	_boat.rotation.z = sin(_t * 0.9) * 0.022 + (game.steer_velocity / maxf(game.steer_speed, 0.01)) * -0.015
	_boat.rotation.x = sin(_t * 1.1 + 0.7) * 0.012
	# running: the boat sits ahead of the player, who rides at the stern; in the boss arena the
	# boat is the arena centre and the player walks the deck (starting at the same stern spot)
	_boat.position.z = arena_root.position.z if (arena_root and is_instance_valid(arena_root)) else BOAT_RUN_Z
	var moving: bool = not game.arena_mode
	for w in _boat.get_children():
		if w is CPUParticles3D:
			w.speed_scale = 1.0 if moving else 0.35

func _set_atmosphere(n: int) -> void:
	if _atmo and is_instance_valid(_atmo):
		_atmo.queue_free()
	_atmo = Node3D.new()
	_atmo.name = "L3Atmosphere"
	game.add_child(_atmo)
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 3.0, -10)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 2.5, 16)
	var mesh := BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match n:
		1: # falling leaves
			p.amount = 70
			p.lifetime = 8.0
			p.direction = Vector3(0.3, -1, 0.2)
			p.gravity = Vector3(0.2, -0.4, 0.6)
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.6
			p.angular_velocity_min = -180
			p.angular_velocity_max = 180
			mesh.size = Vector3(0.08, 0.005, 0.05)
			m.albedo_color = Color(0.42, 0.32, 0.12)
		2: # swamp fireflies
			p.amount = 60
			p.lifetime = 6.0
			p.position.y = 1.5
			p.emission_box_extents = Vector3(9, 1.2, 16)
			p.direction = Vector3(0, 1, 0)
			p.spread = 180
			p.gravity = Vector3(0, 0.0, 0.5)
			p.initial_velocity_min = 0.05
			p.initial_velocity_max = 0.3
			mesh.size = Vector3(0.04, 0.04, 0.04)
			m.albedo_color = Color(0.7, 1.0, 0.4)
		3: # cursed red embers drifting over the river
			p.amount = 60
			p.lifetime = 6.0
			p.position.y = 1.4
			p.emission_box_extents = Vector3(9, 1.2, 16)
			p.direction = Vector3(0, 1, 0)
			p.spread = 120
			p.gravity = Vector3(0, 0.08, 0.5)
			p.initial_velocity_min = 0.05
			p.initial_velocity_max = 0.25
			mesh.size = Vector3(0.035, 0.035, 0.035)
			m.albedo_color = Color(1.0, 0.35, 0.25)
	p.preprocess = p.lifetime
	mesh.material = m
	p.mesh = mesh
	_atmo.add_child(p)

func _apply_obstacles(cfg: Dictionary) -> void:
	var parent: Node3D = game.get_node("StreetTiles/Obstacles")
	for old in parent.get_children():
		parent.remove_child(old)
		old.queue_free()
	game.obstacle_nodes.clear()
	var lanes := [-1.8, 0.9, 1.8, -0.9, 0.9, -1.8, 0.0, 1.8]
	var i := 0
	for file in cfg["obstacles"]:
		var obs: Node3D = load(asset_dir + file).instantiate()
		obs.name = "%s%d" % [obs.name, i]
		var wide: bool = game._get_obstacle_extents(obs).x > 0.5
		var x: float = lanes[i % lanes.size()]
		if wide and abs(x) < 0.1:
			x = 0.9
		obs.position = Vector3(x, 0, -16.0 - i * 9.0)
		parent.add_child(obs)
		game.obstacle_nodes.append(obs)
		i += 1

func _apply_zombie_profile(cfg: Dictionary) -> void:
	game.zombie_base_scale = cfg["zombie_scale"]
	game.enemy_max_hp = cfg["zombie_hp"]
	game.zombie_reach = cfg["zombie_reach"]
	game.zombie_speed_mult = cfg["zombie_speed"]
	game.BASE_ZOMBIE_COUNT = cfg["zombies"].x
	game.MAX_ZOMBIE_COUNT = cfg["zombies"].y
	for en in game.enemy_nodes:
		if is_instance_valid(en):
			en.visible = true
			en.remove_meta("l3_phase")
			game._recycle_enemy(en)

# Restyle zombies (including clones spawned later) for the current phase
func _style_enemies() -> void:
	for en in game.enemy_nodes:
		if not is_instance_valid(en) or en.get_meta("l3_phase", 0) == phase:
			continue
		DRESS.strip(en)
		match phase:
			1: DRESS.dress_forest(en, false)
			2: DRESS.dress_swamp(en)
			3: DRESS.dress_river(en, false)
		en.set_meta("l3_phase", phase)
		if not en.has_meta("is_hit"):
			en.scale = Vector3.ONE * game.zombie_base_scale

# Per-frame flavour: hunched, swaying forest walkers; swamp zombies rising out of the water
func _animate_enemies(delta: float) -> void:
	for en in game.enemy_nodes:
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		match phase:
			1:
				en.rotation.x = 0.16 + sin(_t * 2.4 + en.get_instance_id() % 7) * 0.05
				en.rotation.z += sin(_t * 3.1 + en.get_instance_id() % 5) * 0.004
			2:
				if en.position.z < -31.0:
					en.set_meta("risen", false)
					en.position.y = -2.6 * game.zombie_base_scale * 0.6
				elif not en.get_meta("risen", false) and not en.has_meta("rising"):
					_rise_from_water(en)
			3:
				_animate_swimmer(en, delta)
			_:
				en.rotation.x = 0.0

# River zombies: swim up along the boat's sides, head and shoulders above the water, surface with
# a splash, then rear up out of the water to claw over the rail (only the player standing on that
# side of the deck can be reached - step to the middle or the other side to dodge).
# Some of them (at most MAX_ABOARD at a time) climb aboard as they pass the front half of the boat:
# reach for the rail, haul themselves over it, land on the deck and walk down it to the player at
# the stern. A boarder that is not cut down within ABOARD_TIME jumps back into the river.
const BOARD_Z_MIN := -4.4      # stretch of straight rail ahead of the player where they climb on
const BOARD_Z_MAX := -2.4
const BOARD_CHANCE := 0.6
const MAX_ABOARD := 2
const CLIMB_TIME := 1.15
const ABOARD_TIME := 8.0
const RAIL_X := 2.75           # hanging on the outside of the gunwale
const DECK_X := 1.95           # standing just inside it
const DECK_WALK := 1.3         # m/s down the deck towards the player
var boarders_started: int = 0  # tests

func _animate_swimmer(en: Node3D, delta: float) -> void:
	var bs: String = en.get_meta("l3_board", "")
	if en.position.z < -20.0 and (bs != "" or en.has_meta("l3_board_rolled")):
		# recycled far up the river: a fresh swimmer again
		bs = ""
		en.set_meta("l3_board", "")
		en.remove_meta("l3_board_rolled")
	if bs in ["climb", "aboard", "jump_off"]:
		_animate_boarder(en, bs, delta)
		return
	var side: float = en.get_meta("river_side", 0.0)
	if side == 0.0 or abs(en.position.x) < SWIM_X - 0.3:
		side = signf(en.position.x) if abs(en.position.x) > 0.1 else (1.0 if en.get_instance_id() % 2 == 0 else -1.0)
		en.set_meta("river_side", side)
	var id := float(en.get_instance_id() % 97)
	en.position.x = side * SWIM_X + sin(_t * 1.4 + id) * 0.06
	var st: String = game.enemy_data.get(en, {}).get("state", "")
	var far: bool = en.position.z < -27.0
	var target_y := -2.9 if far else (-0.95 if st == "attack" else -1.6)
	if not far and not en.get_meta("surfaced", false):
		en.set_meta("surfaced", true)
		_splash(en.global_position + Vector3(0, 0.6, 0), Color(0.45, 0.55, 0.6, 0.8))
		SoundManager.play_splash(game)
	elif far:
		en.set_meta("surfaced", false)
	en.position.y = move_toward(en.position.y, target_y, delta * (3.5 if st == "attack" else 2.2))
	if st == "attack":
		# rear up and lean over the rail toward the deck
		en.rotation.y = lerp_angle(en.rotation.y, -side * PI * 0.5 * 0.6, delta * 8.0)
		en.rotation.x = lerpf(en.rotation.x, 0.1, delta * 6.0)
		en.rotation.z = lerpf(en.rotation.z, side * 0.25, delta * 6.0)
	else:
		# swimming: body tilted forward, rolling with each stroke
		en.rotation.x = lerpf(en.rotation.x, 0.75, delta * 4.0)
		en.rotation.z = sin(_t * 3.2 + id) * 0.12
	# passing the front half of the boat: maybe climb aboard
	var in_zone: bool = en.position.z > BOARD_Z_MIN and en.position.z < BOARD_Z_MAX
	if bs == "" and in_zone and not en.has_meta("l3_board_rolled") and st in ["chase", "attack", "walk"] and game.boat_mode and not game.arena_mode:
		en.set_meta("l3_board_rolled", true)
		if _count_aboard() < MAX_ABOARD and randf() < BOARD_CHANCE:
			start_climb(en)

func _count_aboard() -> int:
	var n := 0
	for e in game.enemy_nodes:
		if is_instance_valid(e) and not e.has_meta("is_hit") and e.get_meta("l3_board", "") in ["climb", "aboard"]:
			n += 1
	return n

func start_climb(en: Node3D) -> void:
	var side: float = en.get_meta("river_side", 0.0)
	if side == 0.0:
		side = signf(en.position.x) if en.position.x != 0.0 else 1.0
	en.set_meta("river_side", side)
	en.set_meta("l3_board", "climb")
	en.set_meta("l3_board_rolled", true)
	en.set_meta("l3_board_t", 0.0)
	en.set_meta("l3_deck_z", clampf(en.position.z, BOARD_Z_MIN, BOARD_Z_MAX))
	boarders_started += 1
	_splash(en.global_position + Vector3(0, 0.4, 0), Color(0.45, 0.55, 0.6, 0.8))
	SoundManager.play_splash(game)
	SoundManager.play_zombie_growl(game)

func _play_anim(en: Node3D, anim: String, spd: float) -> void:
	var ap: AnimationPlayer = game.enemy_data.get(en, {}).get("anim_player", null)
	if ap and ap.has_animation(anim):
		if ap.current_animation != anim:
			ap.play(anim, 0.12)
		ap.speed_scale = spd

func _animate_boarder(en: Node3D, bs: String, delta: float) -> void:
	var side: float = en.get_meta("river_side", 1.0)
	var t: float = en.get_meta("l3_board_t", 0.0) + delta
	en.set_meta("l3_board_t", t)
	var deck_y: float = _boat.position.y if _boat and is_instance_valid(_boat) else 0.0
	var dz: float = en.get_meta("l3_deck_z", -3.0)
	match bs:
		"climb":
			var k := t / CLIMB_TIME
			en.position.z = dz
			en.rotation.y = -side * PI * 0.5 # face into the boat
			en.rotation.z = 0.0
			if k < 0.32:
				# surges up out of the water, arms up for the gunwale
				var a := ease(k / 0.32, 0.4)
				_play_anim(en, "Jump", 0.9)
				en.position.x = side * RAIL_X
				en.position.y = lerpf(-1.6, -0.7, a)
				en.rotation.x = lerpf(0.75, -0.2, a)
			elif k < 0.78:
				# hauls itself over the rail, bent double, legs still in the water
				var a := (k - 0.32) / 0.46
				_play_anim(en, "Crawl", 1.7)
				en.position.x = side * lerpf(RAIL_X, DECK_X + 0.15, a)
				en.position.y = lerpf(-0.7, deck_y + 0.05, a) + sin(a * PI) * 0.35
				en.rotation.x = lerpf(-0.2, 0.95, minf(a * 1.6, 1.0))
			else:
				# gets a foot on the deck and stands up, dripping
				var a := clampf((k - 0.78) / 0.22, 0.0, 1.0)
				_play_anim(en, "Jump_Land", 1.0)
				en.position.x = side * lerpf(DECK_X + 0.15, DECK_X, a)
				en.position.y = deck_y
				en.rotation.x = lerpf(0.95, 0.0, a)
			if k >= 1.0:
				en.set_meta("l3_board", "aboard")
				en.set_meta("l3_board_t", 0.0)
				_splash(en.global_position + Vector3(0, 0.3, 0), Color(0.45, 0.55, 0.6, 0.6))
				game.camera_shake_time = maxf(game.camera_shake_time, 0.06)
		"aboard":
			# walks down the deck to just in front of the player (normal attack rules from there)
			var stop_z: float = game.player_rig.global_position.z - 1.2
			dz = move_toward(dz, stop_z, DECK_WALK * delta)
			en.set_meta("l3_deck_z", dz)
			en.position.z = dz
			en.position.y = deck_y
			en.position.x = clampf(en.position.x, -DECK_X, DECK_X)
			en.rotation.x = lerpf(en.rotation.x, 0.0, delta * 6.0)
			en.rotation.z = _boat.rotation.z if _boat and is_instance_valid(_boat) else 0.0
			if t > ABOARD_TIME:
				en.set_meta("l3_board", "jump_off")
				en.set_meta("l3_board_t", 0.0)
				en.set_meta("l3_jump_from_x", en.position.x)
				var out_side := signf(en.position.x) if abs(en.position.x) > 0.2 else side
				en.set_meta("river_side", out_side)
		"jump_off":
			# leaps back over the side into the river and swims on
			var k := clampf(t / 0.7, 0.0, 1.0)
			var out_side: float = en.get_meta("river_side", side)
			var from_x: float = en.get_meta("l3_jump_from_x", out_side * DECK_X)
			_play_anim(en, "Jump", 0.8)
			en.position.z = dz
			en.position.x = lerpf(from_x, out_side * (SWIM_X + 0.3), k)
			en.position.y = lerpf(deck_y, -1.6, k) + sin(k * PI) * 0.9
			en.rotation.y = out_side * PI * 0.5
			en.rotation.x = lerpf(0.0, 0.8, k)
			if k >= 1.0:
				en.set_meta("l3_board", "done")
				_splash(en.global_position + Vector3(0, 0.5, 0), Color(0.45, 0.55, 0.6, 0.8))
				SoundManager.play_splash(game)

func _rise_from_water(en: Node3D) -> void:
	en.set_meta("rising", true)
	var data: Dictionary = game.enemy_data.get(en, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap and ap.has_animation("Jump_Land"):
		ap.play("Jump_Land", 0.1)
	SoundManager.play_splash(game)
	_splash(en.global_position + Vector3(0, 0.2, 0), Color(0.4, 0.45, 0.25, 0.8))
	var tw: Tween = en.create_tween()
	tw.tween_property(en, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(en):
			en.remove_meta("rising")
			en.set_meta("risen", true)
	)

func _splash(world_pos: Vector3, color: Color) -> void:
	var splash := CPUParticles3D.new()
	splash.one_shot = true
	splash.amount = 24
	splash.lifetime = 0.8
	splash.explosiveness = 0.9
	splash.direction = Vector3.UP
	splash.spread = 40
	splash.initial_velocity_min = 2.0
	splash.initial_velocity_max = 4.0
	splash.gravity = Vector3(0, -9, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	var mm := StandardMaterial3D.new()
	mm.albedo_color = color
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mm
	splash.mesh = sm
	game.add_child(splash)
	splash.global_position = world_pos
	splash.emitting = true
	var tw: Tween = splash.create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(splash.queue_free)

# ---------------------------------------------------------------- frame update

func _process(delta: float) -> void:
	if _cam_dragging and (game.is_paused or game.is_game_over or game.is_victory or not game.free_roam):
		_set_cam_drag(false) # never leave the cursor hidden on a menu
	if game.is_game_over or game.is_victory:
		if boss and is_instance_valid(boss):
			boss.set_process(false)
		return
	if boss and is_instance_valid(boss):
		boss.set_process(not game.is_paused)
	if game.is_paused:
		return
	_t += delta
	_style_enemies()
	_animate_enemies(delta)
	_animate_boat(delta)
	if _water and is_instance_valid(_water):
		var shift: float = game.distance_traveled + (arena_root.position.z if arena_root and is_instance_valid(arena_root) else 0.0)
		(_water.mesh.material as ShaderMaterial).set_shader_parameter("scroll", Vector2(0.0, shift))
	match state:
		"run":
			_update_phase_ui()
			if game.score - phase_start_score >= phases[phase]["boss_score"]:
				_boss_incoming()
		"arena":
			_process_arena(delta)
		"arena_intro", "boss_dead":
			_process_arena_movement(delta)

func _process_arena(delta: float) -> void:
	_process_arena_movement(delta)
	if not boss or not is_instance_valid(boss):
		return
	# The Builder's rampage car rams the boss
	if game.is_builder_driving and boss.distance_to_point(player_world()) < 1.2:
		game._hit_boss("car")
	_process_arena_heal(delta)

# ---------------------------------------------------------------- boss-fight health drop
# Whenever the player is at half HP or less during a boss fight, a medkit drops into the arena
# (away from the boss, a few steps from the player, marked by a green light beam). After it is
# picked up the next one can come HEAL_COOLDOWN seconds later if the player is still low.
const ARENA_HEAL_SCN := preload("res://scenes/items/medkit_pickup.tscn")
const ARENA_HEAL_AMOUNT := 4
const HEAL_COOLDOWN := 9.0
var arena_heal: Node3D = null
var arena_heals_spawned: int = 0   # tests
var _heal_cd: float = 0.0

func _process_arena_heal(delta: float) -> void:
	_heal_cd = maxf(0.0, _heal_cd - delta)
	if arena_heal != null and not is_instance_valid(arena_heal):
		arena_heal = null
		_heal_cd = HEAL_COOLDOWN
	if arena_heal != null or _heal_cd > 0.0 or not boss or not boss.is_alive():
		return
	if game.current_hp * 2 > game.max_hp:
		return
	_spawn_arena_heal()

func _spawn_arena_heal() -> void:
	var p := player_local()
	var best := Vector3.ZERO
	var best_score := -999.0
	var xr: float = game.max_lane - 0.6
	var zmin := -2.6 if game.boat_mode else -12.5
	var zmax := 2.2 if game.boat_mode else 7.0
	for k in 16: # pick a free spot: far from the boss, a short run from the player
		var c := Vector3(randf_range(-xr, xr), 0, randf_range(zmin, zmax))
		var d_player := Vector2(c.x - p.x, c.z - p.z).length()
		var d_boss: float = boss.distance_to_point(arena_root.to_global(c)) if arena_root else 10.0
		var score: float = minf(d_boss, 6.0) - abs(d_player - 3.5)
		if d_player < 1.5:
			score -= 10.0
		if score > best_score:
			best_score = score
			best = c
	var kit: Node3D = ARENA_HEAL_SCN.instantiate()
	kit.name = "ArenaHealth"
	if "heal_amount" in kit:
		kit.heal_amount = ARENA_HEAL_AMOUNT
	arena_root.add_child(kit)
	kit.position = best + Vector3(0, 6.0, 0)
	# drops in from above, with a green beam so it is easy to spot in the fight
	var tw: Tween = kit.create_tween()
	tw.tween_property(kit, "position:y", best.y, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.55
	cyl.height = 7.0
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.3, 1.0, 0.45, 0.22)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = bm
	beam.mesh = cyl
	beam.position.y = 3.5
	kit.add_child(beam)
	game.active_medkits.append(kit)
	arena_heal = kit
	arena_heals_spawned += 1
	SoundManager.play_skill_ready(game)
	_show_banner("", "HEALTH MUNCUL DI ARENA!", Color(0.4, 1.0, 0.5), 1.2)

# Free roam in the boss arena: W/A/S/D (or arrows) move relative to the camera in every direction,
# the player turns to face where it goes (S alone backs off while still facing forward), and the
# camera swings round to follow from behind the player.
var _cam_yaw: float = 0.0
var _cam_pitch: float = CAM_PITCH_DEFAULT
var _cam_dragging: bool = false
const CAM_FOLLOW := 2.2
const CAM_SENS := 0.006            # radians per pixel of mouse drag
const CAM_PITCH_DEFAULT := 0.54    # ~31 deg above the player
const CAM_PITCH_MIN := 0.15
const CAM_PITCH_MAX := 1.1

# Hold the right mouse button and drag to orbit the camera around the player (boss fights only).
# The cursor is hidden while dragging; auto-follow pauses so it never fights the player's hand.
func _input(event: InputEvent) -> void:
	if game == null or not game.free_roam or game.is_paused:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_set_cam_drag(event.pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _cam_dragging:
		# screen pixels, so the feel does not change with the window size / stretch
		var rel: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
		_cam_yaw = wrapf(_cam_yaw - rel.x * CAM_SENS, -PI, PI)
		_cam_pitch = clampf(_cam_pitch + rel.y * CAM_SENS, CAM_PITCH_MIN, CAM_PITCH_MAX)
		get_viewport().set_input_as_handled()

func _set_cam_drag(on: bool) -> void:
	if on == _cam_dragging:
		return
	_cam_dragging = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _process_arena_movement(delta: float) -> void:
	var ix := 0.0
	var iz := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		iz += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		iz -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left") or game._touch_steer_left:
		ix -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right") or game._touch_steer_right:
		ix += 1.0
	var cam_f := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	var cam_r := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw))
	var move := cam_f * iz + cam_r * ix
	var moving := move.length() > 0.1
	var spd := 3.2 if game.boat_mode else 4.6
	if moving:
		move = move.normalized()
		var backing := iz < 0.0 and ix == 0.0
		if backing:
			spd *= 0.75 # back off while still facing the boss
			game.arena_face_yaw = _cam_yaw
		else:
			game.arena_face_yaw = atan2(-move.x, -move.z)
			# swing round behind the player only while it heads forward-ish: pure A/D just strafes
			if move.dot(cam_f) > 0.35 and not _cam_dragging:
				_cam_yaw = lerp_angle(_cam_yaw, game.arena_face_yaw, 1.0 - exp(-CAM_FOLLOW * delta))
		game.lane_x = clampf(game.lane_x + move.x * spd * delta, -game.max_lane, game.max_lane)
		game.player_rig.position.x = game.lane_x
		if game.boat_mode:
			_pz = clampf(_pz + move.z * spd * delta, -2.9, 2.4) # walk the deck, bow to stern
		else:
			_pz = clampf(_pz + move.z * spd * delta, -13.5, 8.0)
	# Solid boss body: push the player back out
	if boss and is_instance_valid(boss) and boss.is_alive() and not game.boat_mode:
		var gap: float = boss.distance_to_point(player_world())
		if gap < 0.35:
			var dir: Vector3 = boss.push_dir_from(player_local())
			var push: float = 0.35 - gap
			_pz += dir.z * push
			game.lane_x = clampf(game.lane_x + dir.x * push, -game.max_lane, game.max_lane)
			game.player_rig.position.x = game.lane_x
	if arena_root and is_instance_valid(arena_root):
		arena_root.position.z = -_pz
	game.arena_moving = moving
	_update_arena_camera(delta, false)

# Third-person camera behind the player (runs after gameplay_scene's own camera code each frame)
func _update_arena_camera(delta: float, snap: bool) -> void:
	var cam: Camera3D = game.camera_node
	if cam == null or not game.free_roam:
		return
	# orbit distance; yaw from behind the player, pitch from the right-mouse drag
	var r := 7.0 if game.boat_mode else 8.4
	var p: Vector3 = game.player_rig.global_position
	var f := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	var want := p - f * r * cos(_cam_pitch) + Vector3(0, r * sin(_cam_pitch), 0)
	var k := 1.0 if snap else 1.0 - exp(-7.0 * delta)
	cam.global_position = cam.global_position.lerp(want, k)
	cam.look_at(p + f * 3.0 + Vector3(0, 1.3, 0), Vector3.UP)
	if game.camera_shake_time > 0.0:
		cam.global_position += Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf_range(-0.06, 0.06))

func _set_free_roam(on: bool) -> void:
	game.free_roam = on
	game.arena_face_yaw = 0.0
	game.current_steer_yaw = 0.0
	game.steer_velocity = 0.0
	_cam_yaw = 0.0
	_cam_pitch = CAM_PITCH_DEFAULT
	_set_cam_drag(false)
	if on:
		_update_arena_camera(0.0, true)
	elif game.camera_node:
		game.camera_node.rotation.y = 0.0 # back to the running camera (gameplay eases the rest back)

# ---------------------------------------------------------------- boss flow

func _boss_incoming() -> void:
	state = "incoming"
	_progress.value = _progress.max_value
	game.enemies_suspended = true
	# regular zombies stop: the ones on screen collapse into the ground
	for en in game.enemy_nodes:
		if is_instance_valid(en) and not en.has_meta("is_hit"):
			en.set_meta("is_hit", true)
			var tw: Tween = en.create_tween()
			tw.tween_property(en, "scale", Vector3(en.scale.x, 0.01, en.scale.z), 0.6)
			tw.tween_callback(func():
				if is_instance_valid(en):
					en.visible = false
			)
	SoundManager.play_boss_incoming(game)
	_incoming_flash.visible = true
	var fl: Tween = create_tween().set_loops(4)
	fl.tween_property(_incoming_flash, "color:a", 0.28, 0.3)
	fl.tween_property(_incoming_flash, "color:a", 0.0, 0.3)
	_show_banner("BOSS INCOMING", "Bersiaplah!", Color(1.0, 0.25, 0.2), 2.4, true)
	get_tree().create_timer(2.6).timeout.connect(_enter_arena)

func _enter_arena() -> void:
	if game.is_game_over or game.is_victory:
		return
	_incoming_flash.visible = false
	var fade: ColorRect = game.fade
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.45)
	await tw.finished
	if game.is_game_over:
		return
	var cfg: Dictionary = phases[phase]
	game.get_node("StreetTiles").visible = false
	for m in game.active_medkits:
		if is_instance_valid(m):
			m.queue_free()
	game.active_medkits.clear()
	arena_root = load(asset_dir + cfg["arena"]).instantiate()
	game.add_child(arena_root)
	# the free-roam camera can look any way: put the phase horizon behind the arena too
	var rear: Node3D = load(asset_dir + cfg["backdrop"]).instantiate()
	rear.name = "RearBackdrop"
	rear.rotation.y = PI
	rear.position.z = 42.0 # its ground starts just past the arena floor
	arena_root.add_child(rear)
	_pz = -BOAT_RUN_Z if game.boat_mode else 6.0 # boat: keep standing at the stern
	arena_root.position = Vector3(0, 0, -_pz)
	game.arena_mode = true
	_set_free_roam(true)
	game.max_lane = 1.9 if game.boat_mode else 7.0
	game.lane_x = 0.0
	game.player_rig.position.x = 0.0
	game.steer_velocity = 0.0
	# A fair start: full health for every boss fight
	game.current_hp = game.max_hp
	game._update_health_bar(false)
	boss = load(cfg["boss_script"]).new()
	boss.director = self
	boss.game = game
	boss.name = "Boss"
	arena_root.add_child(boss)
	boss.position = cfg.get("boss_pos", Vector3(0, 0, -8.0))
	boss.rotation.y = 0.0
	boss.defeated.connect(_on_boss_defeated)
	boss.hits_changed.connect(_on_boss_hits)
	game.boss_target = boss
	boss_spawned += 1
	_phase_box.visible = false
	_build_boss_bar(boss.boss_name, boss.max_hits)
	_boss_box.visible = true
	state = "arena_intro"
	var tw2: Tween = create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.5)
	SoundManager.play_boss_roar(game)
	var how: String = ("W/S/A/D BERGERAK DI PERAHU" if game.boat_mode else "W/S/A/D BERGERAK") + "  -  KLIK KANAN + GESER: PUTAR KAMERA"
	_show_banner(boss.boss_name, "%d PUKULAN UNTUK MENGALAHKANNYA  -  %s" % [boss.max_hits, how], Color(1.0, 0.4, 0.3), 2.0)
	get_tree().create_timer(1.8).timeout.connect(func():
		if state == "arena_intro" and boss and is_instance_valid(boss):
			state = "arena"
			boss.start_fight()
	)

func _on_boss_hits(left: int, total: int) -> void:
	_boss_hits_label.text = "%d / %d" % [left, total]
	for i in _boss_segments.get_child_count():
		var seg: ColorRect = _boss_segments.get_child(i)
		seg.color = Color(0.85, 0.12, 0.08) if i < left else Color(0.15, 0.08, 0.08, 0.8)
	game._add_score(25)
	if game.score_label:
		game.score_label.text = str(game.score)

func _on_boss_defeated() -> void:
	state = "boss_dead"
	game.boss_target = null
	game._add_score(500)
	# Battle Points x2: the boss pays out again everything earned from kills in this phase
	var Profile = load("res://scripts/profile.gd")
	var bonus: int = maxi(game.phase_kill_bp, Profile.BOSS_MIN_BONUS)
	game.add_run_bp(bonus)
	Profile.record_boss()
	game._flush_profile()
	last_boss_bonus = bonus
	SoundManager.play_victory(game)
	shake(0.5)
	_show_banner("BOSS DEFEATED", "%s dikalahkan!  +500 skor  /  BP x2: +%d" % [boss.boss_name, bonus], Color(1.0, 0.85, 0.3), 2.8)
	get_tree().create_timer(3.4).timeout.connect(_after_boss)

func _after_boss() -> void:
	if game.is_game_over:
		return
	if phase >= 3:
		state = "done"
		_set_checkpoint(1)
		_boss_box.visible = false
		_finish_level()
		return
	state = "transition"
	var fade: ColorRect = game.fade
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.6)
	await tw.finished
	_leave_arena()
	_enter_phase(phase + 1, false)
	game.enemies_suspended = false
	var tw2: Tween = create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.6)

func _leave_arena() -> void:
	if arena_root and is_instance_valid(arena_root):
		arena_root.queue_free()
	arena_root = null
	boss = null
	game.arena_mode = false
	_set_free_roam(false)
	game.arena_moving = false
	game.max_lane = 1.8
	game.lane_x = 0.0
	game.player_rig.position.x = 0.0
	game.get_node("StreetTiles").visible = true
	_boss_box.visible = false
	for en in game.enemy_nodes:
		if is_instance_valid(en):
			en.visible = true

# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 2
	add_child(_ui)
	_incoming_flash = ColorRect.new()
	_incoming_flash.color = Color(0.8, 0.0, 0.0, 0.0)
	_incoming_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_incoming_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_incoming_flash.visible = false
	_ui.add_child(_incoming_flash)

	_phase_box = VBoxContainer.new()
	_phase_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_phase_box.offset_left = -230
	_phase_box.offset_right = 230
	_phase_box.offset_top = 14
	_phase_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_phase_box)
	_phase_label = _label("", 16, Color(0.9, 0.95, 0.85))
	_phase_box.add_child(_phase_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(460, 12)
	_progress.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.05, 0.8)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.3, 0.15)
	fill.set_corner_radius_all(6)
	_progress.add_theme_stylebox_override("background", bg)
	_progress.add_theme_stylebox_override("fill", fill)
	_phase_box.add_child(_progress)
	_progress_label = _label("", 12, Color(0.85, 0.82, 0.75))
	_phase_box.add_child(_progress_label)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -330
	_boss_box.offset_right = 330
	_boss_box.offset_top = 10
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	_ui.add_child(_boss_box)
	_boss_label = _label("", 22, Color(1.0, 0.55, 0.45))
	_boss_box.add_child(_boss_label)
	_boss_segments = HBoxContainer.new()
	_boss_segments.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_segments.add_theme_constant_override("separation", 2)
	_boss_box.add_child(_boss_segments)
	_boss_hits_label = _label("", 14, Color(0.95, 0.9, 0.85))
	_boss_box.add_child(_boss_hits_label)

	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.offset_left = -520
	_banner.offset_right = 520
	_banner.offset_top = -150
	_banner.offset_bottom = 10
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_ui.add_child(_banner)
	_banner_title = _label("", 56, Color.WHITE)
	_banner.add_child(_banner_title)
	_banner_sub = _label("", 20, Color(0.95, 0.92, 0.85))
	_banner.add_child(_banner_sub)

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _update_phase_ui() -> void:
	var target: int = phases[phase]["boss_score"]
	var got: int = clampi(game.score - phase_start_score, 0, target)
	_phase_label.text = "FASE %d/3  -  %s" % [phase, phases[phase]["title"]]
	_progress.max_value = target
	_progress.value = got
	_progress_label.text = "BOSS MUNCUL DI %d POIN   (%d / %d)" % [target, got, target]

func _build_boss_bar(name_text: String, total: int) -> void:
	_boss_label.text = name_text
	for c in _boss_segments.get_children():
		c.queue_free()
	var seg_w: float = clampf(600.0 / total - 2.0, 8.0, 34.0)
	for i in total:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(seg_w, 16)
		seg.color = Color(0.85, 0.12, 0.08)
		_boss_segments.add_child(seg)
	_boss_hits_label.text = "%d / %d" % [total, total]

func _show_banner(title: String, sub: String, color: Color, hold: float, urgent: bool = false) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_sub.text = sub
	_banner.scale = Vector2(1.3, 1.3) if urgent else Vector2.ONE
	_banner.pivot_offset = Vector2(520, 80)
	var tw: Tween = create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.25)
	if urgent:
		tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)
