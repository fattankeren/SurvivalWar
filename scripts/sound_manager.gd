class_name SoundManager
extends Object

## Audio manager with imported SFX assets and procedural sound fallbacks
const SFX_ATTACK = preload("res://assetMantep/sound/attack.wav")
const SFX_HIT = preload("res://assetMantep/sound/hit.wav")
const SFX_HEARTBEAT = preload("res://assetMantep/sound/heartbeat.wav")
const SFX_THUNDER_KING = preload("res://assetMantep/sound/thunderKing.mp3")

static func create_heartbeat_player(node: Node) -> AudioStreamPlayer:
	if not node or not node.is_inside_tree() or not SFX_HEARTBEAT:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = SFX_HEARTBEAT
	player.volume_db = -1.0
	node.add_child(player)
	return player

static func play_attack(node: Node) -> AudioStreamPlayer:
	return _play_stream(node, SFX_ATTACK, -2.0)

static func play_drill(node: Node) -> AudioStreamPlayer:
	_create_and_play(node, 320.0, 0.36, "drill", 0.0)
	return play_attack(node)

static func play_hit(node: Node) -> AudioStreamPlayer:
	return _play_stream(node, SFX_HIT, 0.0)

static func play_sword_slash(node: Node) -> AudioStreamPlayer:
	return play_attack(node)

static func play_zombie_hit(node: Node) -> AudioStreamPlayer:
	return play_hit(node)

static func play_car_engine(node: Node) -> AudioStreamPlayer:
	return _create_and_play(node, 85.0, 1.2, "car_engine", -3.0)

static func play_car_crash(node: Node) -> AudioStreamPlayer:
	return _create_and_play(node, 70.0, 0.45, "car_crash", 2.0)

static func _play_stream(node: Node, stream: AudioStream, vol_db: float = 0.0, from_pos: float = 0.0) -> AudioStreamPlayer:
	if not node or not node.is_inside_tree() or not stream:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = vol_db
	node.get_tree().root.add_child(player)
	player.play(from_pos)
	player.finished.connect(player.queue_free)
	return player

static func play_shotgun(node: Node) -> AudioStreamPlayer:
	return _create_and_play(node, 70.0, 0.42, "shotgun", 1.0)

static func play_shotgun_pump(node: Node) -> void:
	_create_and_play(node, 900.0, 0.16, "pump", -6.0)

static func play_shield_up(node: Node) -> void:
	_create_and_play(node, 440.0, 0.5, "shield_up", -3.0)

static func play_shield_block(node: Node) -> void:
	_create_and_play(node, 1100.0, 0.3, "shield_block", -2.0)

static func play_silenced_pistol(node: Node) -> void:
	_create_and_play(node, 180.0, 0.16, "silenced", -1.0)

static func play_stealth_on(node: Node) -> void:
	_create_and_play(node, 620.0, 0.55, "stealth_on", -3.0)

static func play_stealth_off(node: Node) -> void:
	_create_and_play(node, 300.0, 0.35, "stealth_off", -5.0)

static func play_molotov_throw(node: Node) -> void:
	_create_and_play(node, 260.0, 0.3, "throw_whoosh", -4.0)

static func play_molotov_burst(node: Node) -> void:
	_create_and_play(node, 2600.0, 0.7, "glass_fire", 0.0)

static func play_fire_burn(node: Node) -> void:
	_create_and_play(node, 140.0, 0.35, "burn", -4.0)

static func play_beam_alarm(node: Node) -> void:
	_create_and_play(node, 880.0, 0.6, "alarm", -4.0)

static func play_beam_impact(node: Node) -> void:
	_create_and_play(node, 60.0, 0.6, "beam_crash", 3.0)

static func play_boss_roar(node: Node) -> void:
	_create_and_play(node, 55.0, 1.3, "roar", 2.0)

static func play_boss_incoming(node: Node) -> void:
	_create_and_play(node, 196.0, 1.6, "horn", 0.0)

static func play_croc_snap(node: Node) -> void:
	_create_and_play(node, 900.0, 0.25, "snap", 2.0)

static func play_roll_rumble(node: Node) -> void:
	_create_and_play(node, 42.0, 1.4, "rumble", 2.0)

static func play_splash(node: Node) -> void:
	_create_and_play(node, 300.0, 0.6, "splash", 0.0)

static func play_zap(node: Node, vol_db: float = -8.0) -> void:
	_create_and_play(node, 120.0, 0.28, "zap", vol_db)

static func play_studio_chime(node: Node) -> void:
	_create_and_play(node, 659.25, 0.9, "marimba", -6.0)

static func play_studio_blink(node: Node) -> void:
	_create_and_play(node, 1318.5, 0.08, "pop", -16.0)

static func play_logo_slam(node: Node) -> void:
	_create_and_play(node, 48.0, 1.6, "logo_slam", 2.0)

static func play_logo_stamp(node: Node) -> void:
	_create_and_play(node, 90.0, 0.45, "impact_land", -2.0)

static func play_laser(node: Node) -> void:
	_create_and_play(node, 1200.0, 0.42, "laser", -2.0)

static func play_thunder(node: Node) -> AudioStreamPlayer:
	if SFX_THUNDER_KING:
		# thunderKing.mp3 has ~0.971s of silent lead-in; seek directly to 0.971s so thunder hits at exact 0ms instant!
		return _play_stream(node, SFX_THUNDER_KING, 2.0, 0.971)
	if ResourceLoader.exists("res://assetMantep/sound/lightning.wav"):
		var stream = load("res://assetMantep/sound/lightning.wav")
		if stream is AudioStream:
			return _play_stream(node, stream, 2.5)
	_create_and_play(node, 135.0, 0.75, "thunder", 2.5)
	return null

static func play_lightning(node: Node) -> AudioStreamPlayer:
	return play_thunder(node)

static func play_lightning_charge(node: Node) -> void:
	_create_and_play(node, 220.0, 0.45, "lightning_charge", -3.0)

static func play_landing_impact(node: Node) -> void:
	_create_and_play(node, 95.0, 0.35, "impact_land", -1.0)

static func play_heal(node: Node) -> void:
	_create_and_play(node, 587.33, 0.38, "heal", -2.0)

static func play_skill_ready(node: Node) -> void:
	_create_and_play(node, 880.0, 0.22, "fanfare", -6.0)

static func play_click(node: Node) -> void:
	_create_and_play(node, 750.0, 0.06, "click", -8.0)

static func play_play_press(node: Node) -> void:
	_create_and_play(node, 440.0, 0.22, "fanfare", -5.0)

static func play_pop(node: Node) -> void:
	_create_and_play(node, 520.0, 0.09, "pop", -7.0)

static func play_tab(node: Node) -> void:
	_create_and_play(node, 880.0, 0.04, "click", -10.0)

static func play_victory(node: Node) -> void:
	_create_and_play(node, 523.25, 0.45, "victory", -4.0)

static func play_zombie_growl(node: Node) -> void:
	_create_and_play(node, 110.0, 0.28, "growl", -5.0)

static func play_player_hurt(node: Node) -> void:
	_create_and_play(node, 130.0, 0.22, "hurt", -3.0)

static func play_game_over(node: Node) -> void:
	_create_and_play(node, 110.0, 0.70, "game_over", -2.0)

static func _create_and_play(node: Node, base_freq: float, duration: float, sound_type: String, vol_db: float) -> AudioStreamPlayer:
	if not node or not node.is_inside_tree():
		return null
	var sample_hz: int = 22050
	var sample_count: int = int(sample_hz * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	
	for i in range(sample_count):
		var t: float = float(i) / float(sample_hz)
		var progress: float = float(i) / float(sample_count)
		var envelope: float = pow(1.0 - progress, 2.0)
		var sample_val: float = 0.0
		
		match sound_type:
			"click":
				var f: float = base_freq * (1.2 - progress * 0.4)
				sample_val = sin(t * f * TAU) * envelope
			"pop":
				var f: float = base_freq * (0.8 + progress * 0.9)
				sample_val = sin(t * f * TAU) * envelope
			"fanfare":
				var f1: float = base_freq * (1.0 + progress * 0.5)
				var f2: float = base_freq * 1.5
				sample_val = (sin(t * f1 * TAU) * 0.6 + sin(t * f2 * TAU) * 0.4) * envelope
			"victory":
				var f_root: float = base_freq * (1.0 + progress * 0.2)
				var chord: float = sin(t * f_root * TAU) * 0.45 + sin(t * f_root * 1.2599 * TAU) * 0.35 + sin(t * f_root * 1.4983 * TAU) * 0.3
				sample_val = chord * envelope
			"heal":
				# Radiant restorative medical chime: rising major arpeggio + crystal shimmer
				var f_root: float = base_freq * (1.0 + progress * 0.7)
				var shimmer: float = sin(t * 1760.0 * TAU) * 0.16 + sin(t * 2640.0 * TAU) * 0.10
				var arpeggio: float = 0.0
				if progress < 0.33:
					arpeggio = sin(t * base_freq * TAU) * 0.65
				elif progress < 0.66:
					arpeggio = sin(t * base_freq * 1.2599 * TAU) * 0.65
				else:
					arpeggio = sin(t * base_freq * 1.4983 * TAU) * 0.75
				var harmonic: float = sin(t * f_root * 2.0 * TAU) * 0.25
				sample_val = (arpeggio + harmonic + shimmer) * envelope
			"laser":
				# Ionized dual eye-beam discharge: high-frequency sweep + plasma hum + punchy impact
				var sweep: float = pow(1.0 - progress, 2.5)
				var f_carrier: float = 2400.0 * sweep + 180.0
				var f_mod: float = 120.0 * (1.0 + progress * 2.0)
				var mod_sig: float = sin(t * f_mod * TAU) * 0.4
				var buzz: float = sin(t * 360.0 * TAU) * 0.25 + sin(t * 720.0 * TAU) * 0.15
				var sub_impact: float = sin(t * 85.0 * TAU) * pow(1.0 - progress, 1.2) * 0.5
				sample_val = (sin(t * (f_carrier + mod_sig * 400.0) * TAU) * 0.65 + buzz + sub_impact) * envelope
			"thunder":
				# Theatrical lightning thunderclap: explosive electrical whip crack + descending plasma dive + punchy mid-bass + electric sizzle
				var crack: float = 0.0
				if progress < 0.09:
					var c_env: float = pow(1.0 - (progress / 0.09), 1.5)
					var zap1: float = sin(t * 3200.0 * TAU) * 0.45
					var zap2: float = sin(t * 1720.0 * TAU) * 0.50
					var zap3: float = sin(t * 780.0 * TAU) * 0.55
					var noise_arc: float = sin(t * 7400.0) * sin(t * 14800.0) * 0.60
					crack = (zap1 + zap2 + zap3 + noise_arc) * c_env * 0.95
					
				# Descending plasma dive (zap-BOOM)
				var f_plasma: float = 150.0 + 2200.0 * pow(1.0 - clampf(progress / 0.38, 0.0, 1.0), 3.5)
				var plasma: float = sin(t * f_plasma * TAU) * pow(1.0 - progress, 1.8) * 0.75
				
				# Seismic mid-bass punch (165Hz down to 80Hz - audible on all speakers)
				var f_bass: float = 165.0 - progress * 85.0
				var b_env: float = clampf(progress / 0.015, 0.0, 1.0) * pow(1.0 - progress, 2.0)
				var bass: float = sin(t * f_bass * TAU) * b_env * 0.85
				var sub_bass: float = sin(t * (f_bass * 0.5) * TAU) * b_env * 0.45
				
				# Sizzling electric arc discharge + rolling thunder rumble
				var arc_mod: float = sin(t * 260.0 * TAU) * 0.5 + 0.5
				var sizzle: float = sin(t * 4200.0 * TAU) * arc_mod * 0.35 * pow(1.0 - progress, 1.4)
				var rumble: float = sin(t * 90.0 * TAU + sin(t * 25.0) * 2.5) * 0.40 * pow(1.0 - progress, 1.6)
				
				sample_val = (crack + plasma + bass + sub_bass + sizzle + rumble) * 0.95
			"lightning_charge":
				# Rising high-voltage magnetic charge / electric ascending hum
				var f_rise: float = 180.0 + pow(progress, 1.8) * 960.0
				var hum: float = sin(t * f_rise * TAU) * 0.6 + sin(t * f_rise * 2.0 * TAU) * 0.3
				var buzz_charge: float = sin(t * 360.0 * TAU) * 0.2 * (1.0 - progress)
				var env_charge: float = clampf(progress / 0.2, 0.0, 1.0) * (1.0 - progress * 0.3)
				sample_val = (hum + buzz_charge) * env_charge
			"impact_land":
				# Heavy ground thud with shockwave bass displacement
				var f_thud: float = 100.0 * (1.0 - progress * 0.7)
				var sub_land: float = sin(t * 52.0 * TAU) * pow(1.0 - progress, 1.8) * 0.75
				var grit: float = sin(t * 920.0) * sin(t * 160.0) * 0.25 * pow(1.0 - progress, 2.5)
				sample_val = (sin(t * f_thud * TAU) * 0.65 + sub_land + grit) * envelope
			"slash":
				# Heavy war-axe whoosh: deep resonant bass displacement + razor metallic air slice
				var bass_f: float = 120.0 * (1.2 - progress * 0.8)
				var treble_f: float = base_freq * (3.6 - progress * 2.8)
				var whoosh_noise: float = sin(t * 2240.0) * 0.35 + sin(t * 3680.0) * 0.25 + sin(t * 880.0) * 0.2
				var attack_env: float = clampf(progress / 0.15, 0.0, 1.0) * pow(1.0 - progress, 1.6)
				sample_val = (sin(t * bass_f * TAU) * 0.65 + sin(t * treble_f * TAU) * 0.45 + whoosh_noise * 0.35) * attack_env
			"drill":
				# High-torque industrial power drill: motor whir + rapid mechanical gear teeth + impact hammer
				var motor_rpm: float = 280.0 + sin(t * 70.0) * 35.0
				var motor_whir: float = sin(t * motor_rpm * TAU) * 0.5 + sin(t * motor_rpm * 2.0 * TAU) * 0.3
				var gear_buzz: float = (sin(t * 1250.0) * 0.25 + sin(t * 2600.0) * 0.18) * envelope
				var hammer_val: float = 0.25 if sin(t * 95.0 * TAU) > 0.25 else -0.15
				var impact_hammer: float = hammer_val * pow(1.0 - progress, 1.2)
				sample_val = (motor_whir + gear_buzz + impact_hammer) * envelope
			"car_engine":
				# Heavy throbbing V8 engine pulse + low-end exhaust rumble
				var rpm: float = 75.0 + sin(t * 18.0) * 14.0
				var pulse: float = sin(t * rpm * TAU) * 0.45 + sin(t * rpm * 2.0 * TAU) * 0.35 + sin(t * rpm * 4.0 * TAU) * 0.2
				var exhaust_rumble: float = (sin(t * 42.0 * TAU) * 0.5 + sin(t * 88.0 * TAU) * 0.35)
				sample_val = (pulse * 0.65 + exhaust_rumble * 0.35) * envelope
			"car_crash":
				# Heavy metallic collision + crunching destruction
				var crunch_noise: float = (sin(t * 4320.0) + sin(t * 1230.0) + sin(t * 6800.0)) * 0.35
				var sub_thud: float = sin(t * 65.0 * (1.0 - progress * 0.7) * TAU) * 0.7
				var metal_clatter: float = sin(t * 880.0 * TAU) * pow(1.0 - progress, 2.0) * 0.35
				sample_val = (sub_thud + crunch_noise + metal_clatter) * envelope
			"shotgun":
				# Explosive blast: white-noise crack + deep descending boom + short room tail
				var crack_env: float = pow(1.0 - clampf(progress / 0.25, 0.0, 1.0), 3.0)
				var noise: float = randf_range(-1.0, 1.0) * crack_env * 0.9
				var boom_f: float = base_freq * (1.6 - progress * 0.9)
				var boom: float = sin(t * boom_f * TAU) * pow(1.0 - progress, 2.2) * 0.95
				var tail: float = randf_range(-1.0, 1.0) * pow(1.0 - progress, 4.0) * 0.25
				sample_val = noise + boom + tail
			"pump":
				# Two quick mechanical clacks (rack back, rack forward)
				var clack: float = 0.0
				if progress < 0.2 or (progress > 0.55 and progress < 0.75):
					clack = randf_range(-1.0, 1.0) * 0.5 + sin(t * base_freq * TAU) * 0.4
				sample_val = clack * (1.0 - progress * 0.5)
			"roar":
				# Monster roar: growling low saw with slow vibrato + breath noise, swelling then dying away
				var swell: float = sin(clampf(progress * 1.3, 0.0, 1.0) * PI)
				var f_r: float = base_freq * (1.0 + sin(t * 9.0) * 0.08) * (1.15 - progress * 0.3)
				var saw: float = fmod(t * f_r, 1.0) * 2.0 - 1.0
				var breath: float = randf_range(-1.0, 1.0) * 0.35
				sample_val = (saw * 0.6 + sin(t * f_r * 0.5 * TAU) * 0.4 + breath) * swell * 0.9
			"horn":
				# Ominous two-blast warning horn
				var blast: float = 1.0 if (progress < 0.42 or progress > 0.55) else 0.0
				var hf: float = base_freq if progress < 0.5 else base_freq * 0.94
				var tone: float = sin(t * hf * TAU) * 0.5 + sin(t * hf * 2.0 * TAU) * 0.25 + sin(t * hf * 3.0 * TAU) * 0.12
				sample_val = tone * blast * minf(1.0, (1.0 - progress) * 3.0)
			"snap":
				# Jaws slamming shut: sharp click + bony crunch
				var click: float = randf_range(-1.0, 1.0) * pow(1.0 - progress, 6.0)
				var crunch: float = sin(t * 140.0 * TAU) * pow(1.0 - progress, 3.0) * 0.8
				sample_val = click + crunch
			"rumble":
				var rum: float = randf_range(-1.0, 1.0) * 0.4 + sin(t * base_freq * TAU) * 0.6
				sample_val = rum * sin(progress * PI)
			"splash":
				var sp_env: float = pow(1.0 - progress, 2.0)
				var hiss: float = randf_range(-1.0, 1.0) * 0.7 * sp_env
				var plop: float = sin(t * base_freq * (1.0 - progress * 0.6) * TAU) * 0.4 * pow(1.0 - progress, 4.0)
				sample_val = hiss + plop
			"zap":
				# Electrical arcing: 120 Hz mains buzz gated by random crackle bursts
				var buzz: float = sin(t * base_freq * TAU) * 0.35 + sin(t * base_freq * 3.0 * TAU) * 0.2
				var crackle: float = randf_range(-1.0, 1.0) * (0.9 if randf() < 0.35 else 0.15)
				var gate: float = 1.0 if sin(t * 57.0) > -0.3 else 0.25
				sample_val = (buzz + crackle) * gate * envelope
			"marimba":
				# Two soft wooden mallet notes (E5 then A5) with a quick decay each: friendly studio sting
				var second: bool = progress > 0.28
				var local_t: float = t - (0.28 * duration if second else 0.0)
				var f_note: float = base_freq * (1.3348 if second else 1.0)
				var mallet_env: float = exp(-local_t * 9.0) * (1.0 if second else 0.85)
				var tone: float = sin(local_t * f_note * TAU) * 0.6 + sin(local_t * f_note * 4.0 * TAU) * 0.12 * exp(-local_t * 30.0)
				sample_val = tone * mallet_env
			"logo_slam":
				# Cinematic hit: noise transient + sub drop + long dark rumble tail
				var hit_env: float = pow(1.0 - clampf(progress / 0.05, 0.0, 1.0), 2.0)
				var transient: float = randf_range(-1.0, 1.0) * hit_env * 0.9
				var sub_f: float = base_freq * (1.6 - progress * 0.8)
				var sub: float = sin(t * sub_f * TAU) * exp(-t * 2.2) * 1.0
				var rumble: float = randf_range(-1.0, 1.0) * 0.18 * exp(-t * 1.6) * (0.6 + 0.4 * sin(t * 31.0))
				var metal: float = sin(t * 311.0 * TAU) * 0.12 * exp(-t * 5.0)
				sample_val = transient + sub + rumble + metal
			"alarm":
				# Two-tone construction warning beeps (high / low, three times)
				var beep_idx: int = int(progress * 6.0)
				var gate: float = 1.0 if fmod(progress * 6.0, 1.0) < 0.7 else 0.0
				var f_beep: float = base_freq if beep_idx % 2 == 0 else base_freq * 0.75
				sample_val = (sin(t * f_beep * TAU) * 0.5 + sin(t * f_beep * 2.0 * TAU) * 0.15) * gate
			"beam_crash":
				# Heavy steel slam: deep thud + clanging metal ring + gritty debris noise
				var thud: float = sin(t * base_freq * (1.0 - progress * 0.5) * TAU) * pow(1.0 - progress, 2.0) * 0.9
				var clang: float = (sin(t * 523.0 * TAU) * 0.3 + sin(t * 1390.0 * TAU) * 0.2) * pow(1.0 - progress, 3.0)
				var grit: float = randf_range(-1.0, 1.0) * pow(1.0 - progress, 4.0) * 0.45
				sample_val = thud + clang + grit
			"throw_whoosh":
				# Airy swoosh that rises then falls as the bottle leaves the hand
				var swell: float = sin(progress * PI)
				var air: float = randf_range(-1.0, 1.0) * 0.35 * swell
				var tone: float = sin(t * base_freq * (1.0 + progress * 0.6) * TAU) * 0.25 * swell
				sample_val = air + tone
			"glass_fire":
				# Glass shatter (bright metallic ticks) followed by a roaring fire whoosh
				var shatter: float = 0.0
				if progress < 0.25:
					var s_env: float = pow(1.0 - progress / 0.25, 2.0)
					shatter = (sin(t * base_freq * TAU) * 0.3 + sin(t * base_freq * 1.73 * TAU) * 0.25 + randf_range(-1.0, 1.0) * 0.45) * s_env
				var roar_env: float = clampf(progress / 0.12, 0.0, 1.0) * pow(1.0 - progress, 1.3)
				var roar: float = randf_range(-1.0, 1.0) * 0.5 * roar_env + sin(t * 70.0 * TAU) * 0.45 * roar_env
				sample_val = shatter + roar
			"burn":
				# Short crackling sizzle when a zombie catches fire
				var crackle: float = randf_range(-1.0, 1.0) * (0.6 if randf() < 0.15 else 0.2)
				var low: float = sin(t * base_freq * TAU) * 0.3
				sample_val = (crackle + low) * envelope
			"silenced":
				# Suppressed shot: soft breathy "pfft" + muted low thump + tiny slide click
				var puff: float = randf_range(-1.0, 1.0) * pow(1.0 - progress, 4.0) * 0.55
				var thump: float = sin(t * base_freq * (1.0 - progress * 0.5) * TAU) * pow(1.0 - progress, 3.0) * 0.6
				var click: float = sin(t * 3200.0 * TAU) * 0.25 if progress > 0.55 and progress < 0.62 else 0.0
				sample_val = puff + thump + click
			"stealth_on":
				# Descending airy shimmer as the agent fades out
				var f_down: float = base_freq * (1.3 - progress * 0.8)
				var air: float = randf_range(-1.0, 1.0) * 0.18 * (1.0 - progress)
				var fade_env: float = clampf(progress / 0.08, 0.0, 1.0) * pow(1.0 - progress, 1.5)
				sample_val = (sin(t * f_down * TAU) * 0.45 + sin(t * f_down * 1.5 * TAU) * 0.25 + air) * fade_env
			"stealth_off":
				# Short rising shimmer as the agent reappears
				var f_up: float = base_freq * (0.8 + progress * 1.2)
				sample_val = (sin(t * f_up * TAU) * 0.5 + sin(t * f_up * 2.0 * TAU) * 0.2) * envelope
			"shield_up":
				# Rising energized hum with a metallic shimmer as the shield deploys
				var f_rise: float = base_freq * (0.7 + progress * 0.9)
				var shimmer: float = sin(t * 2200.0 * TAU) * 0.15 * (1.0 - progress)
				var rise_env: float = clampf(progress / 0.1, 0.0, 1.0) * pow(1.0 - progress, 1.2)
				sample_val = (sin(t * f_rise * TAU) * 0.6 + sin(t * f_rise * 1.5 * TAU) * 0.3 + shimmer) * rise_env
			"shield_block":
				# Hard metallic clang with a ringing overtone
				var ring: float = sin(t * base_freq * TAU) * 0.5 + sin(t * base_freq * 2.76 * TAU) * 0.3
				var thud: float = sin(t * 120.0 * TAU) * pow(1.0 - progress, 3.0) * 0.6
				sample_val = (ring * pow(1.0 - progress, 2.5) + thud)
			"hit":
				var f: float = base_freq * (1.6 - progress * 1.1)
				sample_val = (sin(t * f * TAU) * 0.7 + sin(t * f * 0.5 * TAU) * 0.3) * envelope
			"growl":
				var f: float = base_freq * (0.8 + sin(t * 35.0) * 0.3)
				var rasp: float = sin(t * 180.0) * sin(t * 70.0)
				sample_val = (sin(t * f * TAU) * 0.5 + rasp * 0.5) * envelope
			"hurt":
				var f: float = base_freq * (2.0 - progress * 1.5)
				sample_val = (sin(t * f * TAU) * 0.7 + sin(t * 85.0) * 0.3) * envelope
			"game_over":
				var f_desc: float = base_freq * (1.25 - progress * 0.65)
				var chord: float = sin(t * f_desc * TAU) * 0.5 + sin(t * f_desc * 0.7937 * TAU) * 0.35 + sin(t * 55.0 * TAU) * 0.25
				sample_val = chord * envelope
		
		var val_16: int = int(clampf(sample_val, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, val_16)
		
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_hz
	wav.stereo = false
	wav.data = data
	
	var player := AudioStreamPlayer.new()
	player.stream = wav
	player.volume_db = vol_db
	node.get_tree().root.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)
	return player

