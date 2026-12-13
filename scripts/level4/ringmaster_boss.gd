extends "res://scripts/level3/boss_base.gd"

## Level 4 boss 2: THE MECHANICAL RINGMASTER. A ~6 m clockwork showman (3.5x the player): top hat,
## red tailcoat with blue lapels and gold trim, porcelain mechanical mask with a brass moustache and
## glowing eyes, huge white-gloved iron hands, gears turning in its shoulders and chest. 32 hits.
## Model: scenes/carnival/ringmaster_boss_model.scn (pivots animated procedurally here).
##   Skill 1  Toy Army         - raises both arms, the chest doors swing open and little unicycle
##                               toy robots hop out and chase the player (max 6 alive); each toy
##                               winds up (small warning circle) before it bites for 1 HP, and is
##                               destroyed by one hit
##   Skill 2  Mechanical Spin  - pulls its arms in, a circle lights up around it, then it spins with
##                               both arms out like a propeller: 2 HP if the player is inside

const MODEL_SCN := "res://scenes/carnival/ringmaster_boss_model.scn"
const TOY_SCN := "res://scenes/carnival/robot_normal.scn"
const ATTACK_INTERVAL := 3.2
const SPIN_RADIUS := 5.0
const SPIN_WARN := 1.1
const SPIN_TIME := 2.2
const MAX_TOYS := 8

var _model: Node3D
var _state: String = "intro"
var _t: float = 0.0
var _anim_t: float = 0.0
var _walk: float = 0.0
var _move: float = 0.0
var _attack_clock: float = 2.0
var _next: String = "army"
var _spin_angle: float = 0.0
var _spin_hit: bool = false
var _flash: float = 0.0
var _toys: Array = []
var _toy_scene: PackedScene
var attacks_started: int = 0

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(1.0, 0.8, 0.6)
	aura.light_energy = 1.8
	aura.omni_range = 13.0
	aura.position = Vector3(0, 7.0, 3.0)
	add_child(aura)
	boss_name = "THE MECHANICAL RINGMASTER"
	max_hits = 32
	hits_left = 32
	hit_radius = 1.25
	aim_height = 3.4
	damage = 4 # a third of the player HP
	_model = load_rig(MODEL_SCN)
	_toy_scene = load(TOY_SCN)

func start_fight() -> void:
	super.start_fight()
	_state = "stalk"
	SoundManager.play_boss_roar(director)

func _process(delta: float) -> void:
	_anim_t += delta
	_flash = maxf(0.0, _flash - delta)
	_update_toys(delta)
	for g in ["GearL", "GearR", "GearChest"]:
		var n := rig(g)
		if n:
			n.rotate_object_local(Vector3(0, 0, 1), delta * (2.0 if _state != "spin" else 12.0) * (1.0 if g != "GearR" else -1.0))
	if _state == "dead":
		return
	_animate(delta)
	if not _alive or not _active:
		return
	_t += delta
	_attack_clock -= delta
	match _state:
		"stalk":
			face_player(delta, 2.2)
			if dist_to_player() > 3.6:
				position += forward() * 2.0 * delta
			clamp_to_arena()
			if _attack_clock <= 0.0:
				_attack_clock = ATTACK_INTERVAL
				attacks_started += 1
				_t = 0.0
				if _next == "army" and _toys_alive() < MAX_TOYS - 1:
					_state = "army"
					_next = "spin"
					SoundManager.play_boss_roar(director)
				else:
					_state = "spin_windup"
					_next = "army"
					warn_circle(position, SPIN_RADIUS, SPIN_WARN)
					SoundManager.play_zombie_growl(director)
		"army":
			# arms up, chest doors open, toys hop out at 0.6 s
			if _t >= 0.6 and not has_meta("spawned"):
				set_meta("spawned", true)
				_spawn_toys(4)
			if _t >= 1.5:
				remove_meta("spawned")
				_state = "stalk"
		"spin_windup":
			if _t >= SPIN_WARN:
				_state = "spin"
				_t = 0.0
				_spin_hit = false
				SoundManager.play_roll_rumble(director)
		"spin":
			_spin_angle += delta * lerpf(6.0, 16.0, clampf(_t / 0.4, 0, 1))
			if not _spin_hit and in_circle(player_local(), position, SPIN_RADIUS):
				_spin_hit = true
				hurt_player()
				slash_arc(position, Vector3(0, 0, 1), SPIN_RADIUS, 180.0, Color(1.0, 0.8, 0.4), 2.2)
			if fmod(_t, 0.25) < delta:
				slash_arc(position, forward().rotated(Vector3.UP, _spin_angle), SPIN_RADIUS, 40.0, Color(1.0, 0.85, 0.4), 2.6)
			if _t >= SPIN_TIME:
				_state = "spin_stop"
				_t = 0.0
		"spin_stop":
			_spin_angle = lerp_angle(_spin_angle, 0.0, 1.0 - exp(-6.0 * delta))
			if _t >= 0.6:
				_spin_angle = 0.0
				_state = "stalk"

# ---- Toy Army minions (little unicycle robots, 1 hit each)

func _toys_alive() -> int:
	var n := 0
	for t in _toys:
		if t["state"] != "dead":
			n += 1
	return n

func _spawn_toys(n: int) -> void:
	var chest := position + forward() * 1.0 + Vector3(0, 3.5, 0)
	for k in mini(n, MAX_TOYS - _toys_alive()):
		var node: Node3D = _toy_scene.instantiate()
		node.scale = Vector3.ONE * 0.38
		get_parent().add_child(node)
		node.position = chest
		var land := position + forward().rotated(Vector3.UP, deg_to_rad(-50 + k * 50)) * 3.0
		land = Vector3(clampf(land.x, -arena_half_x, arena_half_x), 0, clampf(land.z, arena_min_z, arena_max_z))
		_toys.append({"node": node, "state": "hop", "t": 0.0, "from": chest, "land": land, "cd": 0.0, "hit_cd": 0.0, "tele": null})
	SoundManager.play_pop(director)

func _update_toys(delta: float) -> void:
	var p := player_local() if director else Vector3.ZERO
	for t in _toys.duplicate():
		var node = t["node"]
		if not is_instance_valid(node):
			_toys.erase(t)
			continue
		t["t"] += delta
		t["hit_cd"] = maxf(0.0, t["hit_cd"] - delta)
		var wheel: Node3D = node.get_node_or_null("Wheel")
		var body: Node3D = node.get_node_or_null("Body")
		match t["state"]:
			"hop":
				var k := clampf(t["t"] / 0.6, 0, 1)
				var from: Vector3 = t["from"]
				var land: Vector3 = t["land"]
				var flat := from.lerp(land, k)
				node.position = Vector3(flat.x, lerpf(from.y, 0.0, k) + sin(k * PI) * 1.5, flat.z)
				if k >= 1.0:
					t["state"] = "chase"
					t["t"] = 0.0
			"chase":
				var d := Vector3(p.x - node.position.x, 0, p.z - node.position.z)
				if d.length() > 0.9:
					node.position += d.normalized() * 3.7 * delta
					node.rotation.y = lerp_angle(node.rotation.y, atan2(d.x, d.z), 1.0 - exp(-10.0 * delta))
					if wheel:
						wheel.rotation.x += 3.0 / 0.2 * delta
				t["cd"] = maxf(0.0, t["cd"] - delta)
				if d.length() <= 1.1 and t["cd"] <= 0.0 and _alive:
					t["state"] = "windup"
					t["t"] = 0.0
					t["spot"] = Vector3(node.position.x, 0, node.position.z) + d.normalized() * 0.5
					warn_circle(t["spot"], 0.85, 0.45)
			"windup":
				if body:
					body.rotation.x = -0.4
				if t["t"] >= 0.45:
					if in_circle(p, t["spot"], 0.9) and _alive:
						hurt_player(2)
					SoundManager.play_croc_snap(director)
					if body:
						body.rotation.x = 0.5
					t["state"] = "chase"
					t["cd"] = 1.2
					t["t"] = 0.0
			"dead":
				node.rotation.z += delta * 10.0
				node.scale = node.scale.move_toward(Vector3.ZERO, delta * 0.8)
				if t["t"] > 0.5:
					node.queue_free()
					_toys.erase(t)
					continue
		if body and t["state"] == "chase":
			body.rotation.x = lerpf(body.rotation.x, 0.15, delta * 6.0)
			body.rotation.z = sin(_anim_t * 6.0 + node.get_instance_id() % 7) * 0.12
			for side in ["L", "R"]:
				var arm: Node3D = body.get_node_or_null("Arm" + side)
				if arm:
					arm.rotation.x = -1.3 + sin(_anim_t * 14.0 + (0.0 if side == "L" else PI)) * 0.5

# Called by gameplay_scene for every swing / shot that could reach the boss
func hit_minions(points: Array, reach: float) -> bool:
	var any := false
	for t in _toys:
		if t["state"] == "dead" or t["state"] == "hop" or t["hit_cd"] > 0.0:
			continue
		var node = t["node"]
		var tp: Vector3 = node.global_position
		for q in points:
			if Vector2(q.x - tp.x, q.z - tp.z).length() <= reach + 0.2:
				t["state"] = "dead"
				t["t"] = 0.0
				any = true
				if game:
					game._spawn_hit_sparks(tp + Vector3(0, 0.6, 0))
					game._add_score(15)
					game.award_kill_bp()
				debris(node.position, Color(1.0, 0.8, 0.2), 8, 4.0)
				break
	return any

# ---- procedural animation

func _animate(delta: float) -> void:
	var t := _anim_t
	var moving := _state == "stalk" and _active and dist_to_player() > 3.6
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 3.0)
	_walk += delta * 3.6 * maxf(_move, 0.15)
	var w := _walk
	var a := _move
	# stiff clockwork march with a little head tick
	var tick: float = floor(t * 2.0) * 0.5
	var P := {
		"Hips": Vector3(0, sin(w) * 5.0 * a, 0),
		"LegL": Vector3(-sin(w) * 28.0 * a, 0, 0),
		"LegR": Vector3(sin(w) * 28.0 * a, 0, 0),
		"KneeL": Vector3(maxf(0.0, cos(w)) * 35.0 * a, 0, 0),
		"KneeR": Vector3(maxf(0.0, -cos(w)) * 35.0 * a, 0, 0),
		"Spine": Vector3(sin(t * 1.4) * 2.0, 0, 0),
		"ShoulderL": Vector3(sin(w) * 25.0 * a, 0, 8.0),
		"ShoulderR": Vector3(-sin(w) * 25.0 * a, 0, -8.0),
		"ElbowL": Vector3(-20.0, 0, 0),
		"ElbowR": Vector3(-20.0, 0, 0),
		"Head": Vector3(0, sin(tick * 2.3) * 18.0, sin(tick * 1.7) * 8.0),
		"Jaw": Vector3(maxf(0.0, sin(t * 3.0)) * 10.0, 0, 0),
		"Hat": Vector3(-6.0 + sin(t * 2.0) * 3.0, 0, 0),
		"ChestDoorL": Vector3.ZERO,
		"ChestDoorR": Vector3.ZERO,
	}
	var rate := 8.0
	match _state:
		"army":
			P["ShoulderL"] = Vector3(-160.0, 0, 30.0)
			P["ShoulderR"] = Vector3(-160.0, 0, -30.0)
			P["ElbowL"] = Vector3(-15.0, 0, 0)
			P["ElbowR"] = Vector3(-15.0, 0, 0)
			P["Head"] = Vector3(-25.0, 0, 0)
			P["Jaw"] = Vector3(35.0, 0, 0)
			P["ChestDoorL"] = Vector3(0, -110.0, 0)
			P["ChestDoorR"] = Vector3(0, 110.0, 0)
			P["Hat"] = Vector3(-25.0, 0, 0)
			rate = 10.0
		"spin_windup":
			var k := clampf(_t / SPIN_WARN, 0, 1)
			P["ShoulderL"] = Vector3(-20.0, 0, -15.0 * k)
			P["ShoulderR"] = Vector3(-20.0, 0, 15.0 * k)
			P["ElbowL"] = Vector3(-110.0 * k, 0, 0)
			P["ElbowR"] = Vector3(-110.0 * k, 0, 0)
			P["Spine"] = Vector3(10.0, -40.0 * k, 0)
			P["KneeL"] = Vector3(25.0 * k, 0, 0)
			P["KneeR"] = Vector3(25.0 * k, 0, 0)
			rate = 12.0
		"spin", "spin_stop":
			P["ShoulderL"] = Vector3(0, 0, 90.0)
			P["ShoulderR"] = Vector3(0, 0, -90.0)
			P["ElbowL"] = Vector3(0, 0, 0)
			P["ElbowR"] = Vector3(0, 0, 0)
			P["Spine"] = Vector3(0, rad_to_deg(_spin_angle), 0)
			P["Hat"] = Vector3(-15.0, 0, 10.0)
			rate = 40.0
	if _flash > 0.0:
		var f := _flash / 0.2
		P["Head"] = P["Head"] + Vector3(-15.0, 25.0, 15.0) * f
		P["Spine"] = P["Spine"] + Vector3(-8.0, 0, 6.0) * f
		rate = maxf(rate, 20.0)
	apply_pose(P, rate, delta)
	if _state == "spin" or _state == "spin_stop":
		var sp := rig("Spine")
		if sp:
			sp.rotation.y = _spin_angle # exact angle, no easing lag
	var el := rig("EyeLight") as OmniLight3D
	if el:
		el.light_energy = 2.0 + (3.0 if _state in ["army", "spin_windup", "spin"] else 0.0) + _flash * 6.0

func _on_hit() -> void:
	_flash = 0.2
	if game:
		game._spawn_hit_sparks(global_position + Vector3(0, 3.0, 0.8))

func _on_death() -> void:
	_state = "dead"
	for t in _toys:
		t["state"] = "dead"
		t["t"] = 0.0
	SoundManager.play_boss_roar(director)
	var tw: Tween = create_tween().set_parallel(true)
	# the hat pops off, the chest bursts open, it grinds down onto its knees and slumps forward
	var hat := rig("Hat")
	if hat:
		tw.tween_property(hat, "position", hat.position + Vector3(1.2, 2.5, -0.8), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(hat, "rotation", Vector3(1.2, 0.6, 2.0), 0.6)
	for key in ["ChestDoorL", "ChestDoorR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:y", deg_to_rad(130.0 if key.ends_with("L") else -130.0) * -1.0, 0.3)
	for key in ["KneeL", "KneeR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(90.0), 0.7).set_delay(0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for key in ["LegL", "LegR"]:
		var n := rig(key)
		if n:
			tw.tween_property(n, "rotation:x", deg_to_rad(-40.0), 0.7).set_delay(0.6)
	var hips := rig("Hips")
	if hips:
		tw.tween_property(hips, "position:y", rest_pos("Hips").y - 1.4, 0.7).set_delay(0.6)
	var spine := rig("Spine")
	if spine:
		tw.tween_property(spine, "rotation:x", deg_to_rad(55.0), 1.0).set_delay(1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var head := rig("Head")
	if head:
		tw.tween_property(head, "rotation:z", deg_to_rad(35.0), 0.8).set_delay(1.2)
	var el := rig("EyeLight")
	if el:
		tw.tween_property(el, "light_energy", 0.0, 1.5).set_delay(1.0)
	tw.chain().tween_callback(_death_burst)

func _death_burst() -> void:
	for k in 3:
		debris(position + Vector3(randf_range(-1, 1), 2.5, randf_range(-1, 1)), Color(1.0, 0.75, 0.2), 14, 7.0)
	debris(position + Vector3(0, 2.0, 0), Color(0.3, 0.3, 0.32), 16, 6.0)
	director.shake(0.5)
	SoundManager.play_landing_impact(director)
