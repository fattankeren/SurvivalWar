extends "res://scripts/level3/boss_base.gd"

## Phase 3 boss: THE DROWNED WARDEN. A gaunt ~4.5 m drowned giant: pale veined skin stretched over
## ribs, a skull face with a gaping jaw under a rotten hood, shredded robes, chains and barnacles,
## dragging a ship anchor. 48 hits, skills every 3.5 s for 25% max HP each.
## Model: scenes/wilderness/warden_boss_model.scn (named pivots, animated procedurally here).
## (Phase 3 was not fully specified in the brief; this boss follows the same rules as the others.)
##   Basic attack  Anchor Swing   - sweeps the anchor across a wide cone in front, 1 HP
##   Skill         Anchor Slam    - anchor raised overhead, crashes down on the player position
##   Skill         Tidal Wave     - screams; a wall of water rolls across the arena, one gap is safe
##   Skill         Drowned Grasp  - drowned hands burst out of the ground around the player

const DRESS = preload("res://scripts/level3/zombie_dress.gd")
const MODEL_SCN := "res://scenes/wilderness/warden_boss_model.scn"
const ATTACK_INTERVAL := 3.5
const SWING_TELEGRAPH := 0.65
const SWING_RANGE := 4.4
const SWING_HALF_ANGLE := 70.0

var _model: Node3D
var _state: String = "idle"
var _t: float = 0.0
var _anim_t: float = 0.0
var _walk: float = 0.0
var _move: float = 0.0
var _attack_clock: float = 2.0
var _basic_cd: float = 1.0
var _attack: String = ""
var _tele: Dictionary = {}
var _wave: Node3D = null
var _wave_hit: bool = false
var _flash: float = 0.0
var _rot_cycle: int = 0
var _twitch: Vector3 = Vector3.ZERO
var _twitch_t: float = 0.0

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(0.45, 0.95, 1.0)
	aura.light_energy = 2.0
	aura.omni_range = 13.0
	aura.position = Vector3(0, 6.0, 3.0)
	add_child(aura)
	boss_name = "THE DROWNED WARDEN"
	max_hits = 48
	hits_left = 48
	hit_radius = 1.2
	aim_height = 3.0
	_model = load_rig(MODEL_SCN)

func start_fight() -> void:
	super.start_fight()
	_state = "stalk"
	damage = int(ceil(game.max_hp * 0.25))
	SoundManager.play_boss_roar(director)

func _process(delta: float) -> void:
	_anim_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
	_update_wave(delta)
	if _state == "dead":
		return
	_animate(delta)
	if not _alive or not _active:
		return
	_t += delta
	_attack_clock -= delta
	_basic_cd -= delta
	match _state:
		"stalk":
			face_player(delta, 2.0)
			var d := dist_to_player()
			if d > 3.6:
				position += forward() * 1.3 * delta
			clamp_to_arena()
			if _attack_clock <= 0.0:
				_begin_attack()
			elif d <= SWING_RANGE - 0.4 and _basic_cd <= 0.0 and _attack_clock > SWING_TELEGRAPH + 0.8:
				_begin_swing()
		"windup":
			if _t >= _tele["t"]:
				_resolve()
		"strike":
			if _t >= _tele.get("strike", 0.4):
				_state = "stalk"
				_t = 0.0

func _begin_swing() -> void:
	_state = "windup"
	_attack = "swing"
	_t = 0.0
	_basic_cd = randf_range(2.0, 2.8)
	face_player(1.0, 100.0)
	var apex := position + forward() * 0.4
	_tele = {"t": SWING_TELEGRAPH, "apex": apex, "dir": forward(), "strike": 0.4}
	warn_cone(apex, forward(), SWING_RANGE, SWING_HALF_ANGLE, SWING_TELEGRAPH)
	SoundManager.play_zombie_growl(director)

func _begin_attack() -> void:
	_attack_clock = ATTACK_INTERVAL
	_t = 0.0
	_state = "windup"
	face_player(1.0, 100.0)
	var p := player_local()
	_rot_cycle = (_rot_cycle + 1) % 3
	match _rot_cycle:
		0:
			_attack = "slam"
			_tele = {"c": p, "r": 2.4, "t": 1.15, "strike": 0.6}
			warn_circle(p, 2.4, 1.15)
			SoundManager.play_zombie_growl(director)
		1:
			_attack = "wave"
			# The wall spans the arena width except a 3.5 m gap somewhere; it rolls towards +Z
			var gap_x := clampf(p.x + randf_range(-3.0, 3.0), -5.5, 5.5)
			var z0 := position.z + 1.5
			_tele = {"gap": gap_x, "z0": z0, "t": 1.0, "strike": 0.7}
			for seg in _wave_segments(gap_x):
				warn_rect(Vector3(seg.x, 0, z0), Vector3(0, 0, 1), seg.y, 22.0, 1.0)
			SoundManager.play_boss_roar(director)
		2:
			_attack = "grasp"
			var spots: Array = [p]
			for k in 3:
				var a := TAU * k / 3.0 + randf()
				spots.append(p + Vector3(cos(a) * 2.2, 0, sin(a) * 2.2))
			_tele = {"spots": spots, "r": 1.25, "t": 1.35, "strike": 0.6}
			for s in spots:
				warn_circle(s, 1.25, 1.35)
			SoundManager.play_boss_roar(director)

# Wall pieces either side of the safe gap: Vector2(center_x, width)
func _wave_segments(gap_x: float) -> Array:
	var half := 8.0
	var gap_half := 1.75
	var segs: Array = []
	var left_w := (gap_x - gap_half) - (-half)
	var right_w := half - (gap_x + gap_half)
	if left_w > 0.2:
		segs.append(Vector2(-half + left_w * 0.5, left_w))
	if right_w > 0.2:
		segs.append(Vector2(gap_x + gap_half + right_w * 0.5, right_w))
	return segs

func _resolve() -> void:
	match _attack:
		"swing":
			if in_cone(player_local(), _tele["apex"], _tele["dir"], SWING_RANGE, SWING_HALF_ANGLE):
				hurt_player(1)
			slash_arc(_tele["apex"], _tele["dir"], SWING_RANGE, SWING_HALF_ANGLE, Color(0.35, 0.95, 0.9), 0.9)
			SoundManager.play_sword_slash(director)
			director.shake(0.12)
		"slam":
			if in_circle(player_local(), _tele["c"], _tele["r"]):
				hurt_player()
			_splash_ring(_tele["c"])
			shock_ring(_tele["c"], Color(0.4, 0.9, 0.9, 0.7), 5.0, 0.6)
			debris(_tele["c"], Color(0.4, 0.55, 0.58), 18, 7.0)
			director.shake(0.45)
			SoundManager.play_beam_impact(director)
		"grasp":
			for s in _tele["spots"]:
				_hands(s)
				debris(s, Color(0.3, 0.32, 0.25), 8, 4.0)
			for s in _tele["spots"]:
				if in_circle(player_local(), s, _tele["r"]):
					hurt_player()
					break
			SoundManager.play_splash(director)
		"wave":
			_spawn_wave(_tele["gap"], _tele["z0"])
			SoundManager.play_splash(director)
	_state = "strike"
	_t = 0.0

# ---- procedural animation: a slow, broken stalk with jerky head twitches, dangling arms and
# the anchor dragged along behind; each attack has its own readable body language.

func _animate(delta: float) -> void:
	var t := _anim_t
	var moving := _state == "stalk" and _active and dist_to_player() > 3.6
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 3.0)
	_walk += delta * 3.2 * maxf(_move, 0.15)
	var w := _walk
	var a := _move
	# random unnatural head snaps
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(0.6, 2.2)
		_twitch = Vector3(randf_range(-12, 12), randf_range(-25, 25), randf_range(-30, 30))
	var P := {
		"Hips": Vector3(0, sin(w) * 4.0 * a, sin(w) * 6.0 * a),
		"LegL": Vector3(-sin(w) * 24.0 * a, 0, 0),
		"LegR": Vector3(sin(w) * 24.0 * a, 0, 0),
		"KneeL": Vector3(maxf(0.0, cos(w)) * 40.0 * a + 4.0, 0, 0),
		"KneeR": Vector3(maxf(0.0, -cos(w)) * 40.0 * a + 4.0, 0, 0),
		"Spine": Vector3(sin(t * 1.1) * 3.0, sin(w) * 5.0 * a, sin(t * 0.7) * 4.0),
		"ShoulderL": Vector3(sin(w) * 14.0 * a + sin(t * 1.2) * 5.0, 0, 3.0 + sin(t * 0.9) * 3.0),
		"ShoulderR": Vector3(-sin(w) * 10.0 * a + sin(t * 1.0) * 3.0, 0, -3.0),
		"ElbowL": Vector3(-8.0 + sin(t * 1.4) * 5.0, 0, 0),
		"ElbowR": Vector3(-6.0, 0, 0),
		"Neck": Vector3(0, _twitch.y * 0.5, 0),
		"Head": Vector3(_twitch.x, 0, _twitch.z),
		"Jaw": Vector3(sin(t * 1.7) * 8.0, 0, sin(t * 2.3) * 4.0),
		"Anchor": Vector3(-sin(w) * 8.0 * a, 0, 0),
	}
	var hips_y: float = -abs(sin(w)) * 0.1 * a + sin(t * 1.3) * 0.03
	var rate := 6.0
	var k := clampf(_t / maxf(_tele.get("t", 1.0), 0.01), 0.0, 1.0)
	match _state:
		"windup":
			rate = 9.0
			match _attack:
				"swing":
					P["Spine"] = Vector3(6.0, -38.0 * k, 0)
					P["ShoulderR"] = Vector3(-70.0 * k, 0, -55.0 * k)
					P["ElbowR"] = Vector3(-20.0 * k, 0, 0)
					P["Anchor"] = Vector3(-40.0 * k, 0, 0)
					P["Jaw"] = Vector3(25.0 * k, 0, 0)
				"slam":
					P["ShoulderR"] = Vector3(-170.0 * k, 0, -10.0)
					P["ElbowR"] = Vector3(-15.0 * k, 0, 0)
					P["Anchor"] = Vector3(-55.0 * k, 0, 0)
					P["ShoulderL"] = Vector3(-40.0 * k, 0, 30.0 * k)
					P["Spine"] = Vector3(-16.0 * k, 0, 0)
					P["Head"] = Vector3(-25.0 * k, 0, 0)
					P["Jaw"] = Vector3(35.0 * k, 0, 0)
				"wave":
					# scream: rises up, head thrown back, arms lifting the water
					P["Spine"] = Vector3(-18.0 * k, 0, 0)
					P["ShoulderL"] = Vector3(-120.0 * k, 0, 45.0 * k)
					P["ShoulderR"] = Vector3(-120.0 * k, 0, -45.0 * k)
					P["Head"] = Vector3(-40.0 * k, 0, sin(t * 35.0) * 5.0 * k)
					P["Jaw"] = Vector3(60.0 * k, 0, 0)
					hips_y = 0.15 * k
				"grasp":
					# arms spread wide, fingers clawing, the head lolls back
					P["ShoulderL"] = Vector3(-30.0 * k, 0, 80.0 * k)
					P["ShoulderR"] = Vector3(-30.0 * k, 0, -80.0 * k)
					P["ElbowL"] = Vector3(-50.0 * k, 0, 0)
					P["ElbowR"] = Vector3(-50.0 * k, 0, 0)
					P["Head"] = Vector3(-30.0 * k, sin(t * 6.0) * 15.0, 0)
					P["Jaw"] = Vector3(50.0 * k, 0, 0)
		"strike":
			rate = 26.0
			match _attack:
				"swing":
					P["Spine"] = Vector3(14.0, 40.0, 0)
					P["ShoulderR"] = Vector3(-85.0, 0, 25.0)
					P["Anchor"] = Vector3(-70.0, 0, 0)
				"slam":
					P["ShoulderR"] = Vector3(-35.0, 0, -5.0)
					P["Anchor"] = Vector3(-20.0, 0, 0)
					P["Spine"] = Vector3(32.0, 0, 0)
					P["KneeL"] = Vector3(30.0, 0, 0)
					P["KneeR"] = Vector3(30.0, 0, 0)
					P["LegL"] = Vector3(-20.0, 0, 0)
					P["LegR"] = Vector3(-20.0, 0, 0)
					hips_y = -0.3
				"wave":
					P["ShoulderL"] = Vector3(-90.0, 0, 15.0)
					P["ShoulderR"] = Vector3(-90.0, 0, -15.0)
					P["Spine"] = Vector3(25.0, 0, 0)
					P["Jaw"] = Vector3(50.0, 0, 0)
				"grasp":
					P["ShoulderL"] = Vector3(-55.0, 0, 20.0)
					P["ShoulderR"] = Vector3(-55.0, 0, -20.0)
					P["Spine"] = Vector3(40.0, 0, 0)
					P["Jaw"] = Vector3(45.0, 0, 0)
					hips_y = -0.25
	if _flash > 0.0:
		var f := _flash / 0.18
		P["Spine"] = P.get("Spine", Vector3.ZERO) + Vector3(-10.0, 0, 8.0) * f
		P["Head"] = P.get("Head", Vector3.ZERO) + Vector3(-15.0, 20.0, 0) * f
		rate = maxf(rate, 18.0)
	apply_pose(P, rate, delta)
	pose_pos("Hips", Vector3(0, hips_y, 0), rate, delta)
	var el := rig("EyeLight") as OmniLight3D
	if el:
		el.light_energy = lerpf(el.light_energy, (4.5 if _state == "windup" else 1.6 + sin(t * 2.0) * 0.4) + _flash * 8.0, 1.0 - exp(-8.0 * delta))

func _on_hit() -> void:
	_flash = 0.18

func _on_death() -> void:
	_state = "dead"
	if _wave and is_instance_valid(_wave):
		_wave.queue_free()
	SoundManager.play_boss_roar(director)
	# reaches up, drops to its knees, folds forward and sinks into the river
	var tw: Tween = create_tween().set_parallel(true)
	for key in ["ShoulderL", "ShoulderR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(-150.0), 0.5)
	var jaw := rig("Jaw")
	if jaw:
		tw.tween_property(jaw, "rotation:x", deg_to_rad(70.0), 0.5)
	var head := rig("Head")
	if head:
		tw.tween_property(head, "rotation:x", deg_to_rad(-60.0), 0.5)
	tw.chain().tween_interval(0.35)
	for key in ["KneeL", "KneeR"]:
		var n := rig(key)
		if n:
			tw.parallel().tween_property(n, "rotation:x", n.rotation.x + deg_to_rad(90.0), 0.6).set_trans(Tween.TRANS_QUAD)
	for key in ["LegL", "LegR"]:
		var n := rig(key)
		if n:
			tw.parallel().tween_property(n, "rotation:x", n.rotation.x - deg_to_rad(30.0), 0.6)
	var hips := rig("Hips")
	if hips:
		tw.parallel().tween_property(hips, "position:y", rest_pos("Hips").y - 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var spine := rig("Spine")
	if spine:
		tw.parallel().tween_property(spine, "rotation:x", deg_to_rad(80.0), 1.2).set_delay(0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for key in ["ShoulderL", "ShoulderR"]:
		var n := rig(key)
		if n:
			tw.parallel().tween_property(n, "rotation:x", deg_to_rad(-20.0), 0.8).set_delay(0.5)
	var el := rig("EyeLight")
	if el:
		tw.parallel().tween_property(el, "light_energy", 0.0, 1.8).set_delay(0.6)
	tw.chain().tween_interval(0.3)
	tw.chain().tween_property(self, "position:y", -3.0, 2.2)

# ---- tidal wave: translucent water wall pieces travelling +Z at 9 m/s

func _spawn_wave(gap_x: float, z0: float) -> void:
	_wave = Node3D.new()
	get_parent().add_child(_wave)
	_wave.position = Vector3(0, 0, z0)
	_wave_hit = false
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.45, 0.5, 0.65)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic = 0.3
	m.emission_enabled = true
	m.emission = Color(0.2, 0.4, 0.45)
	m.emission_energy_multiplier = 0.3
	for seg in _wave_segments(gap_x):
		var b := BoxMesh.new()
		b.size = Vector3(seg.y, 1.8, 1.4)
		b.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.position = Vector3(seg.x, 0.9, 0)
		_wave.add_child(mi)
	_wave.set_meta("gap", gap_x)

func _update_wave(delta: float) -> void:
	if not _wave or not is_instance_valid(_wave):
		return
	_wave.position.z += 9.0 * delta
	var p := player_local()
	if not _wave_hit and abs(p.z - _wave.position.z) < 0.9 and abs(p.x - float(_wave.get_meta("gap"))) > 1.75:
		_wave_hit = true
		hurt_player()
	if _wave.position.z > arena_max_z + 4.0:
		_wave.queue_free()
		_wave = null

func _splash_ring(c: Vector3) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.6
	t.outer_radius = 0.9
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.8, 0.85, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	get_parent().add_child(mi)
	mi.position = c + Vector3(0, 0.1, 0)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(4, 0.4, 4), 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)

func _hands(c: Vector3) -> void:
	var skin: Material = DRESS.mat("mud")
	var root := Node3D.new()
	get_parent().add_child(root)
	root.position = c + Vector3(0, -1.2, 0)
	for k in 3:
		var arm := Node3D.new()
		root.add_child(arm)
		arm.position = Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		arm.rotation_degrees = Vector3(randf_range(-15, 15), randf_range(0, 360), randf_range(-15, 15))
		DRESS.cyl(arm, 0.07, 0.09, 1.1, Vector3(0, 0.55, 0), skin)
		for f in 4:
			DRESS.cyl(arm, 0.0, 0.035, 0.3, Vector3(-0.06 + f * 0.04, 1.2, 0), skin, Vector3(randf_range(-20, 20), 0, randf_range(-25, 25)))
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "position:y", c.y, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(root, "position:y", -1.4, 0.4)
	tw.tween_callback(root.queue_free)

