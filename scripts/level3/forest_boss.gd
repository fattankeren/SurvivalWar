extends "res://scripts/level3/boss_base.gd"

## Phase 1 boss: ROTWOOD COLOSSUS. A ~4.2 m hunched giant of rotten trunk and roots, with a bone
## skull whose sockets glow green, an open rib cage around a pulsing infected heart, long root
## arms ending in bone claws, and antler branches on its back. Exactly 16 hits.
## Model: scenes/wilderness/forest_boss_model.scn (named pivots, animated procedurally here).
##   Basic attack  Claw Rake     - short cone in front, quick wind-up, 1 HP
##   Skill         Root Smash    - both fists raised overhead, slammed down in a circle in front
##   Skill         Root Eruption - hands plunged into the earth, roots burst out under the player
##   Skill         Charge        - lowers its skull and rushes down a lane (when the player is far)

const DRESS = preload("res://scripts/level3/zombie_dress.gd")
const MODEL_SCN := "res://scenes/wilderness/forest_boss_model.scn"
const RAKE_TELEGRAPH := 0.6
const RAKE_RANGE := 3.6
const RAKE_HALF_ANGLE := 55.0

var _model: Node3D
var _state: String = "intro"
var _timer: float = 0.0
var _anim_t: float = 0.0
var _walk: float = 0.0
var _move: float = 0.0          # 0..1 blend between standing and walking
var _cooldown: float = 2.2      # skill cooldown
var _basic_cd: float = 1.0
var _attack: String = ""
var _tele: Dictionary = {}
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_hit: bool = false
var _flash: float = 0.0
var _heart_rate: float = 1.0

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(0.85, 0.95, 0.6)
	aura.light_energy = 1.6
	aura.omni_range = 11.0
	aura.position = Vector3(0, 5.0, 2.5)
	add_child(aura)
	boss_name = "FOREST ZOMBIE"
	max_hits = 16
	hits_left = 16
	hit_radius = 1.0
	aim_height = 2.6
	damage = 2
	_model = load_rig(MODEL_SCN)

func start_fight() -> void:
	super.start_fight()
	_state = "chase"
	SoundManager.play_boss_roar(director)

func _process(delta: float) -> void:
	_anim_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
	if _state == "dead":
		return
	_animate(delta)
	if not _alive or not _active:
		return
	_timer += delta
	_basic_cd -= delta
	match _state:
		"chase":
			face_player(delta, 2.6)
			var d := dist_to_player()
			if d > 2.8:
				position += forward() * 1.7 * delta
			clamp_to_arena()
			_cooldown -= delta
			if _cooldown <= 0.0:
				_begin_skill(d)
			elif d <= RAKE_RANGE - 0.3 and _basic_cd <= 0.0 and _cooldown > 0.7:
				_begin_rake()
		"windup":
			_process_windup()
		"strike":
			if _timer >= _tele.get("strike", 0.2):
				_end_attack(_tele.get("recover", 0.5))
		"charging":
			position += _charge_dir * 13.0 * delta
			clamp_to_arena()
			if not _charge_hit and distance_to_point(director.player_world()) <= 0.7:
				_charge_hit = true
				hurt_player()
			if _timer >= 0.6:
				director.shake(0.2)
				_end_attack(0.8)
		"recover":
			if _timer >= _tele.get("recover", 0.6):
				_state = "chase"
				_timer = 0.0

# ---- attacks

func _begin_rake() -> void:
	_state = "windup"
	_attack = "rake"
	_timer = 0.0
	_basic_cd = randf_range(2.2, 3.0)
	face_player(1.0, 100.0)
	var apex := position + forward() * 0.5
	_tele = {"t": RAKE_TELEGRAPH, "apex": apex, "dir": forward(), "strike": 0.22, "recover": 0.45}
	warn_cone(apex, forward(), RAKE_RANGE, RAKE_HALF_ANGLE, RAKE_TELEGRAPH)
	SoundManager.play_zombie_growl(director)

func _begin_skill(d: float) -> void:
	_timer = 0.0
	_state = "windup"
	var p := player_local()
	face_player(1.0, 100.0)
	if d <= 4.2:
		_attack = "smash"
		var c := position + forward() * 2.4
		_tele = {"c": c, "r": 2.5, "t": 1.1, "strike": 0.25, "recover": 0.7}
		warn_circle(c, 2.5, 1.1)
		SoundManager.play_boss_roar(director)
	elif d > 7.5:
		_attack = "charge"
		_charge_dir = forward()
		_tele = {"t": 1.0}
		warn_rect(position, _charge_dir, 2.6, 9.0, 1.0)
		SoundManager.play_boss_roar(director)
	else:
		_attack = "eruption"
		var spots: Array = [p]
		for k in 2:
			spots.append(p + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4)))
		_tele = {"spots": spots, "r": 1.35, "t": 1.3, "strike": 0.5, "recover": 0.6}
		for s in spots:
			warn_circle(s, 1.35, 1.3)
		SoundManager.play_zombie_growl(director)

func _process_windup() -> void:
	if _timer < _tele.get("t", 1.0):
		return
	_timer = 0.0
	match _attack:
		"rake":
			if in_cone(player_local(), _tele["apex"], _tele["dir"], RAKE_RANGE, RAKE_HALF_ANGLE):
				hurt_player(1)
			slash_arc(_tele["apex"], _tele["dir"], RAKE_RANGE, RAKE_HALF_ANGLE, Color(0.55, 1.0, 0.35), 1.3)
			SoundManager.play_sword_slash(director)
			_state = "strike"
		"smash":
			if in_circle(player_local(), _tele["c"], _tele["r"]):
				hurt_player()
			_root_spikes(_tele["c"], 8, 1.6)
			shock_ring(_tele["c"], Color(0.5, 0.42, 0.3, 0.8), 4.5)
			debris(_tele["c"], Color(0.25, 0.2, 0.14), 18, 7.0)
			director.shake(0.4)
			SoundManager.play_landing_impact(director)
			_state = "strike"
		"eruption":
			for s in _tele["spots"]:
				_root_spikes(s, 5, 1.0)
				debris(s, Color(0.25, 0.2, 0.14), 8, 5.0)
			for s in _tele["spots"]:
				if in_circle(player_local(), s, _tele["r"]):
					hurt_player()
					break
			director.shake(0.25)
			SoundManager.play_landing_impact(director)
			SoundManager.play_boss_roar(director)
			_state = "strike"
		"charge":
			_state = "charging"
			_charge_hit = false

func _end_attack(recover: float) -> void:
	_state = "recover"
	_timer = 0.0
	_tele["recover"] = recover
	if _attack != "rake":
		_cooldown = randf_range(1.8, 2.6)
		_basic_cd = maxf(_basic_cd, 0.8)

# ---- procedural animation

func _animate(delta: float) -> void:
	var t := _anim_t
	var moving := (_state == "chase" and _alive and _active and dist_to_player() > 2.8) or _state == "charging"
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 4.0)
	_walk += delta * (13.0 if _state == "charging" else 4.6) * maxf(_move, 0.2)
	var w := _walk
	var a := _move
	# base: heavy lurching gait, breathing, a skull that twitches and looks around
	var P := {
		"Hips": Vector3(0, 0, sin(w) * 5.0 * a),
		"LegL": Vector3(-sin(w) * 30.0 * a, 0, 0),
		"LegR": Vector3(sin(w) * 30.0 * a, 0, 0),
		"KneeL": Vector3(maxf(0.0, cos(w)) * 45.0 * a + 6.0, 0, 0),
		"KneeR": Vector3(maxf(0.0, -cos(w)) * 45.0 * a + 6.0, 0, 0),
		"Spine": Vector3(sin(t * 1.6) * 3.0 + a * 6.0, sin(w) * 6.0 * a, sin(w * 0.5) * 3.0 * a),
		"ShoulderL": Vector3(sin(w) * 22.0 * a + sin(t * 1.3) * 4.0, 0, 4.0),
		"ShoulderR": Vector3(-sin(w) * 22.0 * a + sin(t * 1.2 + 1.0) * 4.0, 0, -4.0),
		"ElbowL": Vector3(-14.0 + sin(t * 1.1) * 6.0, 0, 0),
		"ElbowR": Vector3(-14.0 + sin(t * 1.0 + 2.0) * 6.0, 0, 0),
		"Neck": Vector3(0, sin(t * 0.6) * 14.0, 0),
		"Head": Vector3(sin(t * 2.3) * 4.0, 0, sin(t * 0.9) * 7.0 + (8.0 if fmod(t, 3.7) < 0.12 else 0.0)),
		"Jaw": Vector3(10.0 + sin(t * 1.9) * 8.0, 0, 0),
	}
	var hips_y: float = -abs(sin(w)) * 0.07 * a
	var rate := 8.0
	_heart_rate = 1.0
	var k := clampf(_timer / maxf(_tele.get("t", 1.0), 0.01), 0.0, 1.0)
	match _state:
		"windup":
			rate = 10.0
			_heart_rate = 2.2
			match _attack:
				"rake":
					P["ShoulderR"] = Vector3(-110.0, 0, -55.0) * k
					P["ElbowR"] = Vector3(-35.0, 0, 0)
					P["Spine"] = Vector3(4, -32.0 * k, 0)
					P["Jaw"] = Vector3(30.0 * k, 0, 0)
				"smash":
					P["ShoulderL"] = Vector3(-165.0 * k, 0, 10.0)
					P["ShoulderR"] = Vector3(-165.0 * k, 0, -10.0)
					P["ElbowL"] = Vector3(-40.0 * k, 0, 0)
					P["ElbowR"] = Vector3(-40.0 * k, 0, 0)
					P["Spine"] = Vector3(-18.0 * k, 0, 0)
					P["Head"] = Vector3(-28.0 * k, 0, sin(t * 30.0) * 3.0)
					P["Jaw"] = Vector3(45.0 * k, 0, 0)
				"eruption":
					P["Spine"] = Vector3(50.0 * k, 0, 0)
					P["ShoulderL"] = Vector3(-35.0 * k, 0, 18.0 * k)
					P["ShoulderR"] = Vector3(-35.0 * k, 0, -18.0 * k)
					P["ElbowL"] = Vector3(0, 0, 0)
					P["ElbowR"] = Vector3(0, 0, 0)
					P["KneeL"] = Vector3(35.0 * k, 0, 0)
					P["KneeR"] = Vector3(35.0 * k, 0, 0)
					P["LegL"] = Vector3(-25.0 * k, 0, 0)
					P["LegR"] = Vector3(-25.0 * k, 0, 0)
					P["Head"] = Vector3(-30.0 * k, 0, 0)
					P["Jaw"] = Vector3(35.0 * k, 0, 0)
					hips_y = -0.35 * k
				"charge":
					P["Spine"] = Vector3(45.0 * k, 0, 0)
					P["Head"] = Vector3(18.0 * k, 0, 0)
					P["ShoulderL"] = Vector3(30.0 * k, 0, 20.0 * k)
					P["ShoulderR"] = Vector3(30.0 * k, 0, -20.0 * k)
					P["KneeL"] = Vector3(40.0 * k, 0, 0)
					P["KneeR"] = Vector3(40.0 * k, 0, 0)
					P["LegL"] = Vector3(-28.0 * k, 0, 0)
					P["LegR"] = Vector3(-28.0 * k, 0, 0)
					P["Jaw"] = Vector3(40.0 * k, 0, 0)
					hips_y = -0.3 * k
		"strike":
			rate = 30.0
			_heart_rate = 2.5
			match _attack:
				"rake":
					P["ShoulderR"] = Vector3(-80.0, 0, 15.0)
					P["ElbowR"] = Vector3(-10.0, 0, 0)
					P["Spine"] = Vector3(14, 34.0, 0)
					P["Jaw"] = Vector3(25.0, 0, 0)
				"smash":
					P["ShoulderL"] = Vector3(-38.0, 0, 6.0)
					P["ShoulderR"] = Vector3(-38.0, 0, -6.0)
					P["ElbowL"] = Vector3(-8.0, 0, 0)
					P["ElbowR"] = Vector3(-8.0, 0, 0)
					P["Spine"] = Vector3(42.0, 0, 0)
					P["Head"] = Vector3(12.0, 0, 0)
					P["KneeL"] = Vector3(30.0, 0, 0)
					P["KneeR"] = Vector3(30.0, 0, 0)
					P["LegL"] = Vector3(-20.0, 0, 0)
					P["LegR"] = Vector3(-20.0, 0, 0)
					hips_y = -0.25
				"eruption":
					# rips its arms up out of the ground with a roar
					P["ShoulderL"] = Vector3(-150.0, 0, 35.0)
					P["ShoulderR"] = Vector3(-150.0, 0, -35.0)
					P["Spine"] = Vector3(-12.0, 0, 0)
					P["Head"] = Vector3(-35.0, 0, sin(t * 40.0) * 4.0)
					P["Jaw"] = Vector3(55.0, 0, 0)
		"charging":
			_heart_rate = 2.5
			P["Spine"] = Vector3(42.0, sin(w) * 6.0, 0)
			P["Head"] = Vector3(15.0, 0, 0)
			P["ShoulderL"] = Vector3(25.0 + sin(w) * 25.0, 0, 20.0)
			P["ShoulderR"] = Vector3(25.0 - sin(w) * 25.0, 0, -20.0)
			P["Jaw"] = Vector3(40.0, 0, 0)
			rate = 18.0
		"recover":
			rate = 5.0
	if _flash > 0.0:
		var f := _flash / 0.2
		P["Spine"] = P.get("Spine", Vector3.ZERO) + Vector3(-12.0, 0, 6.0) * f
		P["Head"] = P.get("Head", Vector3.ZERO) + Vector3(-18.0, 0, -10.0) * f
		P["Jaw"] = Vector3(40.0 * f, 0, 0)
		rate = maxf(rate, 20.0)
	apply_pose(P, rate, delta)
	pose_pos("Hips", Vector3(0, hips_y, 0), rate, delta)
	_pulse(t)

# Infected heart: a double heartbeat that races during attacks; eye glow follows it
func _pulse(t: float) -> void:
	var beat := fmod(t * 1.1 * _heart_rate, 1.0)
	var p := maxf(exp(-pow((beat - 0.1) / 0.05, 2.0)), 0.7 * exp(-pow((beat - 0.3) / 0.05, 2.0)))
	var heart := rig("Heart")
	if heart:
		heart.scale = _rest["Heart"][2] * (1.0 + 0.28 * p)
	var hl := rig("HeartLight") as OmniLight3D
	if hl:
		hl.light_energy = 1.0 + 2.4 * p + (_flash * 6.0)
	var el := rig("EyeLight") as OmniLight3D
	if el:
		el.light_energy = 1.2 + 0.8 * p + (1.5 if _state == "windup" else 0.0)

# Sharp roots punching out of the ground, then sinking back
func _root_spikes(center: Vector3, n: int, spread: float) -> void:
	var m: Material = DRESS.mat("bark")
	for k in n:
		var spike := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = randf_range(0.12, 0.24)
		c.height = randf_range(1.0, 2.1)
		c.radial_segments = 6
		c.material = m
		spike.mesh = c
		get_parent().add_child(spike)
		spike.position = center + Vector3(randf_range(-spread, spread), -c.height * 0.5, randf_range(-spread, spread))
		spike.rotation_degrees = Vector3(randf_range(-22, 22), 0, randf_range(-22, 22))
		var tw: Tween = spike.create_tween()
		tw.tween_property(spike, "position:y", c.height * 0.4, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6)
		tw.tween_property(spike, "position:y", -c.height * 0.6, 0.5)
		tw.tween_callback(spike.queue_free)

func _on_hit() -> void:
	_flash = 0.2

func _on_death() -> void:
	_state = "dead"
	SoundManager.play_boss_roar(director)
	# staggers, drops to its knees, topples forward, the heart burns out, then the earth takes it
	var tw: Tween = create_tween().set_parallel(true)
	var spine := rig("Spine")
	var hips := rig("Hips")
	for key in ["KneeL", "KneeR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", n.rotation.x + deg_to_rad(85.0), 0.7).set_trans(Tween.TRANS_QUAD)
	for key in ["LegL", "LegR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", n.rotation.x - deg_to_rad(40.0), 0.7)
	for key in ["ShoulderL", "ShoulderR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(-10.0), 0.6)
	if hips:
		tw.tween_property(hips, "position:y", rest_pos("Hips").y - 0.75, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if spine:
		tw.tween_property(spine, "rotation:x", deg_to_rad(75.0), 1.3).set_delay(0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var jaw := rig("Jaw")
	if jaw:
		tw.tween_property(jaw, "rotation:x", deg_to_rad(45.0), 0.4)
	for key in ["HeartLight", "EyeLight"]:
		var l := rig(key)
		if l:
			tw.tween_property(l, "light_energy", 0.0, 1.6).set_delay(0.6)
	var heart := rig("Heart")
	if heart:
		tw.tween_property(heart, "scale", heart.scale * 0.3, 1.6).set_delay(0.6)
	tw.chain().tween_interval(0.4)
	tw.chain().tween_callback(func(): director.shake(0.3))
	tw.chain().tween_property(self, "position:y", -2.6, 2.0)
