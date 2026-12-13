extends "res://scripts/level3/boss_base.gd"

## Level 4 boss 1: THE CARNIVAL CLOWN. A ~4.5 m carnival puppet (2.5x the player): red / yellow /
## blue costume with diamond patches, cracked porcelain mask with a sharp-toothed grin, rainbow
## hair, floppy shoes and white gloves. Exactly 16 hits.
## Model: scenes/carnival/clown_boss_model.scn (pivots animated procedurally here).
##   Skill 1  Clown Slam        - knees bend, it jumps high, raises both fists and crashes down on
##                                the spot the player stood (circle telegraph for the whole jump),
##                                shockwave + confetti on impact, 2 HP
##   Skill 2  Explosive Balloons- pulls a balloon, inflates it, throws it; 4 balloons one after the
##                                other, each drifts after the player a little (its warning circle
##                                follows) and pops in a colourful blast, 1 HP

const MODEL_SCN := "res://scenes/carnival/clown_boss_model.scn"
const SLAM_RADIUS := 3.3
const CROUCH := 0.45
const AIR := 0.95
const BALLOON_COUNT := 5
const BALLOON_RADIUS := 1.6
const BALLOON_FLIGHT := 1.3

var _model: Node3D
var _state: String = "intro"
var _t: float = 0.0
var _anim_t: float = 0.0
var _walk: float = 0.0
var _move: float = 0.0
var _cooldown: float = 2.0
var _next: String = "slam"
var _from: Vector3
var _target: Vector3
var _thrown: int = 0
var _held: MeshInstance3D = null
var _balloons: Array = []
var _flash: float = 0.0
var _chained: bool = false

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(1.0, 0.85, 0.7)
	aura.light_energy = 1.6
	aura.omni_range = 11.0
	aura.position = Vector3(0, 5.0, 2.5)
	add_child(aura)
	boss_name = "THE CARNIVAL CLOWN"
	max_hits = 16
	hits_left = 16
	hit_radius = 1.0
	aim_height = 2.6
	damage = 4 # a third of the player HP
	_model = load_rig(MODEL_SCN)

func start_fight() -> void:
	super.start_fight()
	_state = "chase"
	SoundManager.play_boss_roar(director)

func _process(delta: float) -> void:
	_anim_t += delta
	_flash = maxf(0.0, _flash - delta)
	_update_balloons(delta)
	if _state == "dead":
		return
	_animate(delta)
	if not _alive or not _active:
		return
	_t += delta
	match _state:
		"chase":
			face_player(delta, 3.0)
			if dist_to_player() > 3.0:
				position += forward() * 2.6 * delta
			clamp_to_arena()
			_cooldown -= delta
			if _cooldown <= 0.0:
				_begin(_next)
				_next = "balloons" if _next == "slam" else "slam"
		"crouch":
			if _t >= CROUCH:
				_state = "air"
				_t = 0.0
				SoundManager.play_landing_impact(director)
		"air":
			var k := clampf(_t / AIR, 0.0, 1.0)
			var flat := _from.lerp(_target, k)
			position = Vector3(flat.x, sin(k * PI) * 5.0, flat.z)
			if k >= 1.0:
				position.y = 0.0
				_land()
		"land":
			# enraged below half its hits: bounces straight into a second slam
			if _t >= 0.45 and hits_left <= max_hits / 2 and not _chained:
				_chained = true
				_begin("slam")
			elif _t >= 0.7:
				_chained = false
				_end()
		"balloons":
			# pull, inflate, throw - one balloon after another
			var per := 0.55
			var idx := int(_t / per)
			var local := fmod(_t, per)
			face_player(delta, 4.0)
			if idx < BALLOON_COUNT:
				if _held == null and local < per * 0.6:
					_held = _new_balloon()
				if _held:
					_held.scale = Vector3.ONE * lerpf(0.2, 1.0, clampf(local / (per * 0.6), 0, 1))
					var hand := rig("HandR")
					if hand:
						_held.global_position = hand.global_position + Vector3(0, 0.7, 0)
				if local >= per * 0.6 and _held and _thrown == idx:
					_throw(_held)
					_held = null
					_thrown += 1
			elif _t >= per * BALLOON_COUNT + 0.3:
				_end()

func _begin(kind: String) -> void:
	_t = 0.0
	face_player(1.0, 100.0)
	if kind == "slam":
		_state = "crouch"
		_from = position
		var p := player_local()
		_target = Vector3(clampf(p.x, -arena_half_x + 1.5, arena_half_x - 1.5), 0, clampf(p.z, arena_min_z + 1.5, arena_max_z - 1.5))
		warn_circle(_target, SLAM_RADIUS, CROUCH + AIR)
		SoundManager.play_boss_roar(director)
	else:
		_state = "balloons"
		_thrown = 0
		SoundManager.play_zombie_growl(director)

func _land() -> void:
	_state = "land"
	_t = 0.0
	if in_circle(player_local(), _target, SLAM_RADIUS):
		hurt_player()
	shock_ring(_target, Color(1.0, 0.8, 0.3, 0.85), 6.0, 0.6)
	shock_ring(_target, Color(1.0, 0.3, 0.5, 0.7), 3.5, 0.4)
	for c in [Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.5, 1)]:
		debris(_target, c, 8, 7.0)
	director.shake(0.45)
	SoundManager.play_landing_impact(director)

func _end() -> void:
	_state = "chase"
	_t = 0.0
	_cooldown = randf_range(1.0, 1.6)
	if _held:
		_held.queue_free()
		_held = null

# ---- balloons

const BALLOON_COLORS := [Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.25, 0.55, 1), Color(0.35, 0.9, 0.4), Color(1, 0.45, 0.85)]

func _new_balloon() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 1.05
	var m := StandardMaterial3D.new()
	var c: Color = BALLOON_COLORS.pick_random()
	m.albedo_color = c
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.4
	sm.material = m
	mi.mesh = sm
	get_parent().add_child(mi)
	mi.set_meta("color", c)
	return mi

func _throw(b: MeshInstance3D) -> void:
	var p := player_local()
	var start := b.position
	var tgt := Vector3(p.x, 0, p.z)
	var tele := warn_circle(tgt, BALLOON_RADIUS, BALLOON_FLIGHT)
	_balloons.append({"node": b, "start": start, "target": tgt, "t": 0.0, "tele": tele})
	SoundManager.play_molotov_throw(director)

func _update_balloons(delta: float) -> void:
	for b in _balloons.duplicate():
		var n = b["node"]
		if not is_instance_valid(n):
			_balloons.erase(b)
			continue
		b["t"] += delta
		# limited homing: the landing spot creeps toward the player (max 2.2 m/s)
		var p := player_local()
		var tgt: Vector3 = b["target"]
		var want := Vector3(p.x, 0, p.z)
		tgt += (want - tgt).limit_length(3.0 * delta)
		b["target"] = tgt
		var tele = b["tele"]
		if is_instance_valid(tele):
			tele.position = Vector3(tgt.x, tele.position.y, tgt.z)
		var k := clampf(b["t"] / BALLOON_FLIGHT, 0.0, 1.0)
		var start: Vector3 = b["start"]
		var flat := start.lerp(tgt, k)
		n.position = Vector3(flat.x, lerpf(start.y, 0.4, k) + sin(k * PI) * 3.0, flat.z)
		n.rotation.z = sin(b["t"] * 9.0) * 0.3
		if k >= 1.0:
			_pop(n, tgt)
			_balloons.erase(b)

func _pop(n: MeshInstance3D, at: Vector3) -> void:
	var c: Color = n.get_meta("color", Color.WHITE)
	n.queue_free()
	if _alive and in_circle(player_local(), at, BALLOON_RADIUS):
		hurt_player(2)
	shock_ring(at, Color(c, 0.85), 3.2, 0.4)
	debris(at, c, 12, 6.0)
	debris(at, Color(1, 1, 1), 6, 5.0)
	director.shake(0.15)
	SoundManager.play_molotov_burst(director)

# ---- procedural animation: bouncy waddle, swinging arms, head tilts and a jaw that keeps grinning

func _animate(delta: float) -> void:
	var t := _anim_t
	var moving := _state == "chase" and _active and dist_to_player() > 3.0
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 4.0)
	_walk += delta * 6.0 * maxf(_move, 0.2)
	var w := _walk
	var a := _move
	var P := {
		"Hips": Vector3(0, 0, sin(w) * 8.0 * a),
		"LegL": Vector3(-sin(w) * 32.0 * a, 0, 6.0),
		"LegR": Vector3(sin(w) * 32.0 * a, 0, -6.0),
		"KneeL": Vector3(maxf(0.0, cos(w)) * 40.0 * a, 0, 0),
		"KneeR": Vector3(maxf(0.0, -cos(w)) * 40.0 * a, 0, 0),
		"Spine": Vector3(sin(t * 2.0) * 3.0, sin(w) * 10.0 * a, 0),
		"ShoulderL": Vector3(sin(w) * 40.0 * a, 0, 20.0 + sin(t * 1.7) * 6.0),
		"ShoulderR": Vector3(-sin(w) * 40.0 * a, 0, -20.0 - sin(t * 1.5) * 6.0),
		"ElbowL": Vector3(-25.0, 0, 0),
		"ElbowR": Vector3(-25.0, 0, 0),
		"Head": Vector3(sin(t * 1.1) * 6.0, sin(t * 0.7) * 20.0, sin(t * 0.9) * 14.0),
		"Jaw": Vector3(maxf(0.0, sin(t * 4.0)) * 12.0, 0, 0),
	}
	var hips_y: float = abs(sin(w)) * 0.18 * a
	var rate := 9.0
	match _state:
		"crouch":
			var k := clampf(_t / CROUCH, 0, 1)
			P["KneeL"] = Vector3(70.0 * k, 0, 0)
			P["KneeR"] = Vector3(70.0 * k, 0, 0)
			P["LegL"] = Vector3(-45.0 * k, 0, 6)
			P["LegR"] = Vector3(-45.0 * k, 0, -6)
			P["Spine"] = Vector3(25.0 * k, 0, 0)
			P["ShoulderL"] = Vector3(30.0 * k, 0, 40.0)
			P["ShoulderR"] = Vector3(30.0 * k, 0, -40.0)
			P["Jaw"] = Vector3(35.0 * k, 0, 0)
			hips_y = -0.45 * k
			rate = 14.0
		"air":
			P["ShoulderL"] = Vector3(-170.0, 0, 15.0)
			P["ShoulderR"] = Vector3(-170.0, 0, -15.0)
			P["ElbowL"] = Vector3(-10.0, 0, 0)
			P["ElbowR"] = Vector3(-10.0, 0, 0)
			P["KneeL"] = Vector3(50.0, 0, 0)
			P["KneeR"] = Vector3(50.0, 0, 0)
			P["Spine"] = Vector3(-12.0, 0, 0)
			P["Head"] = Vector3(-20.0, 0, 0)
			P["Jaw"] = Vector3(45.0, 0, 0)
			if _t > AIR * 0.75: # fists come down
				P["ShoulderL"] = Vector3(-40.0, 0, 10.0)
				P["ShoulderR"] = Vector3(-40.0, 0, -10.0)
				P["Spine"] = Vector3(35.0, 0, 0)
			rate = 14.0
		"land":
			P["ShoulderL"] = Vector3(-30.0, 0, 15.0)
			P["ShoulderR"] = Vector3(-30.0, 0, -15.0)
			P["Spine"] = Vector3(40.0, 0, 0)
			P["KneeL"] = Vector3(60.0, 0, 0)
			P["KneeR"] = Vector3(60.0, 0, 0)
			P["LegL"] = Vector3(-35.0, 0, 6)
			P["LegR"] = Vector3(-35.0, 0, -6)
			hips_y = -0.4
			rate = 20.0
		"balloons":
			var local := fmod(_t, 0.55)
			if local < 0.33: # pulling a balloon up, blowing it up
				P["ShoulderR"] = Vector3(-150.0, 0, -20.0)
				P["ElbowR"] = Vector3(-40.0, 0, 0)
				P["Head"] = Vector3(-15.0, 20.0, 0)
			else: # throw
				P["ShoulderR"] = Vector3(-60.0, 0, -10.0)
				P["Spine"] = Vector3(15.0, -25.0, 0)
			P["Jaw"] = Vector3(30.0, 0, 0)
			rate = 16.0
	if _flash > 0.0:
		var f := _flash / 0.2
		P["Head"] = P["Head"] + Vector3(-20.0, 30.0, 25.0) * f
		P["Spine"] = P["Spine"] + Vector3(-15.0, 0, 0) * f
		rate = 22.0
	apply_pose(P, rate, delta)
	pose_pos("Hips", Vector3(0, hips_y, 0), rate, delta)
	var el := rig("EyeLight") as OmniLight3D
	if el:
		el.light_energy = 1.5 + (3.0 if _state in ["crouch", "balloons"] else 0.0) + sin(t * 9.0) * 0.4

func _on_hit() -> void:
	_flash = 0.2

func _on_death() -> void:
	_state = "dead"
	for b in _balloons:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	_balloons.clear()
	if _held:
		_held.queue_free()
	SoundManager.play_boss_roar(director)
	# a puppet with its strings cut: the head lolls, it spins, drops, deflates in a burst of confetti
	var tw: Tween = create_tween().set_parallel(true)
	for key in ["ShoulderL", "ShoulderR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(-160.0), 0.4)
	var head := rig("Head")
	if head:
		tw.tween_property(head, "rotation", Vector3(deg_to_rad(30), deg_to_rad(160), deg_to_rad(50)), 0.9)
	tw.tween_property(self, "rotation:y", rotation.y + TAU * 1.5, 1.2).set_trans(Tween.TRANS_QUAD)
	for key in ["KneeL", "KneeR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(90.0), 0.6).set_delay(0.8)
	var hips := rig("Hips")
	if hips:
		tw.tween_property(hips, "position:y", rest_pos("Hips").y - 1.2, 0.6).set_delay(0.8)
	tw.chain().tween_callback(_death_burst)
	tw.chain().tween_property(_model, "scale", Vector3(1.3, 0.05, 1.3), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

func _death_burst() -> void:
	for c in [Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.5, 1), Color(0.3, 0.9, 0.4), Color(1, 0.4, 0.8)]:
		debris(position + Vector3(0, 1.0, 0), c, 14, 8.0)
	director.shake(0.4)
	SoundManager.play_molotov_burst(director)
