extends "res://scripts/level3/boss_base.gd"

## Level 4 final boss: THE FERRIS WHEEL TITAN. A ~11 m ferris wheel come alive (6x the player):
## red / gold A-frame legs on bogies, a lit wheel with 8 coloured gondolas, a giant robot face with
## glowing eyes and a jaw of teeth and bulbs at the hub. Exactly 64 hits; hit its legs / base.
## Model: scenes/carnival/ferris_titan_model.scn (Wheel, Gondola0..7/Cab, Head, Jaw, Frame...).
##   Skill 1  Flying Gondolas - the wheel speeds up and lets gondolas fly one at a time (never all
##                              together) at the player: a line shows where each comes from and a
##                              circle where it lands; it smashes down (2 HP) and the gondola
##                              grows back on the wheel. More gondolas as it gets hurt.
##   Skill 2  Carnival Cyclone - all bulbs blaze, the wheel spins up and sends out two shock rings:
##                              first a disc around the titan, then a ring further out. Get out of
##                              the first, then step back inside (or run far) for the second. 3 HP
## Attacks come faster as its hits run out (5 s -> 3.4 s).

const MODEL_SCN := "res://scenes/carnival/ferris_titan_model.scn"
const HALF_BASE := 3.6
const CYCLONE_WARN := 1.6
const PULSE1_R := 7.0
const PULSE2_IN := 7.0
const PULSE2_OUT := 11.0
const GONDOLA_FLIGHT := 1.05

var _model: Node3D
var _wheel: Node3D
var _gondolas: Array[Node3D] = []
var _state: String = "intro"
var _t: float = 0.0
var _anim_t: float = 0.0
var _spin: float = 0.25
var _attack_clock: float = 3.0
var _next: String = "gondolas"
var _to_launch: int = 0
var _launched: int = 0
var _flying: Array = []
var _pulse: int = 0
var _triple: bool = false
var _flash: float = 0.0
var attacks_started: int = 0

func _ready() -> void:
	var aura := OmniLight3D.new()
	aura.light_color = Color(1.0, 0.8, 0.55)
	aura.light_energy = 2.4
	aura.omni_range = 18.0
	aura.position = Vector3(0, 8.0, 5.0)
	add_child(aura)
	boss_name = "THE FERRIS WHEEL TITAN"
	max_hits = 64
	hits_left = 64
	hit_radius = 1.4
	aim_height = 1.6
	damage = 4
	_model = load_rig(MODEL_SCN)
	_wheel = rig("Wheel")
	for k in 8:
		_gondolas.append(rig("Gondola%d" % k))

func start_fight() -> void:
	super.start_fight()
	_state = "idle"
	SoundManager.play_boss_roar(director)

# The body is a wide base: measure against the segment between its two legs
func distance_to_point(p_world: Vector3) -> float:
	var r := global_transform.basis.x.normalized()
	var a := global_position - r * HALF_BASE
	var b := global_position + r * HALF_BASE
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var p := Vector2(p_world.x - a.x, p_world.z - a.z)
	var t := clampf(p.dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (p - ab * t).length() - hit_radius

func push_dir_from(p_local: Vector3) -> Vector3:
	return Vector3(0, 0, 1)

func spark_point(p_world: Vector3) -> Vector3:
	return Vector3(clampf(p_world.x, global_position.x - HALF_BASE, global_position.x + HALF_BASE), 1.4, global_position.z + 0.8)

func _interval() -> float:
	return lerpf(4.2, 2.6, 1.0 - float(hits_left) / max_hits)

func _process(delta: float) -> void:
	_anim_t += delta
	_flash = maxf(0.0, _flash - delta)
	_update_flying(delta)
	if _state == "dead":
		_turn_wheel(delta)
		return
	_turn_wheel(delta)
	_animate_head(delta)
	if not _alive or not _active:
		return
	_t += delta
	_attack_clock -= delta
	match _state:
		"idle":
			_spin = move_toward(_spin, 0.25, delta * 1.5)
			# rolls slowly on its bogies to stay in front of the player
			var px: float = player_local().x
			position.x = move_toward(position.x, clampf(px, -3.0, 3.0), delta * 1.2)
			if _attack_clock <= 0.0:
				_attack_clock = _interval()
				attacks_started += 1
				_t = 0.0
				if _next == "gondolas":
					_state = "gondolas"
					_next = "cyclone"
					_launched = 0
					_to_launch = 4 + int(3.0 * (1.0 - float(hits_left) / max_hits) + 0.5)
					SoundManager.play_boss_roar(director)
				else:
					_state = "cyclone"
					_next = "gondolas"
					_pulse = 0
					warn_circle(position, PULSE1_R, CYCLONE_WARN)
					SoundManager.play_boss_incoming(director)
		"gondolas":
			_spin = move_toward(_spin, 2.4, delta * 3.0)
			# release one gondola every 0.6 s after a 0.8 s spin-up
			var due := int((_t - 0.8) / 0.45) + 1 if _t >= 0.8 else 0
			if _launched < mini(due, _to_launch):
				_launch_gondola()
				_launched += 1
			if _launched >= _to_launch and _t > 0.8 + _to_launch * 0.45 + GONDOLA_FLIGHT:
				_state = "idle"
		"cyclone":
			_spin = move_toward(_spin, 5.0, delta * 3.5)
			if director.has_method("_confetti_burst"):
				director.light_frenzy = 0.5
			if _pulse == 0 and _t >= CYCLONE_WARN:
				_pulse = 1
				if in_circle(player_local(), position, PULSE1_R):
					hurt_player(6) # half the player HP, like the anaconda charge
				shock_ring(position, Color(1.0, 0.85, 0.3, 0.85), PULSE1_R * 1.4, 0.45)
				director.shake(0.4)
				SoundManager.play_landing_impact(director)
				warn_annulus(position, PULSE2_IN, PULSE2_OUT, 1.0)
			elif _pulse == 1 and _t >= CYCLONE_WARN + 1.0:
				_pulse = 2
				if in_annulus(player_local(), position, PULSE2_IN, PULSE2_OUT):
					hurt_player(6) # half the player HP, like the anaconda charge
				shock_ring(position, Color(1.0, 0.35, 0.5, 0.85), PULSE2_OUT * 1.35, 0.55)
				director.shake(0.4)
				SoundManager.play_landing_impact(director)
				_triple = hits_left <= max_hits / 2
				if _triple:
					warn_circle(position, PULSE1_R, 1.1) # enraged: the disc comes back - step out again
			elif _pulse == 2 and _triple and _t >= CYCLONE_WARN + 2.1:
				_pulse = 3
				if in_circle(player_local(), position, PULSE1_R):
					hurt_player(6)
				shock_ring(position, Color(1.0, 0.85, 0.3, 0.85), PULSE1_R * 1.4, 0.45)
				director.shake(0.4)
				SoundManager.play_landing_impact(director)
			elif (_pulse == 2 and not _triple and _t >= CYCLONE_WARN + 1.8) or (_pulse == 3 and _t >= CYCLONE_WARN + 2.8):
				_state = "idle"

func _turn_wheel(delta: float) -> void:
	if _wheel == null:
		return
	_wheel.rotation.z += _spin * delta
	# gondolas hang straight down whatever the wheel does
	for g in _gondolas:
		if g:
			g.rotation.z = -_wheel.rotation.z + sin(_anim_t * 2.0 + g.get_index()) * 0.08 * minf(_spin, 2.0)

func _animate_head(delta: float) -> void:
	var head := rig("Head")
	var jaw := rig("Jaw")
	var angry := _state in ["gondolas", "cyclone"]
	if head:
		head.rotation.z = sin(_anim_t * 0.8) * 0.06 + (sin(_anim_t * 30.0) * 0.05 if _flash > 0.0 else 0.0)
	if jaw:
		jaw.position.y = rest_pos("Jaw").y - (0.25 if angry else maxf(0.0, sin(_anim_t * 2.5)) * 0.08)
	var el := rig("EyeLight") as OmniLight3D
	if el:
		el.light_energy = (6.0 if angry else 3.0) + _flash * 10.0
	for side in ["Bogie" + "L", "Bogie" + "R"]:
		var b := rig(side)
		if b:
			b.rotation.x = 0.0

# ---- Flying Gondolas

func _launch_gondola() -> void:
	var g: Node3D = null
	for k in range(_gondolas.size()):
		var cand := _gondolas[(k + _launched * 3) % _gondolas.size()]
		var cab: Node3D = cand.get_node_or_null("Cab")
		if cab and cab.visible:
			g = cand
			break
	if g == null:
		return
	var cab: Node3D = g.get_node("Cab")
	var clone: Node3D = cab.duplicate()
	cab.visible = false
	get_parent().add_child(clone)
	clone.global_transform = cab.global_transform
	var p := player_local()
	var target := Vector3(p.x, 0, p.z)
	var from := clone.position
	warn_circle(target, 1.6, GONDOLA_FLIGHT)
	var dir := Vector3(target.x - from.x, 0, target.z - from.z)
	warn_rect(Vector3(from.x, 0, from.z), dir.normalized(), 0.6, dir.length(), GONDOLA_FLIGHT)
	_flying.append({"node": clone, "cab": cab, "from": from, "target": target, "t": 0.0, "done": false})
	SoundManager.play_molotov_throw(director)

func _update_flying(delta: float) -> void:
	for f in _flying.duplicate():
		var n = f["node"]
		if not is_instance_valid(n):
			_flying.erase(f)
			continue
		f["t"] += delta
		var k := clampf(f["t"] / GONDOLA_FLIGHT, 0.0, 1.0)
		var from: Vector3 = f["from"]
		var tgt: Vector3 = f["target"]
		var flat := from.lerp(tgt, k)
		n.position = Vector3(flat.x, lerpf(from.y, 1.4, k * k) + sin(k * PI) * 2.0, flat.z)
		n.rotation.z += delta * 9.0
		if k >= 1.0 and not f["done"]:
			f["done"] = true
			if _alive and in_circle(player_local(), tgt, 1.6):
				hurt_player(4)
			shock_ring(tgt, Color(1.0, 0.8, 0.3, 0.8), 3.0, 0.4)
			debris(tgt, Color(1.0, 0.8, 0.2), 10, 6.0)
			debris(tgt, Color(0.9, 0.2, 0.2), 6, 5.0)
			director.shake(0.25)
			SoundManager.play_landing_impact(director)
			# the smashed cab vanishes; a new one grows back on the wheel
			var tw: Tween = n.create_tween()
			tw.tween_property(n, "scale", Vector3(1.4, 0.05, 1.4), 0.25)
			tw.tween_callback(n.queue_free)
			var cab: Node3D = f["cab"]
			if is_instance_valid(cab) and _alive:
				cab.scale = Vector3.ONE * 0.05
				cab.visible = true
				var tw2: Tween = cab.create_tween()
				tw2.tween_interval(0.6)
				tw2.tween_property(cab, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_flying.erase(f)

func _on_hit() -> void:
	_flash = 0.15

func _on_death() -> void:
	_state = "dead"
	_spin = 9.0
	if director.has_method("_confetti_burst"):
		director.light_frenzy = 4.0
	SoundManager.play_boss_roar(director)
	# spins out of control, sheds its gondolas, the face goes dark and the whole wheel topples
	for g in _gondolas:
		var cab: Node3D = g.get_node_or_null("Cab") if g else null
		if cab and cab.visible:
			var clone: Node3D = cab.duplicate()
			cab.visible = false
			get_parent().add_child(clone)
			clone.global_transform = cab.global_transform
			var tw: Tween = clone.create_tween().set_parallel(true)
			tw.tween_property(clone, "position:y", 0.6, randf_range(0.5, 0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(clone, "rotation", Vector3(randf_range(-1, 1), randf(), randf_range(-1.5, 1.5)), 0.8)
	var tw2: Tween = create_tween()
	tw2.tween_interval(1.0)
	tw2.tween_callback(_explode.bind(Vector3(-2.0, 5.0, 0)))
	tw2.tween_interval(0.35)
	tw2.tween_callback(_explode.bind(Vector3(2.5, 7.0, 0)))
	tw2.tween_interval(0.35)
	tw2.tween_callback(_explode.bind(Vector3(0, 6.2, 1.0)))
	var el := rig("EyeLight")
	if el:
		tw2.parallel().tween_property(el, "light_energy", 0.0, 0.8)
	tw2.tween_property(_model, "rotation:x", deg_to_rad(-82.0), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.parallel().tween_property(self, "_spin", 0.0, 1.4)
	tw2.tween_callback(_explode.bind(Vector3(0, 0.5, -6.0)))
	tw2.tween_property(_model, "position:y", -1.5, 1.5)

func _explode(local_off: Vector3) -> void:
	var at := position + local_off
	for c in [Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.5, 1), Color(1, 0.4, 0.8)]:
		debris(at, c, 14, 9.0)
	shock_ring(Vector3(at.x, 0, at.z), Color(1.0, 0.8, 0.3, 0.8), 6.0, 0.6)
	director.shake(0.6)
	SoundManager.play_molotov_burst(director)
	if director.has_method("_confetti_burst"):
		director._confetti_burst(global_position + local_off, 50)
