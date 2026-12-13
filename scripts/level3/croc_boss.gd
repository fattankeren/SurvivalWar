extends "res://scripts/level3/boss_base.gd"

## Phase 2 boss: SWAMP CROCODILE ZOMBIE (~4x the player, 8.5 m long, built in
## generate_wilderness_assets.gd with jointed head / jaw / legs / tail). Exactly 32 hits.
## Attacks every 4 seconds; each landed attack removes 25% of the player's max HP.
##   Crocodile Roll - lowers its body, a lane lights up along its heading, then it rolls over
##                    three times down that lane and settles back upright.
##   Deadly Bite    - jaws gape wide and the head draws back (wind-up) with a cone telegraph,
##                    then it lunges forward and snaps shut.

const MODEL_SCN := "res://scenes/wilderness/croc_boss_model.scn"
const ATTACK_INTERVAL := 4.0
const ROLL_TELEGRAPH := 1.2
const ROLL_TIME := 1.4
const ROLL_LENGTH := 10.0
const ROLL_WIDTH := 3.4
const BITE_TELEGRAPH := 1.0
const BITE_RANGE := 6.2
const BITE_HALF_ANGLE := 32.0

var _model: Node3D
var _body: Node3D
var _head: Node3D
var _jaw: Node3D
var _legs: Array[Node3D] = []
var _tails: Array[Node3D] = []
var _state: String = "idle"
var _t: float = 0.0
var _anim_t: float = 0.0
var _attack_clock: float = 2.0     # first attack 2 s after the fight starts, then every 4 s
var _attack: String = ""
var _last_attack: String = ""
var _dir: Vector3 = Vector3.FORWARD
var _start: Vector3 = Vector3.ZERO
var _rolled_hit: bool = false
var _flash: float = 0.0
var attacks_started: int = 0       # exposed for tests
var _body_y: float = 0.72
var _head_z: float = 1.85
var _jaw_x: float = 0.0
var _leg_rest: Array[Vector3] = []
var _gait: float = 0.0
var _walk: float = 0.0
var _whip_t: float = -1.0
var _whip_cd: float = 1.5
var _whip_done: bool = false
var _whip_dir: Vector3 = Vector3.BACK
var _whip_apex: Vector3 = Vector3.ZERO
var _whip_side: float = 1.0

func _ready() -> void:
	# Eerie aura light so the boss reads clearly in the dark arena
	var aura := OmniLight3D.new()
	aura.light_color = Color(0.7, 1.0, 0.5)
	aura.light_energy = 2.0
	aura.omni_range = 12.0
	aura.position = Vector3(0, 3.5, 1.5)
	add_child(aura)
	boss_name = "SWAMP CROCODILE ZOMBIE"
	max_hits = 32
	hits_left = 32
	hit_radius = 0.95
	aim_height = 1.2
	_model = load(MODEL_SCN).instantiate()
	add_child(_model)
	_body = _model.find_child("Body", true, false)
	_head = _model.find_child("Head", true, false)
	_jaw = _model.find_child("Jaw", true, false)
	for i in 4:
		_legs.append(_model.find_child("Leg%d" % i, true, false))
	for i in 6:
		_tails.append(_model.find_child("Tail%d" % i, true, false))
	_body_y = _body.position.y
	_head_z = _head.position.z
	_jaw_x = _jaw.rotation.x
	for l in _legs:
		_leg_rest.append(l.rotation)

func start_fight() -> void:
	super.start_fight()
	_state = "crawl"
	# 25% of the player's max HP per landed attack
	damage = int(ceil(game.max_hp * 0.25))

# The body is long: measure against the snout-to-tail segment instead of a single point
func _segment() -> Array:
	var f := forward()
	var c := global_position
	return [c + f * 3.7, c - f * 4.5]

func distance_to_point(p_world: Vector3) -> float:
	var seg := _segment()
	var a := Vector2(seg[0].x, seg[0].z)
	var b := Vector2(seg[1].x, seg[1].z)
	var p := Vector2(p_world.x, p_world.z)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) - hit_radius

func push_dir_from(p_local: Vector3) -> Vector3:
	var f := forward()
	var a := position + f * 3.7
	var b := position - f * 4.5
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var p := Vector2(p_local.x, p_local.z)
	var t := clampf((p - Vector2(a.x, a.z)).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var near := Vector2(a.x, a.z) + ab * t
	var d := p - near
	return Vector3(d.x, 0, d.y).normalized() if d.length() > 0.01 else Vector3(-f.z, 0, f.x)

func _process(delta: float) -> void:
	_anim_t += delta
	_animate_idle(delta)
	if _flash > 0.0:
		_flash -= delta
		_body.scale = Vector3.ONE * (1.0 + _flash * 0.25)
	if not _alive or not _active:
		return
	_t += delta
	_attack_clock -= delta
	_update_whip(delta)
	match _state:
		"crawl":
			face_player(delta, 1.4)
			var d := dist_to_player()
			if d > 5.0:
				position += forward() * 1.5 * delta
			clamp_to_arena()
			if _attack_clock <= 0.0:
				_begin_attack()
		"roll_windup":
			# body sinks low and trembles while the lane fills
			_body.position.y = lerpf(_body_y, _body_y - 0.32, clampf(_t / 0.5, 0, 1))
			_body.rotation.z = sin(_t * 40.0) * 0.04
			if _t >= ROLL_TELEGRAPH:
				_state = "rolling"
				_t = 0.0
				_rolled_hit = false
				SoundManager.play_roll_rumble(director)
		"rolling":
			var k := clampf(_t / ROLL_TIME, 0.0, 1.0)
			position = _start + _dir * ROLL_LENGTH * k
			_body.rotation.z = TAU * 3.0 * k   # three full rolls
			clamp_to_arena()
			if not _rolled_hit and distance_to_point(director.player_world()) <= 0.75:
				_rolled_hit = true
				hurt_player()
			if k >= 1.0:
				_state = "settle"
				_t = 0.0
		"settle":
			_body.rotation.z = 0.0
			_body.position.y = lerpf(_body_y - 0.32, _body_y, clampf(_t / 0.4, 0, 1))
			if _t >= 0.4:
				_state = "crawl"
		"bite_windup":
			# jaws gape, head rears back: the tell
			var k := clampf(_t / 0.45, 0.0, 1.0)
			_jaw.rotation.x = lerpf(_jaw_x, deg_to_rad(42.0), k)
			_head.rotation.x = lerpf(0.0, deg_to_rad(-16.0), k)
			_head.position.z = lerpf(_head_z, _head_z - 0.55, k)
			if _t >= BITE_TELEGRAPH:
				_state = "bite"
				_t = 0.0
				_start = position
		"bite":
			var k := clampf(_t / 0.22, 0.0, 1.0)
			position = _start + _dir * 2.4 * k
			_head.position.z = lerpf(_head_z - 0.55, _head_z + 0.45, k)
			_head.rotation.x = lerpf(deg_to_rad(-16.0), deg_to_rad(6.0), k)
			_jaw.rotation.x = lerpf(deg_to_rad(42.0), 0.0, k)
			clamp_to_arena()
			if k >= 1.0:
				var apex := _start + _dir * 3.8
				if in_cone(player_local(), _start + _dir * 1.6, _dir, BITE_RANGE, BITE_HALF_ANGLE):
					hurt_player()
				SoundManager.play_croc_snap(director)
				director.shake(0.3)
				_state = "bite_recover"
				_t = 0.0
		"bite_recover":
			var k := clampf(_t / 0.4, 0.0, 1.0)
			_head.position.z = lerpf(_head_z + 0.45, _head_z, k)
			_head.rotation.x = lerpf(deg_to_rad(6.0), 0.0, k)
			_jaw.rotation.x = lerpf(0.0, _jaw_x, k)
			if k >= 1.0:
				_state = "crawl"

func _begin_attack() -> void:
	_attack_clock = ATTACK_INTERVAL
	attacks_started += 1
	face_player(1.0, 100.0)
	_dir = forward()
	_t = 0.0
	var p := player_local()
	var head_pos := position + _dir * 1.6
	var close_in_front := in_cone(p, head_pos, _dir, BITE_RANGE, BITE_HALF_ANGLE + 10.0)
	# Bite when the player is in front and close; otherwise roll. Don't repeat bite three times.
	if close_in_front and _last_attack != "bite":
		_attack = "bite"
	elif close_in_front and randf() < 0.5:
		_attack = "bite"
	else:
		_attack = "roll"
	_last_attack = _attack
	if _attack == "roll":
		_state = "roll_windup"
		_start = position
		warn_rect(position - _dir * 1.0, _dir, ROLL_WIDTH, ROLL_LENGTH + 4.5, ROLL_TELEGRAPH)
		SoundManager.play_boss_roar(director)
	else:
		_state = "bite_windup"
		warn_cone(head_pos, _dir, BITE_RANGE, BITE_HALF_ANGLE, BITE_TELEGRAPH)
		SoundManager.play_zombie_growl(director)

# ---- Basic attack: TAIL WHIP. Only when the player sneaks behind or beside the tail; it runs on
# top of the crawl state and never shifts the strict 4 s skill schedule.
const WHIP_TELEGRAPH := 0.7
const WHIP_RANGE := 5.2
const WHIP_HALF_ANGLE := 65.0

func _update_whip(delta: float) -> void:
	_whip_cd -= delta
	if _whip_t < 0.0:
		if _state != "crawl" or _whip_cd > 0.0 or _attack_clock < WHIP_TELEGRAPH + 0.6:
			return
		var p := player_local()
		var tail_root := position - forward() * 3.0
		var to_p := Vector3(p.x - tail_root.x, 0, p.z - tail_root.z)
		if to_p.length() > WHIP_RANGE - 0.4:
			return
		var ang: float = rad_to_deg(abs(Vector2(to_p.x, to_p.z).angle_to(Vector2(forward().x, forward().z))))
		if ang < 100.0:
			return
		_whip_t = 0.0
		_whip_dir = to_p.normalized()
		_whip_apex = tail_root
		# swing comes from the opposite side of where the player stands
		_whip_side = -signf(forward().cross(_whip_dir).y) if abs(forward().cross(_whip_dir).y) > 0.05 else 1.0
		warn_cone(_whip_apex, _whip_dir, WHIP_RANGE, WHIP_HALF_ANGLE, WHIP_TELEGRAPH)
		SoundManager.play_zombie_growl(director)
		return
	_whip_t += delta
	if _whip_t >= WHIP_TELEGRAPH and not _whip_done:
		_whip_done = true
		if in_cone(player_local(), _whip_apex, _whip_dir, WHIP_RANGE, WHIP_HALF_ANGLE):
			hurt_player(1)
		slash_arc(_whip_apex, _whip_dir, WHIP_RANGE, WHIP_HALF_ANGLE, Color(0.6, 0.9, 0.5), 0.6)
		debris(_whip_apex + _whip_dir * 2.5, Color(0.22, 0.24, 0.16), 12, 5.0)
		SoundManager.play_croc_snap(director)
		director.shake(0.15)
	if _whip_t >= WHIP_TELEGRAPH + 0.5:
		_whip_t = -1.0
		_whip_done = false
		_whip_cd = 2.4

# ---- Procedural animation layered on every state: sprawled lizard walk, breathing, tail sway,
# a jaw that hangs and twitches, eyes that flare before every attack.
func _animate_idle(delta: float) -> void:
	if _state == "dead":
		return
	var moving := _state == "crawl" and _active and dist_to_player() > 5.0
	_gait = move_toward(_gait, 1.0 if moving else 0.0, delta * 3.0)
	_walk += delta * 6.0 * maxf(_gait, 0.15)
	for i in _legs.size():
		var leg := _legs[i]
		if leg == null:
			continue
		var ph := _walk + (0.0 if i == 0 or i == 3 else PI)  # diagonal pairs move together
		var sx := 1.0 if i % 2 == 0 else -1.0
		var swing := sin(ph) * 0.5 * _gait
		var lift := maxf(0.0, cos(ph)) * 0.35 * _gait
		var target := _leg_rest[i] + Vector3(0, swing * sx, lift * sx)
		if _state == "rolling":
			target = _leg_rest[i] + Vector3(0, 0, 0.5 * sx)    # legs tucked to the body while it rolls
		leg.rotation = leg.rotation.lerp(target, 1.0 - exp(-14.0 * delta))
	if _state != "rolling" and _state != "dead":
		_body.rotation.y = sin(_walk) * 0.06 * _gait
		_body.rotation.x = sin(_anim_t * 1.4) * 0.012
	# tail: lazy S-curve sway, or the whip (curl away, then lash across)
	for i in _tails.size():
		if _tails[i] == null:
			continue
		var ty := sin(_anim_t * 2.0 - i * 0.6) * (0.16 + 0.1 * _gait)
		if _state == "rolling":
			ty = 0.0
		if _whip_t >= 0.0:
			var curl := clampf(_whip_t / WHIP_TELEGRAPH, 0.0, 1.0)
			ty = -_whip_side * 0.3 * curl * (1.0 + i * 0.15)
			if _whip_t >= WHIP_TELEGRAPH:
				var s := clampf((_whip_t - WHIP_TELEGRAPH) / 0.16, 0.0, 1.0)
				ty = lerpf(-_whip_side * 0.3, _whip_side * 0.42, s) * (1.0 + i * 0.15)
		_tails[i].rotation.y = lerp_angle(_tails[i].rotation.y, ty, 1.0 - exp(-(30.0 if _whip_t >= WHIP_TELEGRAPH else 8.0) * delta))
	if _state == "crawl" and _head:
		_head.rotation.x = lerp_angle(_head.rotation.x, sin(_anim_t * 0.8) * 0.04, 1.0 - exp(-6.0 * delta))
	if _state == "crawl" and _jaw:
		_jaw.rotation.x = _jaw_x + maxf(0.0, sin(_anim_t * 1.3)) * 0.1 + (0.12 if fmod(_anim_t, 2.9) < 0.1 else 0.0)
	var el := _head.find_child("EyeLight", false, false) as OmniLight3D if _head else null
	if el:
		var warn := _state.ends_with("windup") or _whip_t >= 0.0
		el.light_energy = lerpf(el.light_energy, 5.0 if warn else 1.6 + sin(_anim_t * 3.0) * 0.3, 1.0 - exp(-8.0 * delta))

func _on_hit() -> void:
	_flash = 0.15
	if _head and (_state == "crawl"):
		_head.rotation.x = deg_to_rad(-10.0)   # flinches, then the crawl eases it back

func _on_death() -> void:
	_state = "dead"
	_whip_t = -1.0
	SoundManager.play_boss_roar(director)
	# thrashes, rolls onto its back with the legs twitching in the air, then sinks into the swamp
	var tw: Tween = create_tween()
	tw.tween_property(_body, "rotation:y", 0.35, 0.18)
	tw.tween_property(_body, "rotation:y", -0.35, 0.22)
	tw.tween_property(_body, "rotation:z", PI, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(_jaw, "rotation:x", deg_to_rad(35.0), 0.8)
	tw.parallel().tween_property(_body, "position:y", _body_y + 0.25, 1.0)
	for i in _legs.size():
		if _legs[i]:
			tw.parallel().tween_property(_legs[i], "rotation:x", 0.6 if i < 2 else -0.6, 1.2)
	var el := _head.find_child("EyeLight", false, false) if _head else null
	if el:
		tw.parallel().tween_property(el, "light_energy", 0.0, 2.0)
	tw.tween_interval(0.6)
	tw.tween_property(self, "position:y", -1.6, 2.0)
