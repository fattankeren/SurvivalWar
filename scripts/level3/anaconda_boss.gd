extends "res://scripts/level3/boss_base.gd"

## Phase 3 boss: GIANT ANACONDA ZOMBIE. A ~22 m rotting anaconda (head ~5x the player when it
## rears up): dark green with black blotches, moss and river weed, torn flanks with bare ribs,
## a half-exposed skull and red eyes. Exactly 64 hits. The player fights from the boat.
## Model: scenes/wilderness/anaconda_boss_model.scn - a Head (Jaw, Tongue, EyeLight) and Seg0..N
## body segments; the body follows the trail of the head, so it really slithers through the water.
## The boss node sits at the boat centre (arena origin); everything here is arena-local.
##   Swim           - circles the boat close to the rails: its body is in reach of melee from the
##                    sides and of guns ahead of the bow
##   Skill 1  Spawn River Serpents - rears its head out of the water and calls up to 3 player-sized
##            serpents that swim to the boat and strike over the rail (telegraphed, 1 HP)
##   Skill 2  Anaconda Charge - lifts its head, swims ahead of the bow and draws back while a lane
##            lights up along the boat, then lunges through it: 50% of max HP. Dodge to the other
##            side of the boat.

const MODEL_SCN := "res://scenes/wilderness/anaconda_boss_model.scn"
const SERPENT_SCN := "res://scenes/wilderness/river_serpent_model.scn"
const SEGS := 28
const SPACING := 0.8
const WATER_Y := -0.45
const ATTACK_INTERVAL := 5.0
const ORBIT_X := 3.55
const ORBIT_Z := 6.4
const SWIM_SPEED := 5.0
const CHARGE_TELEGRAPH := 1.3
const CHARGE_WIDTH := 2.4
const CHARGE_SPEED := 20.0
const BOAT_HALF_X := 2.45
const BOAT_MIN_Z := -4.9
const BOAT_MAX_Z := 3.1
const MAX_SERPENTS := 3

var _model: Node3D
var _head: Node3D
var _jaw: Node3D
var _tongue: Node3D
var _eye: OmniLight3D
var _segs: Array[Node3D] = []
var _seg_r: Array[float] = []
var _hp: Vector3 = Vector3(0, 0, -14)   # head position (xz) in arena-local space
var _lift: float = -2.0                 # head height above the water
var _yaw: float = 0.0
var _trail: Array[Vector3] = []
var _theta: float = -PI * 0.5
var _state: String = "intro"
var _t: float = 0.0
var _anim_t: float = 0.0
var _attack_clock: float = 3.0
var _last_attack: String = ""
var _charge_x: float = 0.0
var _charge_from: Vector3 = Vector3.ZERO
var _charge_hit_done: bool = false
var _flash: float = 0.0
var _flash_seg: int = -1
var _serpents: Array = []
var _serpent_scene: PackedScene
var _jaw_open: float = 0.0
var attacks_started: int = 0            # tests

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(0.7, 0.9, 0.6)
	aura.light_energy = 1.4
	aura.omni_range = 16.0
	aura.position = Vector3(0, 7.0, -4.0)
	add_child(aura)
	boss_name = "GIANT ANACONDA ZOMBIE"
	max_hits = 64
	hits_left = 64
	hit_radius = 0.9
	aim_height = 0.6
	_model = load_rig(MODEL_SCN)
	_head = rig("Head")
	_jaw = rig("Jaw")
	_tongue = rig("Tongue")
	_eye = rig("EyeLight") as OmniLight3D
	for i in SEGS:
		var s := rig("Seg%d" % i)
		_segs.append(s)
		var t := float(i) / (SEGS - 1)
		_seg_r.append(0.85 if i == 0 else (0.98 if t < 0.4 else lerpf(0.98, 0.16, (t - 0.4) / 0.6)))
	_serpent_scene = load(SERPENT_SCN)
	# start submerged ahead of the bow, body trailing away downstream-left
	_trail.clear()
	for k in 200:
		_trail.append(_hp + Vector3(-k * 0.12, 0, -k * 0.06))
	_place_body(0.0)

func start_fight() -> void:
	super.start_fight()
	_state = "circle"
	_theta = atan2(_hp.z / ORBIT_Z, _hp.x / ORBIT_X)
	SoundManager.play_boss_roar(director)

# ---------------------------------------------------------------- geometry for hits

func _parts() -> Array:
	var out: Array = [[_head.global_position, 0.9]]
	for i in _segs.size():
		out.append([_segs[i].global_position, _seg_r[i]])
	return out

func distance_to_point(p_world: Vector3) -> float:
	var best := 999.0
	for part in _parts():
		var c: Vector3 = part[0]
		best = minf(best, Vector2(p_world.x - c.x, p_world.z - c.z).length() - float(part[1]))
	return best

func spark_point(p_world: Vector3) -> Vector3:
	var best := 999.0
	var at := _head.global_position
	var idx := -1
	var parts := _parts()
	for i in parts.size():
		var c: Vector3 = parts[i][0]
		var d := Vector2(p_world.x - c.x, p_world.z - c.z).length() - float(parts[i][1])
		if d < best:
			best = d
			at = c
			idx = i - 1
	_flash_seg = idx
	return at + Vector3(0, 0.45, 0)

func push_dir_from(p_local: Vector3) -> Vector3:
	return Vector3.ZERO # the player is on the boat; the body never shoves them

# ---------------------------------------------------------------- frame update

func _process(delta: float) -> void:
	_anim_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
	_update_serpents(delta)
	if _state == "dead":
		return
	if _active and _alive:
		_t += delta
		_attack_clock -= delta
	match _state:
		"intro":
			_swim_orbit(delta, 0.6)
			_lift = move_toward(_lift, 0.6, delta * 1.4)
		"circle":
			_swim_orbit(delta, 1.0)
			_lift = move_toward(_lift, 0.55 + sin(_anim_t * 1.2) * 0.15, delta * 2.5)
			_jaw_open = move_toward(_jaw_open, 0.12 + maxf(0.0, sin(_anim_t * 0.9)) * 0.15, delta)
			if _active and _attack_clock <= 0.0:
				_begin_attack()
		"summon":
			# rears up out of the water, gaping and shaking, calling the serpents
			_lift = lerpf(_lift, 4.2, 1.0 - exp(-4.0 * delta))
			_jaw_open = move_toward(_jaw_open, 1.0, delta * 3.0)
			_yaw += sin(_anim_t * 18.0) * 0.6 * delta
			if _t >= 0.7 and not _tele_done():
				_set_tele_done()
				_spawn_serpents()
			if _t >= 1.6:
				_state = "circle"
				_theta = atan2(_hp.z / ORBIT_Z, _hp.x / ORBIT_X)
		"charge_move":
			# swims round to a launch point ahead of the bow, lining up with the player
			var target := Vector3(_charge_x, 0, -13.0)
			_move_head_towards(target, 9.0, delta)
			_lift = move_toward(_lift, 2.4, delta * 3.0)
			if Vector2(_hp.x - target.x, _hp.z - target.z).length() < 0.4 or _t > 2.2:
				_state = "charge_draw"
				_t = 0.0
				_charge_from = Vector3(_charge_x, 0, -13.0)
				warn_rect(Vector3(_charge_x, 0, -12.0), Vector3(0, 0, 1), CHARGE_WIDTH, 22.0, CHARGE_TELEGRAPH)
				SoundManager.play_boss_roar(director)
		"charge_draw":
			# rises high and pulls its head back, jaws wide open: the tell
			var k := clampf(_t / CHARGE_TELEGRAPH, 0.0, 1.0)
			_hp = _hp.lerp(_charge_from + Vector3(0, 0, -1.8 * k), 1.0 - exp(-8.0 * delta))
			_lift = lerpf(2.4, 4.4, k)
			_jaw_open = k
			_yaw = lerp_angle(_yaw, 0.0, 1.0 - exp(-10.0 * delta))
			if _t >= CHARGE_TELEGRAPH:
				_state = "charge_lunge"
				_t = 0.0
				_charge_hit_done = false
				SoundManager.play_roll_rumble(director)
		"charge_lunge":
			var prev_z := _hp.z
			_hp.z += CHARGE_SPEED * delta
			_hp.x = _charge_x
			_yaw = 0.0
			_lift = move_toward(_lift, 1.3, delta * 8.0)
			_jaw_open = 1.0 if _hp.z < director.player_local().z - 1.0 else move_toward(_jaw_open, 0.0, delta * 10.0)
			_push_trail()
			var pz: float = director.player_local().z
			if not _charge_hit_done and prev_z <= pz and _hp.z > pz:
				_charge_hit_done = true
				SoundManager.play_croc_snap(director)
				director.shake(0.45)
				if abs(director.player_local().x - _charge_x) <= CHARGE_WIDTH * 0.5 + 0.3:
					hurt_player(int(ceil(game.max_hp * 0.5)))
			if _hp.z >= 11.0:
				_state = "charge_dive"
				_t = 0.0
				debris(Vector3(_hp.x, WATER_Y, _hp.z), Color(0.5, 0.6, 0.62), 22, 7.0)
				SoundManager.play_splash(director)
		"charge_dive":
			_hp.z += 6.0 * delta
			_lift = move_toward(_lift, -2.2, delta * 5.0)
			_push_trail()
			if _t >= 0.9:
				# resurface beside the boat and pick up the orbit again
				_state = "circle"
				_theta = atan2(clampf(_hp.z / ORBIT_Z, -1, 1), _hp.x / ORBIT_X if abs(_hp.x) > 0.1 else 1.0)
	_place_body(delta)

# Orbit around the boat close to the rails
func _swim_orbit(delta: float, speed_k: float) -> void:
	var r := sqrt((ORBIT_X * ORBIT_X + ORBIT_Z * ORBIT_Z) * 0.5)
	_theta += SWIM_SPEED * speed_k / r * delta
	var target := Vector3(cos(_theta) * ORBIT_X, 0, sin(_theta) * ORBIT_Z)
	_move_head_towards(target, SWIM_SPEED * 1.6 * speed_k, delta)

func _move_head_towards(target: Vector3, spd: float, delta: float) -> void:
	var d := Vector3(target.x - _hp.x, 0, target.z - _hp.z)
	if d.length() > 0.001:
		var step := minf(d.length(), spd * delta)
		_hp += d.normalized() * step
		_yaw = lerp_angle(_yaw, atan2(d.x, d.z), 1.0 - exp(-6.0 * delta))
	_push_trail()

func _push_trail() -> void:
	if _trail.is_empty() or _trail[0].distance_to(_hp) >= 0.12:
		_trail.push_front(Vector3(_hp.x, 0, _hp.z))
		if _trail.size() > 260:
			_trail.resize(260)

# Put the head at _hp/_lift and every segment along the head's trail; the neck lifts with the
# head, the body ripples in the water, and anything crossing the boat slides over the deck.
func _place_body(delta: float) -> void:
	var swim := sin(_anim_t * 2.2) * 0.1
	_head.position = Vector3(_hp.x, WATER_Y + 0.35 + _lift + swim, _hp.z)
	var pitch := clampf(-_lift * 0.06, -0.35, 0.1) if _state != "charge_draw" else -0.25
	_head.rotation = Vector3(pitch, _yaw, sin(_anim_t * 1.7) * 0.06)
	var k := 0
	var acc := 0.0
	var want := 1.3
	var prev: Vector3 = _trail[0] if not _trail.is_empty() else _hp
	var last_pos := Vector3(_hp.x, 0, _hp.z)
	for i in _segs.size():
		var pos := prev
		while k < _trail.size() - 1:
			var a: Vector3 = _trail[k]
			var b: Vector3 = _trail[k + 1]
			var l := a.distance_to(b)
			if acc + l >= want:
				pos = a.lerp(b, (want - acc) / maxf(l, 0.0001))
				break
			acc += l
			k += 1
			pos = b
		var neck := pow(maxf(0.0, 1.0 - float(i) / 7.0), 1.6)
		var y := WATER_Y - 0.05 + _lift * neck * 0.9 + sin(_anim_t * 2.4 - i * 0.45) * 0.12 * (1.0 - neck)
		if abs(pos.x) < BOAT_HALF_X + _seg_r[i] * 0.6 and pos.z > BOAT_MIN_Z and pos.z < BOAT_MAX_Z:
			y = maxf(y, 0.35 + _seg_r[i] * 0.55) # sliding over the deck
		var seg := _segs[i]
		var p3 := Vector3(pos.x, y, pos.z)
		var dir := last_pos - Vector3(pos.x, 0, pos.z)
		seg.position = seg.position.lerp(p3, 1.0 if delta <= 0.0 else 1.0 - exp(-20.0 * delta))
		if dir.length() > 0.01:
			seg.rotation.y = atan2(dir.x, dir.z)
		var pulse := 1.0
		if _flash > 0.0 and abs(i - _flash_seg) <= 1:
			pulse = 1.0 + _flash * 0.8
		seg.scale = _rest["Seg%d" % i][2] * pulse
		last_pos = Vector3(pos.x, 0, pos.z)
		want += SPACING
	if _jaw:
		_jaw.rotation.x = _rest["Jaw"][1].x + deg_to_rad(55.0) * _jaw_open
	if _tongue:
		var flick := maxf(0.0, sin(_anim_t * 7.0)) if fmod(_anim_t, 2.6) < 0.5 and _jaw_open < 0.4 else 0.0
		_tongue.scale = Vector3(1, 1, 0.2 + flick * 1.0)
	if _eye:
		var warn := _state in ["charge_draw", "summon", "charge_move"]
		_eye.light_energy = lerpf(_eye.light_energy, (6.0 if warn else 2.2 + sin(_anim_t * 3.0) * 0.4) + _flash * 8.0, 1.0 - exp(-8.0 * maxf(delta, 0.016)))

# ---------------------------------------------------------------- attacks

var _tele_flag: bool = false
func _tele_done() -> bool:
	return _tele_flag
func _set_tele_done() -> void:
	_tele_flag = true

func _begin_attack() -> void:
	_attack_clock = ATTACK_INTERVAL
	attacks_started += 1
	_t = 0.0
	_tele_flag = false
	var alive := _serpents_alive()
	if _last_attack != "summon" and alive < 2 and (_last_attack == "charge" or attacks_started == 1):
		_state = "summon"
		_last_attack = "summon"
		SoundManager.play_boss_roar(director)
	else:
		_state = "charge_move"
		_last_attack = "charge"
		_charge_x = clampf(director.player_local().x, -1.9, 1.9)
		SoundManager.play_zombie_growl(director)

# ---------------------------------------------------------------- river serpents (minions)

func _serpents_alive() -> int:
	var n := 0
	for s in _serpents:
		if s["state"] != "dead":
			n += 1
	return n

## Serpents strike from every side of the player: each one picks a bearing relative to the way the
## player faces (left, right, behind - now and then in front), comes up out of the water on that
## side, swims round the hull (never through it) to the nearest point of the boat in that direction,
## shows a warning circle and lunges over the rail at the player.
const SERPENT_BEARINGS := {"left": 30, "right": 30, "back": 30, "front": 10}
const SERPENT_REACH := 2.6     # how far a lunge reaches onto the deck past the rail
const SERPENT_STRIKE_R := 0.95

func _player_facing() -> Vector3:
	var y: float = game.current_steer_yaw if game else 0.0
	return Vector3(-sin(y), 0, -cos(y))

func _bearing_dir(bearing: String) -> Vector3:
	var f := _player_facing()
	var r := Vector3(-f.z, 0, f.x) # the player's right hand
	match bearing:
		"left": return -r
		"right": return r
		"back": return -f
	return f

# Pick a bearing, preferring one no other serpent is using right now
func _pick_bearing(exclude_self: Dictionary = {}) -> String:
	var used := {}
	for o in _serpents:
		if o != exclude_self and o["state"] in ["emerge", "approach", "windup", "bite"]:
			used[o.get("bearing", "")] = true
	var pool := {}
	for b in SERPENT_BEARINGS:
		if not used.has(b):
			pool[b] = SERPENT_BEARINGS[b]
	if pool.is_empty():
		pool = SERPENT_BEARINGS
	var total := 0
	for b in pool:
		total += int(pool[b])
	var roll := randi() % maxi(total, 1)
	for b in pool:
		roll -= int(pool[b])
		if roll < 0:
			return b
	return "left"

# Where a ray from the player along d leaves the deck (the boat as a rectangle)
func _boat_edge(p: Vector3, d: Vector3) -> Vector3:
	var t := 99.0
	if abs(d.x) > 0.0001:
		t = minf(t, ((BOAT_HALF_X if d.x > 0.0 else -BOAT_HALF_X) - p.x) / d.x)
	if abs(d.z) > 0.0001:
		t = minf(t, ((BOAT_MAX_Z if d.z > 0.0 else BOAT_MIN_Z) - p.z) / d.z)
	return Vector3(p.x, 0, p.z) + d * maxf(t, 0.0)

func _in_hull(q: Vector3, pad: float) -> bool:
	return abs(q.x) < BOAT_HALF_X + pad and q.z > BOAT_MIN_Z - pad and q.z < BOAT_MAX_Z + pad

# Steer for target round the hull. If the straight line crosses the boat, go corner to corner the
# short way round; the chosen way (clockwise / anticlockwise) sticks until the serpent arrives, so it
# never dithers at a corner.
func _swim_target(from: Vector3, target: Vector3, s: Dictionary = {}) -> Vector3:
	var blocked := false
	for k in range(1, 8):
		if _in_hull(from.lerp(target, k / 8.0), 0.4):
			blocked = true
			break
	if not blocked:
		s.erase("route")
		return target
	var cz := (BOAT_MIN_Z + BOAT_MAX_Z) * 0.5
	var X := BOAT_HALF_X + 1.0
	var corners := [Vector3(-X, 0, BOAT_MIN_Z - 1.0), Vector3(X, 0, BOAT_MIN_Z - 1.0), Vector3(X, 0, BOAT_MAX_Z + 1.0), Vector3(-X, 0, BOAT_MAX_Z + 1.0)]
	var a_from := atan2(from.z - cz, from.x)
	var a_to := atan2(target.z - cz, target.x)
	var way: float = s.get("route", 0.0)
	if way == 0.0:
		way = 1.0 if wrapf(a_to - a_from, -PI, PI) >= 0.0 else -1.0
		if not _in_hull(from, 0.4):
			s["route"] = way # commit only once clear of the boat (never from a spot on the deck)
	var best: Vector3 = target
	var best_d := TAU
	var to_target := wrapf((a_to - a_from) * way, 0.0, TAU)
	for c in corners:
		var dc := wrapf((atan2(c.z - cz, c.x) - a_from) * way, 0.0, TAU)
		if dc > 0.06 and dc < best_d and dc < to_target and from.distance_to(c) > 0.5:
			best_d = dc
			best = c
	return best

func _start_approach(s: Dictionary, bearing: String) -> void:
	s["bearing"] = bearing
	s["dir"] = _bearing_dir(bearing)
	s["state"] = "approach"
	s["t"] = 0.0
	s.erase("route")

func _spawn_serpents() -> void:
	var want := MAX_SERPENTS - _serpents_alive()
	var p: Vector3 = director.player_local() if director else Vector3.ZERO
	for k in want:
		var node: Node3D = _serpent_scene.instantiate()
		get_parent().add_child(node)
		var s := {"node": node, "head": node.find_child("Head", true, false), "jaw": node.find_child("Jaw", true, false),
			"segs": [], "trail": [] as Array[Vector3], "pos": Vector3.ZERO, "yaw": 0.0,
			"state": "emerge", "t": 0.0, "hp": 2, "cd": 0.0, "lift": -1.2, "flash": 0.0, "strike": Vector3.ZERO,
			"bearing": "", "dir": Vector3.LEFT}
		_serpents.append(s)
		var bearing := _pick_bearing(s)
		s["bearing"] = bearing
		s["dir"] = _bearing_dir(bearing)
		# surface out in the water on the side it will strike from
		var d: Vector3 = s["dir"]
		var start := _boat_edge(p, d) + d * randf_range(3.5, 5.0) + Vector3(-d.z, 0, d.x) * randf_range(-2.0, 2.0)
		s["pos"] = start
		s["yaw"] = atan2(-d.x, -d.z)
		var segs: Array = []
		for i in 8:
			segs.append(node.find_child("Seg%d" % i, true, false))
		s["segs"] = segs
		var trail: Array[Vector3] = []
		for j in 40:
			trail.append(start + d * j * 0.08)
		s["trail"] = trail
		debris(start + Vector3(0, WATER_Y, 0), Color(0.45, 0.55, 0.55), 10, 4.0)
		shock_ring(start + Vector3(0, WATER_Y, 0), Color(0.6, 0.8, 0.85, 0.7), 2.5, 0.5)
	if want > 0:
		SoundManager.play_splash(director)

func _update_serpents(delta: float) -> void:
	var p: Vector3 = director.player_local() if director else Vector3.ZERO
	for s in _serpents.duplicate():
		var node = s["node"]
		if not is_instance_valid(node):
			_serpents.erase(s)
			continue
		s["t"] += delta
		s["cd"] = maxf(0.0, s["cd"] - delta)
		s["flash"] = maxf(0.0, s["flash"] - delta)
		var pos: Vector3 = s["pos"]
		var d: Vector3 = s["dir"]
		match s["state"]:
			"emerge":
				s["lift"] = move_toward(s["lift"], 0.1, delta * 2.5)
				if s["t"] > 0.6:
					_start_approach(s, s["bearing"])
			"approach":
				# the spot in the water just off the rail, on its side of the player
				var edge := _boat_edge(p, d)
				var spot := edge + d * 0.9
				var aim := _swim_target(pos, spot, s)
				var to := aim - pos
				to.y = 0
				var wig := Vector3(-to.z, 0, to.x).normalized() * sin(_anim_t * 9.0) * 0.6 if to.length() > 0.1 else Vector3.ZERO
				if to.length() > 0.05:
					pos += (to.normalized() * 3.6 + wig) * delta
					s["yaw"] = lerp_angle(s["yaw"], atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
				pos = _push_out_of_hull(pos)
				s["lift"] = move_toward(s["lift"], 0.1, delta)
				if (pos.distance_to(spot) < 0.5 or s["t"] > 5.0) and _alive:
					s["state"] = "windup"
					s["t"] = 0.0
					s["edge"] = edge
					# the lunge lands on the player if they are within reach of that rail
					s["strike"] = edge + (Vector3(p.x, 0, p.z) - edge).limit_length(SERPENT_REACH)
					warn_circle(s["strike"], SERPENT_STRIKE_R, 0.65)
			"windup":
				var strike: Vector3 = s["strike"]
				s["lift"] = move_toward(s["lift"], 0.75, delta * 3.0)
				s["yaw"] = lerp_angle(s["yaw"], atan2(strike.x - pos.x, strike.z - pos.z), 1.0 - exp(-10.0 * delta))
				pos = pos.move_toward(_boat_edge(p, d) + d * 1.3, delta * 1.0) # coils back
				if s["t"] >= 0.65:
					s["state"] = "bite"
					s["t"] = 0.0
					s["from"] = pos
			"bite":
				var strike: Vector3 = s["strike"]
				var from: Vector3 = s.get("from", pos)
				pos = from.lerp(strike, clampf(s["t"] / 0.15, 0, 1))
				s["lift"] = 0.95
				if s["t"] >= 0.15:
					if in_circle(p, strike, SERPENT_STRIKE_R) and _alive:
						hurt_player(1)
					SoundManager.play_croc_snap(director)
					s["state"] = "retreat"
					s["t"] = 0.0
			"retreat":
				var edge2: Vector3 = s.get("edge", pos)
				pos = pos.move_toward(edge2 + d * 2.0, delta * 4.0)
				# slides back along its own lunge, over the rail (no snapping to another side)
				s["lift"] = move_toward(s["lift"], 0.1, delta * 2.0)
				if s["t"] >= 1.4:
					_start_approach(s, _pick_bearing(s)) # next time from another side
			"dead":
				s["lift"] -= delta * 2.0
				if s["t"] > 1.2:
					node.queue_free()
					_serpents.erase(s)
					continue
		s["pos"] = pos
		_pose_serpent(s, delta)

# Keep a swimming serpent out of the boat (the lunge itself may cross the rail)
func _push_out_of_hull(q: Vector3) -> Vector3:
	var pad := 0.55
	if not _in_hull(q, pad):
		return q
	var dx_l: float = q.x - (-BOAT_HALF_X - pad)
	var dx_r: float = (BOAT_HALF_X + pad) - q.x
	var dz_f: float = q.z - (BOAT_MIN_Z - pad)
	var dz_b: float = (BOAT_MAX_Z + pad) - q.z
	var m: float = minf(minf(dx_l, dx_r), minf(dz_f, dz_b))
	if m == dx_l:
		q.x = -BOAT_HALF_X - pad
	elif m == dx_r:
		q.x = BOAT_HALF_X + pad
	elif m == dz_f:
		q.z = BOAT_MIN_Z - pad
	else:
		q.z = BOAT_MAX_Z + pad
	return q

func _pose_serpent(s: Dictionary, delta: float) -> void:
	var pos: Vector3 = s["pos"]
	var trail: Array[Vector3] = s["trail"]
	if trail.is_empty() or trail[0].distance_to(pos) >= 0.05:
		trail.push_front(Vector3(pos.x, 0, pos.z))
		if trail.size() > 60:
			trail.resize(60)
	var head: Node3D = s["head"]
	var lift: float = s["lift"]
	head.position = Vector3(pos.x, WATER_Y + 0.12 + lift, pos.z)
	head.rotation = Vector3(-0.15 if s["state"] == "windup" else 0.0, s["yaw"], 0)
	head.scale = Vector3.ONE * (1.0 + s["flash"] * 1.5)
	var jaw: Node3D = s["jaw"]
	if jaw:
		jaw.rotation.x = deg_to_rad(50.0) if s["state"] in ["windup", "bite"] else deg_to_rad(8.0)
	var want := 0.32
	var acc := 0.0
	var k := 0
	var last := Vector3(pos.x, 0, pos.z)
	var segs: Array = s["segs"]
	for i in segs.size():
		var at: Vector3 = trail[trail.size() - 1]
		while k < trail.size() - 1:
			var a: Vector3 = trail[k]
			var b: Vector3 = trail[k + 1]
			var l := a.distance_to(b)
			if acc + l >= want:
				at = a.lerp(b, (want - acc) / maxf(l, 0.0001))
				break
			acc += l
			k += 1
		var seg: Node3D = segs[i]
		var neck := maxf(0.0, 1.0 - i / 3.0)
		seg.position = Vector3(at.x, WATER_Y + 0.08 + lift * neck * 0.8 + sin(_anim_t * 8.0 - i) * 0.04, at.z)
		var d := last - at
		if d.length() > 0.01:
			seg.rotation.y = atan2(d.x, d.z)
		last = at
		want += 0.24

# Called by gameplay_scene for every swing / shot that could reach the boss
func hit_minions(points: Array, reach: float) -> bool:
	var any := false
	for s in _serpents:
		if s["state"] == "dead" or s["state"] == "emerge" or s["cd"] > 0.0:
			continue
		var head: Node3D = s["head"]
		var hp: Vector3 = head.global_position
		for q in points:
			if Vector2(q.x - hp.x, q.z - hp.z).length() <= reach + 0.25:
				s["cd"] = 0.3
				s["hp"] -= 1
				s["flash"] = 0.15
				any = true
				var kd: Vector3 = s.get("dir", Vector3.LEFT)
				s["pos"] = s["pos"] + kd * 0.7 # knocked back off the rail
				if game:
					game._spawn_hit_sparks(hp + Vector3(0, 0.2, 0))
				if s["hp"] <= 0:
					s["state"] = "dead"
					s["t"] = 0.0
					debris(Vector3(hp.x, WATER_Y, hp.z) - get_parent().global_position, Color(0.4, 0.5, 0.5), 10, 4.0)
					if game:
						game._add_score(15)
						game.award_kill_bp()
				else:
					s["state"] = "retreat"
					s["t"] = 0.4
				break
	return any

# ---------------------------------------------------------------- reactions

func _on_hit() -> void:
	_flash = 0.18

func _on_death() -> void:
	_state = "dead"
	for s in _serpents:
		if s["state"] != "dead":
			s["state"] = "dead"
			s["t"] = 0.0
	SoundManager.play_boss_roar(director)
	# rears up thrashing, then crashes down into the river and sinks
	var tw: Tween = create_tween()
	tw.tween_method(_death_rise, _lift, 5.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_death_fall, 5.0, -0.2, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_death_splash)
	if _eye:
		tw.tween_property(_eye, "light_energy", 0.0, 1.0)
	tw.tween_property(_model, "position:y", -4.0, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _death_rise(v: float) -> void:
	_lift = v
	_yaw += 0.25 * sin(v * 9.0)
	_jaw_open = 1.0
	_place_body(0.016)

func _death_fall(v: float) -> void:
	_lift = v
	_place_body(0.016)

func _death_splash() -> void:
	if director:
		director.shake(0.6)
		SoundManager.play_splash(director)
	debris(Vector3(_hp.x, WATER_Y, _hp.z), Color(0.5, 0.6, 0.62), 30, 9.0)
	shock_ring(Vector3(_hp.x, WATER_Y, _hp.z), Color(0.6, 0.8, 0.85, 0.8), 7.0, 0.8)
