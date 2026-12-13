extends Node3D

const Levels = preload("res://scripts/level_manager.gd")
const Profile = preload("res://scripts/profile.gd")

@onready var player_rig: Node3D = $Player
@onready var contact_shadow: MeshInstance3D = $Player/ContactShadow
@onready var right_hand = $Player.get_node_or_null("RightHand")
@onready var anim_player: AnimationPlayer = $Player/Model.find_child("AnimationPlayer", true, false) if has_node("Player/Model") else null
@onready var score_label: Label = $UI.find_child("ScoreValue", true, false)
@onready var dist_label: Label = $UI.find_child("DistValue", true, false)
@onready var kill_notification: Control = $UI.get_node_or_null("KillNotification")
@onready var kill_multiplier_label: Label = $UI/KillNotification.find_child("MultiplierLabel", true, false) if has_node("UI/KillNotification") else null
@onready var hp_bar = $UI/TopBar.get_node_or_null("HpBar")
@onready var fade: ColorRect = $ScreenFade/Fade
@onready var pause_modal: PanelContainer = $UI/PauseModal
@onready var victory_modal: PanelContainer = $UI/VictoryModal
@onready var modal_overlay: ColorRect = $UI.get_node_or_null("ModalOverlay")
@onready var controls_cluster = $UI.get_node_or_null("ControlsCluster")
@onready var health_container: Control = $UI.get_node_or_null("HealthContainer")
@onready var hp_main_bar: Range = $UI.get_node_or_null("HealthContainer/MainBar") if $UI.get_node_or_null("HealthContainer/MainBar") else $UI.get_node_or_null("HealthContainer/Margin/VBox/BarBox/MainBar")
@onready var hp_ghost_bar: Range = $UI.get_node_or_null("HealthContainer/GhostBar") if $UI.get_node_or_null("HealthContainer/GhostBar") else $UI.get_node_or_null("HealthContainer/Margin/VBox/BarBox/GhostBar")
@onready var hp_title_label: Label = $UI.get_node_or_null("HealthContainer/Margin/VBox/Header/HpTitle")
@onready var hp_status_label: Label = $UI.get_node_or_null("HealthContainer/Margin/VBox/Header/HpStatus")
@onready var hp_value_label: Label = $UI.get_node_or_null("HealthContainer/Margin/VBox/Header/HpValue")
@onready var game_over_modal: PanelContainer = $UI.get_node_or_null("GameOverModal")
@onready var low_hp_vignette: ColorRect = $UI.get_node_or_null("LowHpVignette")
var _vignette_mat: ShaderMaterial = null
var _heartbeat_player: AudioStreamPlayer = null
var _heartbeat_env: PackedFloat32Array = PackedFloat32Array()
var _current_hb_pulse: float = 0.0
var _vignette_intensity: float = 0.0

var zombie_kills: int = 0
var _kill_tween: Tween = null

var max_hp: int = 10
var current_hp: int = 10
var _hp_fill_style: StyleBoxFlat = null
var _hp_ghost_tween: Tween = null
var _hp_main_tween: Tween = null

@onready var btn_left: TextureButton = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/DodgeGroup/LeftBox/BtnLeft")
@onready var btn_right: TextureButton = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/DodgeGroup/RightBox/BtnRight")
@onready var btn_attack: TextureButton = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/AttackBox/BtnAttack")
@onready var btn_skill: TextureButton = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/SkillBox/BtnSkill")
@onready var skill_cooldown_bar: TextureProgressBar = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/SkillBox/BtnSkill/CooldownProgress")
@onready var skill_cooldown_label: Label = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/SkillBox/BtnSkill/CooldownLabel")
@onready var lbl_skill: Label = $UI.get_node_or_null("ControlsCluster/Panel/Margin/HBox/SkillBox/LblSkill")

const SKILL_COOLDOWN: float = 10.0
const KING_SKILL_COOLDOWN: float = 40.0
const KING_FLIGHT_HEIGHT: float = 3.3
const KING_TOTAL_STRIKES: int = 5
const KING_MAX_FLIGHT_DURATION: float = 15.0

const BUILDER_SKILL_COOLDOWN: float = 40.0
const BUILDER_SKILL_DURATION: float = 15.0

var is_builder_active: bool = false
var is_builder_driving: bool = false
var builder_car_time: float = 0.0
var builder_car_node: Node3D = null
var _car_engine_player: AudioStreamPlayer = null

# SWAT: shotgun basic attack + riot shield skill
const SWAT_SHIELD_COOLDOWN: float = 30.0
const SWAT_SHIELD_DURATION: float = 6.0
const SHOTGUN_ATTACK_DURATION: float = 0.6
const SHOTGUN_RANGE: float = 7.0
# Level state (see level_manager.gd for the per-level values)
var zombie_speed_mult: float = 1.0
# Level 3 (wilderness): boss arenas + tougher, bigger zombies
var arena_mode: bool = false          # world stops scrolling; the player moves freely (see level3_director.gd)
var boat_mode: bool = false           # Level 3 phase 3: the player rides a boat (idle on deck unless moving)
var enemy_x_limit: float = 2.1        # how far zombies may stray from the centre line (swimmers hug the boat)
var enemy_contact_damage: int = 1     # HP lost per regular enemy hit (Level 4 grand carnival robots hit for 2)
var free_roam: bool = false           # boss arenas: move in every direction, face the way you go, camera follows behind
var arena_face_yaw: float = 0.0       # where the player faces in free roam (rig yaw; 0 = looking down -Z)

# Attack direction: straight down the road while running, the facing direction in a boss arena
func _aim_forward() -> Vector3:
	if free_roam:
		return Vector3(-sin(current_steer_yaw), 0.0, -cos(current_steer_yaw))
	return Vector3(0.0, 0.0, -1.0)
var arena_moving: bool = false        # set by the director: player is walking (run anim) or standing (idle)
var enemies_suspended: bool = false   # regular zombies paused and parked during boss fights
var boss_target: Node3D = null        # active boss (scripts/level3/boss_base.gd)
var _attack_hit_boss: bool = false    # one boss hit per swing / shot
var zombie_base_scale: float = 1.0
var zombie_reach: float = 1.0         # bigger zombies hit from further away
var enemy_max_hp: int = 1             # >1: zombies flinch (HitReact) before dying
var game_clock: float = 0.0           # seconds of unpaused play
var obstacle_recycle_min: float = 50.0
var obstacle_recycle_max: float = 75.0
var obstacle_gap_min: float = 0.0 # >0: respawn obstacles in evenly spaced rows (see _place_obstacle_ahead)
var obstacle_gap_max: float = 0.0
var zombie_hard_hats: bool = false
# Level 2 hazard: steel beams dropped by the tower cranes
const BEAM_WARNING_TIME: float = 1.4
const BEAM_FALL_TIME: float = 0.32
const BEAM_DAMAGE: int = 2
const BEAM_HALF_LENGTH: float = 0.85
const BEAM_HALF_DEPTH: float = 0.22
var falling_beams_enabled: bool = false
var beam_timer: float = 4.0
var beam_hazards: Array[Dictionary] = [] # {node, marker, time, state: "warn" | "fall" | "down"}

# Punk: fast katana + combo bonus for chained kills (skill stays the eye laser)
const KATANA_SPEED: float = 1.35 # swing speed multiplier vs the axe
const COMBO_WINDOW: float = 2.0 # seconds between kills to keep a combo alive
const COMBO_BONUS_STEP: int = 50 # extra score per combo step (2nd kill +50, 3rd +100, ...)
const COMBO_BONUS_MAX: int = 200
var melee_speed: float = 1.0
var is_punk_active: bool = false
var combo_count: int = 0
var combo_timer: float = 0.0
var _combo_label: Label = null

# Adventurer: axe basic attack + molotov skill (fire zone on a lane) + medkit passive
const MOLOTOV_COOLDOWN: float = 25.0
const MOLOTOV_FIRE_DURATION: float = 5.0
const MOLOTOV_THROW_DISTANCE: float = 8.0
const MOLOTOV_FLIGHT_TIME: float = 0.55
const FIRE_ZONE_HALF_WIDTH: float = 0.6
const FIRE_ZONE_HALF_LENGTH: float = 1.6
const ADVENTURER_MEDKIT_BONUS: int = 1
var is_adventurer_active: bool = false
var active_fire_zones: Array[Dictionary] = [] # {node: Node3D, time: float}

# Secret Agent: silenced pistol basic attack + stealth mode skill
const AGENT_STEALTH_COOLDOWN: float = 25.0
const AGENT_STEALTH_DURATION: float = 6.0
const PISTOL_ATTACK_DURATION: float = 0.32
const PISTOL_RANGE: float = 14.0
var is_agent_active: bool = false
var is_stealth_active: bool = false
var stealth_time: float = 0.0
var _stealth_overlay: StandardMaterial3D = null
var is_swat_active: bool = false
var is_using_shotgun: bool = false
var is_using_pistol: bool = false
var is_using_gun: bool = false # shotgun or pistol: aim-locked firearm
var is_shield_active: bool = false
var shield_time: float = 0.0
var shield_node: Node3D = null

var is_king_active: bool = false
var is_king_flying: bool = false
var king_flight_time: float = 0.0
var king_lightning_charges: int = 0
var king_strike_cooldown: float = 0.0
var _king_cast_pitch: float = 0.0
var king_aura_node: Node3D = null
var skill_cooldown_timer: float = 0.0
const LASER_MAX_RANGE: float = 22.0

var _touch_steer_left: bool = false
var _touch_steer_right: bool = false
@onready var pause_btn: BaseButton = $UI/TopBar/PauseBtn
@onready var player_light: OmniLight3D = $Player.get_node_or_null("PlayerLight")
@onready var camera_node: Camera3D = $Camera3D

var camera_base_pos: Vector3 = Vector3.ZERO
var player_hurt_cooldown: float = 0.0
var camera_shake_time: float = 0.0
var enemy_data: Dictionary = {}

var speed: float = 4.0
var lane_x: float = 0.0
var steer_velocity: float = 0.0
var steer_speed: float = 3.2
var max_lane: float = 1.8
var score: int = 0
var bonus_score: int = 0 # Kill bonuses minus hit penalties, added on top of distance score
var distance_traveled: float = 0.0
var is_game_over: bool = false
var is_paused: bool = false
var is_victory: bool = false
var victory_anim_time: float = 0.0
# Level-tunable values (set from level_manager.gd config in _apply_level_config)
var VICTORY_SCORE: int = 3000

# Difficulty ramp: 0.0 at start -> 1.0 after DIFFICULTY_RAMP_TIME seconds of survival
var DIFFICULTY_RAMP_TIME: float = 150.0
var BASE_RUN_SPEED: float = 4.0
var MAX_RUN_SPEED: float = 5.6
var BASE_ZOMBIE_COUNT: int = 3
var MAX_ZOMBIE_COUNT: int = 9
var survival_time: float = 0.0
var difficulty: float = 0.0

# Character Weapon
var active_weapon_node: Node3D = null
var is_using_drill: bool = false

# Sword / Axe / Drill attack animation
var is_attacking: bool = false
var attack_timer: float = 0.0
const ATTACK_DURATION: float = 0.42
const DRILL_ATTACK_DURATION: float = 0.52
var _has_spawned_slash: bool = false
var _attack_hit_target: bool = false
var _current_attack_player: AudioStreamPlayer = null
var _drill_last_tick_time: float = 0.0

# Kinematic smoothing & banking
var current_steer_yaw: float = 0.0
var current_steer_roll: float = 0.0

# Modular track streaming & obstacle recycling
const TRACK_SEGMENT_LENGTH: float = 10.0
const TOTAL_TRACK_SEGMENTS: int = 10
const TOTAL_TRACK_LENGTH: float = TRACK_SEGMENT_LENGTH * TOTAL_TRACK_SEGMENTS # 100.0m
const RECYCLE_Z_BEHIND: float = 15.0 # Behind camera (Camera3D is at z = 6.0)

var track_nodes: Array[Node3D] = []
var obstacle_nodes: Array[Node3D] = []
var enemy_nodes: Array[Node3D] = []
var lane_positions: Array[float] = [-1.8, -0.9, 0.0, 0.9, 1.8]

# Medkit heal pickups
var MEDKIT_DISTANCE_INTERVAL: float = 105.0
var _next_medkit_distance: float = 105.0
var active_medkits: Array[Node3D] = []

func _input(event: InputEvent) -> void:
	if is_game_over or is_paused or is_victory:
		return
	if is_king_flying and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if pause_btn and pause_btn.is_visible_in_tree() and pause_btn.get_global_rect().has_point(event.position):
			return
		_fire_king_lightning_strike()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if is_game_over or is_paused or is_victory:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_king_flying:
			_fire_king_lightning_strike()
		else:
			_trigger_attack()
	elif event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo:
		if is_king_flying:
			_fire_king_lightning_strike()
		else:
			_trigger_attack()
	elif event is InputEventKey and event.keycode == KEY_E and event.pressed and not event.echo:
		_trigger_skill()
	elif event is InputEventKey and event.keycode == KEY_X and event.pressed and not event.echo:
		if OS.is_debug_build():
			_trigger_kill_notification()
	elif event is InputEventKey and event.keycode == KEY_H and event.pressed and not event.echo:
		if OS.is_debug_build():
			current_hp = 2
			_update_health_bar(true)

func _ready() -> void:
	# Must run first: swaps the environment/obstacles and sets the tunables used below
	_apply_level_config()
	fade.modulate.a = 1.0
	if modal_overlay:
		modal_overlay.visible = false
	pause_modal.visible = false
	if victory_modal:
		victory_modal.visible = false
	if game_over_modal:
		game_over_modal.visible = false
	if kill_notification:
		kill_notification.visible = false
		kill_notification.modulate.a = 0.0
		
	current_hp = max_hp
	_update_health_bar(false)
	_next_medkit_distance = MEDKIT_DISTANCE_INTERVAL
	active_medkits.clear()
	
	if low_hp_vignette and low_hp_vignette.material is ShaderMaterial:
		_vignette_mat = low_hp_vignette.material
		_vignette_mat.set_shader_parameter("vignette_intensity", 0.0)
		_vignette_mat.set_shader_parameter("pulse", 0.0)
	_init_heartbeat_envelope()
		
	# Hook up bottom-right touch/HUD control buttons
	if btn_left:
		btn_left.button_down.connect(func(): _touch_steer_left = true)
		btn_left.button_up.connect(func(): _touch_steer_left = false)
	if btn_right:
		btn_right.button_down.connect(func(): _touch_steer_right = true)
		btn_right.button_up.connect(func(): _touch_steer_right = false)
	if btn_attack:
		btn_attack.pressed.connect(func():
			if is_king_flying:
				_fire_king_lightning_strike()
			else:
				_trigger_attack()
		)
	if btn_skill:
		btn_skill.pressed.connect(func(): _trigger_skill())
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 0.0, 0.4)

	# Assemble customized player character
	CharacterManager.init()
	if has_node("Player/Model"):
		CharacterManager.assemble_character_rig($Player/Model)
	anim_player = $Player/Model.find_child("AnimationPlayer", true, false) if has_node("Player/Model") else null
	
	is_builder_active = (CharacterManager.get_active_preset() == "Worker" or CharacterManager.get_active_parts().get("head") == "Worker" or CharacterManager.get_active_parts().get("body") == "Worker")
	is_king_active = (CharacterManager.get_active_preset() == "King" or CharacterManager.get_active_parts().get("head") == "King")
	is_swat_active = (CharacterManager.get_active_weapon() == "shotgun")
	is_agent_active = (CharacterManager.get_active_weapon() == "pistol")
	is_punk_active = (CharacterManager.get_active_weapon() == "katana")
	is_adventurer_active = (CharacterManager.get_active_preset() == "Adventurer" or CharacterManager.get_active_parts().get("head") == "Adventurer")
	if is_builder_active and lbl_skill:
		lbl_skill.text = "MOBIL [E]"
		lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.78, 0.2, 1.0))
	elif is_swat_active and lbl_skill:
		lbl_skill.text = "PERISAI [E]"
		lbl_skill.add_theme_color_override("font_color", Color(0.45, 0.78, 1.0, 1.0))
	elif is_agent_active and lbl_skill:
		lbl_skill.text = "SILUMAN [E]"
		lbl_skill.add_theme_color_override("font_color", Color(0.4, 0.92, 0.65, 1.0))
	elif is_adventurer_active and lbl_skill:
		lbl_skill.text = "MOLOTOV [E]"
		lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.6, 0.25, 1.0))
	elif is_king_active and lbl_skill:
		lbl_skill.text = "PETIR [E]"
		lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25, 1.0))

	# Ensure RightHand BoneAttachment connects to Skeleton
	if right_hand is BoneAttachment3D:
		var skel: Skeleton3D = $Player/Model.find_child("Skeleton3D", true, false)
		if skel:
			right_hand.use_external_skeleton = true
			right_hand.set_external_skeleton(skel.get_path())
			if skel.find_bone("Wrist.R") != -1:
				right_hand.bone_name = "Wrist.R"
			elif skel.find_bone("Hand.R") != -1:
				right_hand.bone_name = "Hand.R"

	# Configure active character weapon (e.g. Builder -> Drill, Others -> Axe)
	_setup_character_weapon()

	# Start running animation and configure seamless loops on directional locomotion
	if anim_player:
		for r_anim in ["run", "CharacterArmature|Run_Shoot", "walk", "idle"]:
			if anim_player.has_animation(r_anim):
				anim_player.get_animation(r_anim).loop_mode = Animation.LOOP_LINEAR
		for d_anim in ["death", "Death", "CharacterArmature|Death"]:
			if anim_player.has_animation(d_anim):
				anim_player.get_animation(d_anim).loop_mode = Animation.LOOP_NONE
		if anim_player.has_animation("run"):
			anim_player.play(_run_anim_name())
			anim_player.speed_scale = 1.02
		_setup_axe_slash_animation()

	# Collect track segments (Street1..10 and Roadside1..10)
	var street_tiles = $StreetTiles
	var obs_parent = $StreetTiles/Obstacles
	var en_parent = $StreetTiles/Enemies
	
	for child in street_tiles.get_children():
		if child != obs_parent and child != en_parent and child is Node3D and not track_nodes.has(child):
			track_nodes.append(child)
			
	for obs in obs_parent.get_children():
		if obs is Node3D and not obstacle_nodes.has(obs):
			obstacle_nodes.append(obs)
			
	if camera_node and not free_roam:
		camera_base_pos = camera_node.position

	for en in en_parent.get_children():
		if en is Node3D:
			enemy_nodes.append(en)
			_setup_enemy(en)

func _on_death_animation_finished(anim_name: StringName) -> void:
	if anim_name in ["death", "Death", "CharacterArmature|Death"]:
		if anim_player:
			anim_player.pause()

func _process(delta: float) -> void:
	if is_game_over or is_paused:
		_touch_steer_left = false
		_touch_steer_right = false
		return
		
	game_clock += delta # game time (pauses with the game) for hit cooldowns
	_tick_profile(delta)
	if player_hurt_cooldown > 0.0:
		player_hurt_cooldown -= delta
		
	if camera_shake_time > 0.0:
		camera_shake_time -= delta
		
	# Skill cooldown timer (King: 40s, Builder: 40s, Others: 10s)
	if skill_cooldown_timer > 0.0:
		var prev_cooldown: float = skill_cooldown_timer
		skill_cooldown_timer = maxf(0.0, skill_cooldown_timer - delta)
		var max_cd: float = SKILL_COOLDOWN
		if is_builder_active:
			max_cd = BUILDER_SKILL_COOLDOWN
		elif is_swat_active:
			max_cd = SWAT_SHIELD_COOLDOWN
		elif is_agent_active:
			max_cd = AGENT_STEALTH_COOLDOWN
		elif is_adventurer_active:
			max_cd = MOLOTOV_COOLDOWN
		elif is_king_active:
			max_cd = KING_SKILL_COOLDOWN
		if skill_cooldown_bar:
			skill_cooldown_bar.visible = true
			skill_cooldown_bar.value = (skill_cooldown_timer / max_cd) * 100.0
		if skill_cooldown_label:
			skill_cooldown_label.visible = true
			skill_cooldown_label.text = "%.1fs" % skill_cooldown_timer
		if btn_skill:
			btn_skill.disabled = true
			
		# Cooldown completed! Ready to fire again!
		if prev_cooldown > 0.0 and skill_cooldown_timer <= 0.0:
			if btn_skill:
				btn_skill.disabled = false
			if skill_cooldown_bar:
				skill_cooldown_bar.visible = false
			if skill_cooldown_label:
				skill_cooldown_label.visible = false
			if lbl_skill:
				if is_builder_active:
					lbl_skill.text = "MOBIL [E]"
					lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.78, 0.2, 1.0))
				elif is_swat_active:
					lbl_skill.text = "PERISAI [E]"
					lbl_skill.add_theme_color_override("font_color", Color(0.45, 0.78, 1.0, 1.0))
				elif is_agent_active:
					lbl_skill.text = "SILUMAN [E]"
					lbl_skill.add_theme_color_override("font_color", Color(0.4, 0.92, 0.65, 1.0))
				elif is_adventurer_active:
					lbl_skill.text = "MOLOTOV [E]"
					lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.6, 0.25, 1.0))
				elif is_king_active:
					lbl_skill.text = "PETIR [E]"
					lbl_skill.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25, 1.0))
				else:
					lbl_skill.text = "LASER [E]"
					lbl_skill.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0, 1.0))
			SoundManager.play_skill_ready(self)
		
	# Critical HP heartbeat alert pulse
	if current_hp <= 2 and not is_game_over and not is_victory and health_container:
		var pulse: float = (sin(Time.get_ticks_msec() * 0.008) + 1.0) * 0.5
		health_container.modulate = Color(1.0, 1.0 - pulse * 0.25, 1.0 - pulse * 0.25)
	elif health_container and health_container.modulate != Color.WHITE:
		health_container.modulate = Color.WHITE
		
	if is_victory:
		is_attacking = false
		victory_anim_time += delta
		if anim_player and anim_player.current_animation != "wave" and anim_player.has_animation("wave"):
			anim_player.play("wave", 0.25)
			anim_player.speed_scale = 1.0
		if right_hand and not (right_hand is BoneAttachment3D):
			right_hand.position = Vector3(0.38, 0.95 + abs(sin(victory_anim_time * 6.5)) * 0.15, -0.05)
			right_hand.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(-10.0), deg_to_rad(25.0))
		# Joyful victory hops on the spot
		player_rig.position.y = 0.08 + abs(sin(victory_anim_time * 6.5)) * 0.2
		player_rig.rotation.y = sin(victory_anim_time * 3.5) * 0.25
		player_rig.rotation.x = 0.0
		player_rig.rotation.z = 0.0
		return
		
	_update_difficulty(delta)
	_process_swat_shield(delta)
	_process_agent_stealth(delta)
	_process_fire_zones(delta)
	_process_falling_beams(delta)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0
	_update_gun_hold()

	# Distance & Score increment
	var cur_speed: float = speed * 1.35 if is_builder_driving else speed
	if arena_mode:
		cur_speed = 0.0 # boss arena: the world holds still, the director moves the player
	var move_dist: float = cur_speed * delta
	distance_traveled += move_dist
	score = maxi(0, int(distance_traveled * 3.5) + bonus_score)
	
	# Spawn Medkit every 105 distance units traveled
	while distance_traveled >= _next_medkit_distance:
		_next_medkit_distance += MEDKIT_DISTANCE_INTERVAL
		_spawn_medkit()
		
	# Debug key 'M' for fast medkit testing
	if OS.is_debug_build() and Input.is_key_pressed(KEY_M) and not is_game_over:
		if active_medkits.is_empty() or abs(active_medkits[-1].position.z - (-18.0)) > 6.0:
			_spawn_medkit(-18.0)
	
	# Debug key 'V' for fast testing
	if OS.is_debug_build() and Input.is_key_pressed(KEY_V):
		score = VICTORY_SCORE
	# Debug key 'K' for fast death/game over testing
	if OS.is_debug_build() and Input.is_key_pressed(KEY_K) and not is_game_over:
		current_hp = 0
		_update_health_bar(true)
		_trigger_game_over()
		return
		
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		if dist_label:
			dist_label.text = "%dm" % int(distance_traveled)
		_trigger_victory()
		return
		
	if score_label:
		score_label.text = str(score)
	if dist_label:
		dist_label.text = "%dm" % int(distance_traveled)
		
	# Controls (A/D or Left/Right or On-Screen HUD Buttons) - Free directional movement
	var steer_input: float = 0.0 # (in free roam the level director moves the player instead)
	if not free_roam and (Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A) or _touch_steer_left):
		steer_input -= 1.0
	if not free_roam and (Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D) or _touch_steer_right):
		steer_input += 1.0
		
	# Mirror control inputs on HUD buttons (shows pressed state dynamically!)
	if btn_left:
		btn_left.button_pressed = (Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left") or _touch_steer_left)
	if btn_right:
		btn_right.button_pressed = (Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right") or _touch_steer_right)
	if btn_attack:
		btn_attack.button_pressed = (is_attacking or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE))
		
	# Smoothly accelerate lateral velocity (smooth, organic steering across lanes)
	var effective_steer_speed: float = steer_speed * 1.3 if is_builder_driving else steer_speed
	steer_velocity = lerpf(steer_velocity, steer_input * effective_steer_speed, delta * 9.5)
	
	# Move player laterally and stay in place (no auto-return to center!)
	lane_x = clampf(lane_x + steer_velocity * delta, -max_lane, max_lane)
	player_rig.position.x = lane_x
	_resolve_player_obstacle_collisions()
	
	# Maintain continuous forward athletic run cycle (avoids jarring 90-degree sideways hip snapping)
	if not is_attacking and not is_king_flying and not is_builder_driving and anim_player and ((arena_mode and not arena_moving) or (boat_mode and not arena_mode and abs(steer_velocity) < 0.4)):
		var idle_anim: String = _idle_anim_name()
		if anim_player.current_animation != idle_anim and anim_player.has_animation(idle_anim):
			anim_player.play(idle_anim, 0.2)
			anim_player.speed_scale = 1.0
	elif not is_attacking and not is_king_flying and not is_builder_driving and anim_player:
		if anim_player.current_animation != _run_anim_name() and anim_player.has_animation("run"):
			anim_player.play(_run_anim_name(), 0.18)
			anim_player.speed_scale = 1.02

	# Natural body posture: elegant athletic lean into turns & smooth banking
	var steer_ratio: float = steer_velocity / steer_speed
	var target_steer_yaw: float = -steer_ratio * deg_to_rad(7.5)
	var target_steer_roll: float = -steer_ratio * deg_to_rad(5.0)
	if free_roam:
		# boss arena: the player turns to face where it is going (set by the level director)
		current_steer_yaw = lerp_angle(current_steer_yaw, arena_face_yaw, delta * 12.0)
		current_steer_roll = lerpf(current_steer_roll, 0.0, delta * 8.0)
	else:
		current_steer_yaw = lerpf(current_steer_yaw, target_steer_yaw, delta * 8.0)
		current_steer_roll = lerpf(current_steer_roll, target_steer_roll, delta * 8.0)
	
	# Solid grounded posture with dynamic kinetic torso torque & athletic stomp during attack
	if is_attacking:
		if is_using_drill:
			_process_drill_posture(delta)
		elif is_using_gun:
			_process_gun_posture()
		else:
			var p_torque: float = clampf(attack_timer / ATTACK_DURATION, 0.0, 1.0)
			var body_yaw: float = 0.0
			var body_pitch: float = 0.0
			var body_dip_y: float = 0.0
			var body_lunge_z: float = 0.0
			
			if p_torque < 0.20:
				var t_w = p_torque / 0.20
				body_yaw = lerpf(0.0, deg_to_rad(6.0), t_w)
				body_pitch = lerpf(0.0, deg_to_rad(-3.0), t_w)
				body_dip_y = 0.0
				body_lunge_z = lerpf(0.0, 0.02, t_w)
			elif p_torque < 0.65:
				var t_c = (p_torque - 0.20) / 0.45
				var s_c = ease(t_c, -2.2)
				body_yaw = lerpf(deg_to_rad(6.0), deg_to_rad(-14.0), s_c)
				body_pitch = lerpf(deg_to_rad(-3.0), deg_to_rad(10.0), s_c)
				var stomp_profile = sin(t_c * PI)
				body_dip_y = -0.042 * stomp_profile
				body_lunge_z = -0.095 * stomp_profile
			else:
				var t_r = (p_torque - 0.65) / 0.35
				body_yaw = lerpf(deg_to_rad(-14.0), 0.0, t_r)
				body_pitch = lerpf(deg_to_rad(10.0), 0.0, t_r)
				body_dip_y = 0.0
				body_lunge_z = 0.0
				
			player_rig.position.y = 0.08 + body_dip_y
			player_rig.position.z = body_lunge_z
			player_rig.rotation.x = deg_to_rad(3.5) + body_pitch
			player_rig.rotation.y = current_steer_yaw + body_yaw
			player_rig.rotation.z = current_steer_roll - body_yaw * 0.35
	elif is_builder_driving:
		builder_car_time += delta
		var car_speed: float = cur_speed
		
		# Keep engine sound playing
		if not _car_engine_player or not is_instance_valid(_car_engine_player) or not _car_engine_player.playing:
			_car_engine_player = SoundManager.play_car_engine(self)
			
		if builder_car_node and is_instance_valid(builder_car_node):
			builder_car_node.update_driving(delta, car_speed, steer_ratio)
			
		# Player rig maintains lane_x position on road
		player_rig.position.x = lane_x
		player_rig.position.y = 0.08
		player_rig.position.z = 0.0
		player_rig.scale = Vector3.ONE
		player_rig.rotation.x = 0.0
		player_rig.rotation.y = 0.0
		player_rig.rotation.z = 0.0
		
		# Keep character model seated in cabin and leaning with turns
		var char_model = player_rig.get_node_or_null("Model")
		if char_model:
			char_model.position = Vector3(0.0, 0.32, 0.75)
			char_model.scale = Vector3(0.88, 0.88, 0.88)
			char_model.rotation.x = -0.02
			char_model.rotation.y = PI + current_steer_yaw
			char_model.rotation.z = -steer_ratio * deg_to_rad(4.5)
		
		# Active car duration countdown on HUD
		var time_left: float = maxf(0.0, BUILDER_SKILL_DURATION - builder_car_time)
		if skill_cooldown_bar:
			skill_cooldown_bar.visible = true
			skill_cooldown_bar.value = (time_left / BUILDER_SKILL_DURATION) * 100.0
		if skill_cooldown_label:
			skill_cooldown_label.visible = true
			skill_cooldown_label.text = "%.1fs" % time_left
		if lbl_skill:
			lbl_skill.text = "🚗 %.1fs" % time_left
			
		# Automatically exit after 15 seconds
		if builder_car_time >= BUILDER_SKILL_DURATION:
			_exit_builder_car()
	elif is_king_flying:
		king_flight_time += delta
		king_strike_cooldown = maxf(0.0, king_strike_cooldown - delta)
		_king_cast_pitch = lerpf(_king_cast_pitch, 0.0, delta * 9.0)
		var hover_bob = sin(king_flight_time * 3.6) * 0.12
		player_rig.position.y = KING_FLIGHT_HEIGHT + hover_bob
		player_rig.position.z = 0.0
		player_rig.rotation.x = deg_to_rad(6.5) + _king_cast_pitch
		player_rig.rotation.y = current_steer_yaw
		player_rig.rotation.z = current_steer_roll
		if contact_shadow:
			contact_shadow.scale = Vector3(0.35, 0.35, 0.35)
			contact_shadow.transparency = 0.75
			
		# Active flight duration timer on HUD
		var time_left: float = maxf(0.0, KING_MAX_FLIGHT_DURATION - king_flight_time)
		if skill_cooldown_bar:
			skill_cooldown_bar.visible = true
			skill_cooldown_bar.value = (time_left / KING_MAX_FLIGHT_DURATION) * 100.0
		if skill_cooldown_label:
			skill_cooldown_label.visible = true
			skill_cooldown_label.text = "%.1fs" % time_left
			
		# Automatically land after maximum duration of 15 seconds
		if king_flight_time >= KING_MAX_FLIGHT_DURATION:
			_land_king()
	else:
		player_rig.position.y = 0.08
		player_rig.position.z = 0.0
		player_rig.rotation.x = deg_to_rad(3.5)
		player_rig.rotation.y = current_steer_yaw
		player_rig.rotation.z = current_steer_roll
		if contact_shadow and contact_shadow.scale != Vector3.ONE:
			contact_shadow.scale = Vector3.ONE
			contact_shadow.transparency = 0.0
	
	# Dynamic camera tracking: follows lateral movement with smooth lag and adapts during aerial flight
	# (in a boss arena with free roam the level director drives a follow camera instead)
	if camera_node and not free_roam:
		var target_cam_x: float = camera_base_pos.x + lane_x * 0.28
		var target_cam_y: float = camera_base_pos.y
		var target_cam_z: float = camera_base_pos.z
		var target_cam_pitch: float = deg_to_rad(-20.0)
		if arena_mode:
			# Pull back and up so the whole boss and its attack telegraphs stay in view
			target_cam_y = camera_base_pos.y + 1.8
			target_cam_z = camera_base_pos.z + 2.6
			target_cam_pitch = deg_to_rad(-26.0)
		if is_king_flying:
			target_cam_y = camera_base_pos.y + 2.05
			target_cam_z = camera_base_pos.z + 2.15
			target_cam_pitch = deg_to_rad(-24.5)
			
		camera_node.position.x = lerpf(camera_node.position.x, target_cam_x, delta * 5.5)
		camera_node.position.y = lerpf(camera_node.position.y, target_cam_y, delta * 4.5)
		camera_node.position.z = lerpf(camera_node.position.z, target_cam_z, delta * 4.5)
		camera_node.rotation.x = lerpf(camera_node.rotation.x, target_cam_pitch, delta * 4.5)
		var target_cam_roll: float = -steer_velocity * 0.004
		camera_node.rotation.z = lerpf(camera_node.rotation.z, target_cam_roll, delta * 4.5)
		camera_node.rotation.z = lerpf(camera_node.rotation.z, target_cam_roll, delta * 4.5)
		if camera_shake_time > 0.0:
			camera_node.position += Vector3(randf_range(-0.045, 0.045), randf_range(-0.045, 0.045), randf_range(-0.02, 0.02))
		
		# Subtle rhythmic heartbeat vibration (getaran tipis sesuai denyut jantung)
		if _current_hb_pulse > 0.08 and _vignette_intensity > 0.15:
			var hb_shake_mag: float = 0.016 * _current_hb_pulse * _vignette_intensity
			camera_node.position += Vector3(
				randf_range(-hb_shake_mag, hb_shake_mag),
				randf_range(-hb_shake_mag * 0.7, hb_shake_mag * 0.7),
				randf_range(-hb_shake_mag * 0.4, hb_shake_mag * 0.4)
			)
		
	# Dynamic attack action: drill bore for Builder, crisp forward swing with slash effect for others
	if is_attacking:
		if is_using_drill:
			_process_drill_attack_logic(delta)
		elif is_using_gun:
			_process_gun_attack_logic(delta)
		else:
			attack_timer += delta * melee_speed
			var p: float = attack_timer / ATTACK_DURATION
			
			# Spawn visual slash effect right as the axe chops forward from high-left
			if p >= 0.20 and not _has_spawned_slash:
				_has_spawned_slash = true
				_spawn_slash_effect()
				camera_shake_time = max(camera_shake_time, 0.07)
				_check_sword_hit()
				if not _attack_hit_target:
					_current_attack_player = SoundManager.play_attack(self)
				
			# Continuous hit detection during active swing
			if p >= 0.20 and p <= 0.72:
				_check_sword_hit()
				
			if p >= 1.0:
				is_attacking = false
				attack_timer = 0.0
				_has_spawned_slash = false
				_attack_hit_target = false
				_current_attack_player = null
				if anim_player and anim_player.has_animation("run"):
					anim_player.play(_run_anim_name(), 0.12)
					anim_player.speed_scale = 1.02
			elif not (right_hand is BoneAttachment3D):
				_animate_sword_slash(p)
	
	# Continuous track streaming: move segments forward smoothly
	for tile in track_nodes:
		tile.position.z += move_dist
		if tile.position.z > RECYCLE_Z_BEHIND:
			tile.position.z -= TOTAL_TRACK_LENGTH
			
	# Move obstacles forward and recycle them ahead when passed
	for obs in obstacle_nodes:
		obs.position.z += move_dist
		if obs.position.z > 8.0:
			_place_obstacle_ahead(obs)

	# Move active medkits with the street and check player pickup
	var medkit_idx: int = active_medkits.size() - 1
	while medkit_idx >= 0:
		var medkit = active_medkits[medkit_idx]
		if not is_instance_valid(medkit):
			active_medkits.remove_at(medkit_idx)
			medkit_idx -= 1
			continue
			
		medkit.position.z += move_dist
		
		# Collision check with player (King is airborne and cannot pick up ground items while flying)
		if not is_king_flying and not medkit.is_collected and not is_game_over and not is_victory:
			var dx: float = abs(player_rig.global_position.x - medkit.global_position.x)
			var dz: float = abs(player_rig.global_position.z - medkit.global_position.z)
			if dz < 1.25 and dx < 0.95:
				_collect_medkit(medkit)
				active_medkits.remove_at(medkit_idx)
				medkit_idx -= 1
				continue
				
		# Despawn if passed behind player
		if medkit.position.z > 8.0:
			if is_instance_valid(medkit):
				medkit.queue_free()
			active_medkits.remove_at(medkit_idx)
			
		medkit_idx -= 1
					
	_resolve_player_obstacle_collisions()
			
	# Move & update enemies: detect player in view, walk towards player with diagonal ("serong") trajectory, and attack in close range
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en):
			continue
			
		var data: Dictionary = enemy_data.get(en, {})
		var ap: AnimationPlayer = data.get("anim_player", null)
		var state: String = data.get("state", "idle")
		
		# If defeated/hit, skip normal AI while flying away
		if en.has_meta("is_hit"):
			continue
			
		# Relative distance to player
		var dz: float = en.global_position.z - player_rig.global_position.z
		var dx: float = player_rig.global_position.x - en.global_position.x
		var dist_to_player: float = abs(dz)
		
		# Base advance with road
		var z_advance: float = move_dist
		
		# SWAT riot shield: zombies that reach the shield are bashed away
		if is_shield_active and dz >= -1.4 and dz <= 0.4 and abs(dx) <= 0.95:
			_shield_bash_enemy(en)
			continue

		# If Builder is driving rampage car, check front ramming hit
		if is_builder_driving:
			var dz_car: float = en.global_position.z - player_rig.global_position.z
			var dx_car: float = player_rig.global_position.x - en.global_position.x
			if dz_car >= -2.6 and dz_car <= 1.8 and abs(dx_car) <= 1.45:
				_ram_kill_enemy(en)
				continue
		
		# Zombie behavior: passing, chasing, or distant idle
		if dz >= 0.0:
			# Zombie has reached or passed the player!
			# Keep sprinting forward aggressively past the player! NEVER stop or play Idle near player!
			if state != "pass":
				data["state"] = "pass"
				if ap:
					var run_name = "Run" if ap.has_animation("Run") else "CharacterArmature|Run"
					if ap.has_animation(run_name):
						ap.play(run_name, 0.15)
						ap.speed_scale = 1.3
			
			# Fast forward sprint so it quickly zooms past and exits the bottom of the screen
			var pass_speed: float = data.get("run_speed", 2.0) + 1.4
			z_advance += pass_speed * delta
			
			# Maintain smooth forward heading
			en.rotation.y = lerp_angle(en.rotation.y, 0.0, delta * 4.0)
			en.rotation.z = lerpf(en.rotation.z, 0.0, delta * 4.0)
			# Once behind the player a Level 4 robot shrinks away instead of filling the camera
			if not boat_mode:
				_fade_passed_enemy(en, data, dz)

		elif is_stealth_active:
			# Secret Agent stealth: zombies lose track of the player and shamble straight ahead,
			# never chasing or attacking (they may brush past the invisible agent)
			if state != "lost":
				data["state"] = "lost"
				data["has_alerted"] = false
				if ap:
					var lost_walk = "Walk" if ap.has_animation("Walk") else "CharacterArmature|Walk"
					if ap.has_animation(lost_walk):
						ap.play(lost_walk, 0.3)
						ap.speed_scale = 0.9
			z_advance += data.get("walk_speed", 0.8) * 0.8 * delta
			data["lateral_vel"] = lerpf(data.get("lateral_vel", 0.0), 0.0, delta * 3.0)
			en.position.x = clampf(en.position.x + data["lateral_vel"] * delta, -enemy_x_limit, enemy_x_limit)
			# Confused head-turning sway
			var lost_sway: float = sin(Time.get_ticks_msec() * 0.004 + data.get("sway_phase", 0.0)) * 0.6
			en.rotation.y = lerp_angle(en.rotation.y, lost_sway, delta * 3.0)
			en.rotation.z = lerpf(en.rotation.z, 0.0, delta * 4.0)
		elif dist_to_player <= 32.0:
			# Tier 1: Strike / Attack Range (<= 3.2m) - Fierce lunge & strike
			if dist_to_player <= 3.2:
				if state != "attack":
					data["state"] = "attack"
					SoundManager.play_zombie_growl(self)
					if ap:
						var atk_name = "Run_Attack" if ap.has_animation("Run_Attack") else ("CharacterArmature|Run_Attack" if ap.has_animation("CharacterArmature|Run_Attack") else "Punch")
						if ap.has_animation(atk_name):
							ap.play(atk_name, 0.15)
							ap.speed_scale = 1.25
				
				# Aggressive forward lunge towards player
				z_advance += 1.8 * delta
				
				# Commit to diagonal lunge with smooth momentum rather than instant snapping
				var cur_lat_vel: float = data.get("lateral_vel", 0.0)
				var desired_lat_vel: float = clampf(dx * 1.8, -1.8, 1.8)
				cur_lat_vel = lerpf(cur_lat_vel, desired_lat_vel, delta * 3.8)
				data["lateral_vel"] = cur_lat_vel
				en.position.x = clampf(en.position.x + cur_lat_vel * delta, -enemy_x_limit, enemy_x_limit)
				
				# Face direction of strike with authentic combat lean
				var direct_yaw: float = atan2(dx, -dz)
				en.rotation.y = lerp_angle(en.rotation.y, direct_yaw, delta * 7.0)
				en.rotation.z = lerpf(en.rotation.z, -cur_lat_vel * 0.04, delta * 5.5)
				
				# Check if zombie attack connects with player (immune while King is flying or Builder is driving)
				if dist_to_player <= 1.15 * zombie_reach and abs(dx) <= 0.85 * zombie_reach:
					if not is_king_flying and not is_builder_driving:
						_on_player_hit_by_enemy(en)
			# Tier 2: Pursuit / Sprint Range (3.2m < dist <= 18.0m) - Fast diagonal chase
			elif dist_to_player <= 18.0:
				if state != "chase":
					data["state"] = "chase"
					if not data.get("has_alerted", false):
						data["has_alerted"] = true
						SoundManager.play_zombie_growl(self)
					if ap:
						var run_name = "Run" if ap.has_animation("Run") else "CharacterArmature|Run"
						if ap.has_animation(run_name):
							ap.play(run_name, 0.2)
							ap.speed_scale = 1.15
				
				# Zombie charges forward at pursuit sprint speed
				var fwd_speed: float = data.get("run_speed", 1.65)
				z_advance += fwd_speed * delta
				
				# Diagonal approach: aim at player position + offset (arah serong)
				var target_offset: float = data.get("target_offset_x", 0.45)
				var desired_x: float = player_rig.global_position.x + target_offset
				
				# Obstacle lookahead: smartly steer diagonal path around obstacles ahead
				for obs in obstacle_nodes:
					if not is_instance_valid(obs):
						continue
					var obs_ext: Vector2 = _get_obstacle_extents(obs)
					var obs_wx: float = obs_ext.x + 0.35
					var rel_z: float = obs.position.z - en.position.z
					if rel_z > 0.2 and rel_z < 4.5:
						var rel_x: float = en.position.x - obs.position.x
						if abs(rel_x) < obs_wx + 0.3:
							var avoid_dir: float = -1.0 if rel_x < 0.0 else 1.0
							if obs.position.x - obs_wx < -2.0:
								avoid_dir = 1.0
							elif obs.position.x + obs_wx > 2.0:
								avoid_dir = -1.0
							desired_x = obs.position.x + avoid_dir * (obs_wx + 0.28)
							break
				
				# Organic zombie shambling sway (slight wobble/stagger)
				var sway_speed: float = data.get("sway_speed", 2.2)
				var sway_phase: float = data.get("sway_phase", 0.0)
				var sway: float = sin(Time.get_ticks_msec() * 0.003 * sway_speed + sway_phase) * 0.12
				
				# Calculate desired lateral velocity with organic inertia (doesn't mirror player instantly)
				var diff_x: float = (desired_x + sway) - en.position.x
				var max_lat_spd: float = data.get("max_lateral_speed", 1.3)
				var react_rate: float = data.get("reaction_rate", 2.4)
				var desired_vel: float = clampf(diff_x * 1.4, -max_lat_spd, max_lat_spd)
				
				var cur_lat_vel: float = data.get("lateral_vel", 0.0)
				cur_lat_vel = lerpf(cur_lat_vel, desired_vel, delta * react_rate)
				data["lateral_vel"] = cur_lat_vel
				
				# Move laterally (staying within road boundaries)
				en.position.x = clampf(en.position.x + cur_lat_vel * delta, -enemy_x_limit, enemy_x_limit)
				
				# Visual diagonal heading with banking lean:
				var effective_forward: float = speed + fwd_speed
				var move_angle: float = atan2(cur_lat_vel, effective_forward)
				var look_at_player_angle: float = atan2(dx, -dz)
				var target_yaw: float = lerp_angle(move_angle, look_at_player_angle, 0.45)
				var turn_spd: float = data.get("turn_speed", 5.2)
				en.rotation.y = lerp_angle(en.rotation.y, target_yaw, delta * turn_spd)
				en.rotation.z = lerpf(en.rotation.z, -cur_lat_vel * 0.04, delta * 5.5)
			# Tier 3: Distant Stalking Range (18.0m < dist <= 32.0m) - Deliberate walk
			else:
				if state != "walk":
					data["state"] = "walk"
					if ap:
						var walk_name = "Walk" if ap.has_animation("Walk") else "CharacterArmature|Walk"
						if ap.has_animation(walk_name):
							ap.play(walk_name, 0.25)
							ap.speed_scale = 1.05
				
				# Zombie walks forward at natural stalking pace
				var fwd_speed: float = data.get("walk_speed", 0.8)
				z_advance += fwd_speed * delta
				
				# Subtle shambling drift
				var sway_speed: float = data.get("sway_speed", 2.2)
				var sway_phase: float = data.get("sway_phase", 0.0)
				var sway: float = sin(Time.get_ticks_msec() * 0.003 * sway_speed + sway_phase) * 0.12
				var diff_x: float = (player_rig.global_position.x + data.get("target_offset_x", 0.45) + sway) - en.position.x
				var cur_lat_vel: float = data.get("lateral_vel", 0.0)
				cur_lat_vel = lerpf(cur_lat_vel, clampf(diff_x * 0.8, -0.9, 0.9), delta * 1.8)
				data["lateral_vel"] = cur_lat_vel
				en.position.x = clampf(en.position.x + cur_lat_vel * delta, -enemy_x_limit, enemy_x_limit)
				
				var move_angle: float = atan2(cur_lat_vel, speed + fwd_speed)
				en.rotation.y = lerp_angle(en.rotation.y, move_angle, delta * 4.0)
				en.rotation.z = lerpf(en.rotation.z, 0.0, delta * 4.0)
		else:
			# Far ahead in front of player (> 32.0m): idle waiting in the distance
			if state != "idle":
				data["state"] = "idle"
				data["has_alerted"] = false
				data["lateral_vel"] = 0.0
				en.rotation.y = 0.0
				en.rotation.z = 0.0
				if ap:
					var idle_name = "Idle" if ap.has_animation("Idle") else "CharacterArmature|Idle"
					if ap.has_animation(idle_name):
						ap.play(idle_name, 0.25)
						ap.speed_scale = 1.0
		
		# Apply Z advance
		en.position.z += z_advance
		
		# Physical obstacle collision resolution: only for zombies in front of player
		if dz < 0.0:
			for obs in obstacle_nodes:
				if not is_instance_valid(obs):
					continue
				var obs_ext: Vector2 = _get_obstacle_extents(obs)
				var obs_wx: float = obs_ext.x + 0.35
				var obs_wz: float = obs_ext.y + 0.35
				
				var dx_obs: float = en.position.x - obs.position.x
				var dz_obs: float = en.position.z - obs.position.z
				
				if abs(dx_obs) < obs_wx and abs(dz_obs) < obs_wz:
					var pen_x: float = obs_wx - abs(dx_obs)
					var pen_z: float = obs_wz - abs(dz_obs)
					
					if pen_x < pen_z:
						# Push out along X
						if dx_obs < 0.0:
							en.position.x = obs.position.x - obs_wx
							data["lateral_vel"] = minf(data.get("lateral_vel", 0.0), 0.0)
						else:
							en.position.x = obs.position.x + obs_wx
							data["lateral_vel"] = maxf(data.get("lateral_vel", 0.0), 0.0)
						# Never shove a zombie off the edge of the road
						en.position.x = clampf(en.position.x, -enemy_x_limit, enemy_x_limit)
					else:
						# Push out along Z
						if dz_obs < 0.0:
							# Blocked by obstacle front face: stop forward penetration
							en.position.z = obs.position.z - obs_wz
							# Slide around the obstacle towards whichever side has room, and keep
							# that heading so the zombie doesn't jitter or run in place against it
							var room_left: float = (obs.position.x - obs_wx) + 2.1
							var room_right: float = 2.1 - (obs.position.x + obs_wx)
							var slide_dir: float = data.get("unstick_dir", 0.0)
							if slide_dir == 0.0:
								if abs(dx_obs) > obs_wx * 0.4 and (room_left if dx_obs < 0.0 else room_right) > 0.3:
									slide_dir = -1.0 if dx_obs < 0.0 else 1.0
								else:
									slide_dir = -1.0 if room_left > room_right else 1.0
								data["unstick_dir"] = slide_dir
							en.position.x = clampf(en.position.x + slide_dir * 3.2 * delta, -enemy_x_limit, enemy_x_limit)
							data["lateral_vel"] = slide_dir * 1.2
						else:
							en.position.z = obs.position.z + obs_wz
			# Free of every obstacle again: forget the escape direction
			if en.position.z < -0.1 and not _zombie_touching_obstacle(en):
				data["unstick_dir"] = 0.0

		# Recycle when passed behind camera / off-screen (at z > 4.6 the zombie is completely off the
		# bottom of the screen), or as soon as it has faded out behind the player
		if en.position.z > 4.6 or data.get("faded", false):
			_recycle_enemy(en)

	_separate_zombies()
	_update_low_hp_heartbeat(delta)

func _on_pause_pressed() -> void:
	SoundManager.play_click(self)
	is_paused = true
	if _heartbeat_player and is_instance_valid(_heartbeat_player):
		_heartbeat_player.stream_paused = true
	if modal_overlay:
		modal_overlay.visible = true
	pause_modal.visible = true

func _on_resume_pressed() -> void:
	SoundManager.play_click(self)
	is_paused = false
	if _heartbeat_player and is_instance_valid(_heartbeat_player):
		_heartbeat_player.stream_paused = false
	if modal_overlay:
		modal_overlay.visible = false
	pause_modal.visible = false

func _on_home_pressed() -> void:
	SoundManager.play_click(self)
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tween.finished
	get_tree().change_scene_to_file("res://scenes/home_screen.tscn")

func _trigger_victory() -> void:
	if is_victory:
		return
	is_victory = true
	_end_swat_shield(false)
	_end_agent_stealth(false)
	if is_using_drill and active_weapon_node and active_weapon_node.has_method("stop_drilling"):
		active_weapon_node.stop_drilling()
		
	if is_builder_driving:
		is_builder_driving = false
		if _car_engine_player and is_instance_valid(_car_engine_player):
			_car_engine_player.stop()
			_car_engine_player.queue_free()
			_car_engine_player = null
		if builder_car_node and is_instance_valid(builder_car_node):
			builder_car_node.queue_free()
			builder_car_node = null
		player_rig.position = Vector3(0.0, 0.08, 0.0)
		player_rig.scale = Vector3.ONE
		player_rig.rotation = Vector3.ZERO
		var char_model = player_rig.get_node_or_null("Model")
		if char_model:
			char_model.position = Vector3.ZERO
			char_model.scale = Vector3.ONE
			char_model.rotation = Vector3(0, PI, 0)
	SoundManager.play_victory(self)
	
	if is_king_flying:
		is_king_flying = false
		if king_aura_node and is_instance_valid(king_aura_node):
			king_aura_node.queue_free()
			king_aura_node = null
		if right_hand:
			right_hand.visible = true
		player_rig.position.y = 0.08
		player_rig.rotation.x = 0.0
	
	if _heartbeat_player and is_instance_valid(_heartbeat_player):
		_heartbeat_player.stop()
	if _vignette_mat:
		_vignette_mat.set_shader_parameter("vignette_intensity", 0.0)
		_vignette_mat.set_shader_parameter("pulse", 0.0)
	
	if controls_cluster:
		controls_cluster.visible = false
	if health_container:
		health_container.visible = false
	if pause_btn:
		pause_btn.visible = false
	if kill_notification:
		kill_notification.visible = false
		
	if modal_overlay:
		modal_overlay.visible = true
		
	var score_txt = victory_modal.find_child("ScoreTxt", true, false)
	if score_txt:
		score_txt.text = str(score)
	var kills_txt = victory_modal.find_child("KillsTxt", true, false)
	if kills_txt:
		kills_txt.text = "%dx" % zombie_kills
	var dist_txt = victory_modal.find_child("DistTxt", true, false)
	if dist_txt:
		dist_txt.text = "%dm" % int(distance_traveled)
	var wave_txt = victory_modal.find_child("WaveTxt", true, false)
	if wave_txt:
		wave_txt.text = "LEVEL %d" % Levels.current_level
	if score_label:
		score_label.text = str(score)
	if dist_label:
		dist_label.text = "%dm" % int(distance_traveled)
		
	victory_modal.visible = true
	victory_modal.scale = Vector2(0.5, 0.5)
	victory_modal.modulate.a = 0.0
	
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(victory_modal, "scale", Vector2.ONE, 0.45)
	tween.tween_property(victory_modal, "modulate:a", 1.0, 0.3)

	# Unlock the next level; the NEXT STAGE button then jumps straight into it
	Levels.complete(Levels.current_level)
	Profile.record_level_complete(Levels.current_level)
	_flush_profile()
	_show_bp_earned(victory_modal)
	var next_label: Label = victory_modal.find_child("PlayAgainBtn", true, false).find_child("Label", true, false) if victory_modal.find_child("PlayAgainBtn", true, false) else null
	if next_label and not Levels.has_next(Levels.current_level):
		next_label.text = "MAIN LAGI"

func _on_play_again_pressed() -> void:
	SoundManager.play_click(self)
	# NEXT STAGE: advance to the next level when there is one, otherwise replay this one
	if is_victory and Levels.has_next(Levels.current_level):
		Levels.select(Levels.current_level + 1)
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.3)
	await tween.finished
	get_tree().reload_current_scene()

func _trigger_attack() -> void:
	if is_attacking or is_game_over or is_paused or is_victory:
		return
	is_attacking = true
	attack_timer = 0.0
	_attack_hit_boss = false
	_arena_aim_assist()
	_has_spawned_slash = false
	_attack_hit_target = false
	_current_attack_player = null
	_drill_last_tick_time = 0.0
	
	if is_using_drill:
		_trigger_drill_attack()
		return
	if is_using_shotgun:
		_fire_shotgun()
		return
	if is_using_pistol:
		_fire_pistol()
		return

	if anim_player and anim_player.has_animation("axe_slash"):
		anim_player.play("axe_slash", 0.04)
		anim_player.speed_scale = melee_speed
	elif anim_player and anim_player.has_animation("sword_slash"):
		anim_player.play("sword_slash", 0.04)
		anim_player.seek(0.18, true)
		anim_player.speed_scale = 1.6

func _setup_character_weapon() -> void:
	if not right_hand:
		return
		
	var wep_type = CharacterManager.get_active_weapon()
	is_using_drill = (wep_type == "drill")
	is_using_shotgun = (wep_type == "shotgun")
	is_using_pistol = (wep_type == "pistol")
	is_using_gun = is_using_shotgun or is_using_pistol

	var axe_node = right_hand.get_node_or_null("Axe")
	if is_using_gun:
		if axe_node:
			axe_node.visible = false
		var gun_name: String = "Shotgun" if is_using_shotgun else "SilencedPistol"
		var gun_node = right_hand.get_node_or_null(gun_name)
		if not gun_node:
			var gun_scene: PackedScene = preload("res://scenes/items/shotgun_stylized.tscn") if is_using_shotgun else preload("res://scenes/items/silenced_pistol_stylized.tscn")
			gun_node = gun_scene.instantiate()
			gun_node.name = gun_name
			gun_node.top_level = true # aim is driven each frame by _update_gun_hold()
			right_hand.add_child(gun_node)
		gun_node.visible = true
		active_weapon_node = gun_node
		var label_color: Color = Color(0.45, 0.78, 1.0, 1.0) if is_using_shotgun else Color(0.4, 0.92, 0.65, 1.0)
		for lbl in $UI.find_children("*", "Label", true, false):
			if lbl.text.begins_with("SLASH"):
				lbl.text = "TEMBAK [LMB]"
				lbl.add_theme_color_override("font_color", label_color)
				break
	elif is_using_drill:
		if axe_node:
			axe_node.visible = false
		var drill_node = right_hand.get_node_or_null("Drill")
		if not drill_node:
			var drill_scene = preload("res://scenes/items/drill_stylized.tscn")
			drill_node = drill_scene.instantiate()
			drill_node.name = "Drill"
			drill_node.scale = Vector3(0.00040, 0.00040, 0.00040)
			drill_node.rotation_degrees = Vector3(195.0, 30.0, 45.0)
			drill_node.position = Vector3(0.0, 0.0, 0.0)
			right_hand.add_child(drill_node)
		else:
			drill_node.visible = true
		active_weapon_node = drill_node
		
		# Update UI button label to DRILL [LMB]
		for lbl in $UI.find_children("*", "Label", true, false):
			if lbl.text.begins_with("SLASH"):
				lbl.text = "DRILL [LMB]"
				lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
				break
	else:
		var drill_node = right_hand.get_node_or_null("Drill")
		if drill_node:
			drill_node.visible = false
		if axe_node:
			axe_node.visible = true
			active_weapon_node = axe_node
		# Punk swings a katana, King a royal scepter: same slash, different blade in the same grip
		var melee_scene: PackedScene = null
		if wep_type == "katana":
			melee_scene = preload("res://scenes/items/katana_stylized.tscn")
			melee_speed = KATANA_SPEED
		elif wep_type == "scepter":
			melee_scene = preload("res://scenes/items/royal_scepter_stylized.tscn")
		if melee_scene and axe_node:
			var melee_name: String = "Katana" if wep_type == "katana" else "RoyalScepter"
			var melee_node = right_hand.get_node_or_null(melee_name)
			if not melee_node:
				melee_node = melee_scene.instantiate()
				melee_node.name = melee_name
				melee_node.transform = axe_node.transform
				right_hand.add_child(melee_node)
			axe_node.visible = false
			melee_node.visible = true
			active_weapon_node = melee_node

func _setup_axe_slash_animation() -> void:
	if not anim_player or not anim_player.has_animation("run"):
		return
		
	var slash_source: Animation = null
	if anim_player.has_animation("CharacterArmature|Sword_Slash"):
		slash_source = anim_player.get_animation("CharacterArmature|Sword_Slash")
	elif anim_player.has_animation("sword_slash"):
		slash_source = anim_player.get_animation("sword_slash")
		
	if not slash_source:
		return
		
	var slash_anim = Animation.new()
	slash_anim.length = ATTACK_DURATION
	
	var run_anim = anim_player.get_animation("run")
	var sword_start = 0.15
	var sword_duration = 0.45
	var speed_ratio = sword_duration / ATTACK_DURATION
	
	# 1. Copy running tracks for lower body and left arm so running locomotion stays 100% fluid
	for track_idx in range(run_anim.get_track_count()):
		var path = str(run_anim.track_get_path(track_idx))
		# Exclude upper torso and right arm/hand so native sword slash tracks can be applied
		if "Chest" in path or "Neck" in path or "Head" in path or "Shoulder.R" in path or "UpperArm.R" in path or "LowerArm.R" in path or "Wrist.R" in path or ".R" in path:
			if not ("Foot.R" in path or "Leg.R" in path or "PT.R" in path):
				continue
		var tr_type = run_anim.track_get_type(track_idx)
		var new_tr = slash_anim.add_track(tr_type)
		slash_anim.track_set_path(new_tr, path)
		slash_anim.track_set_interpolation_type(new_tr, run_anim.track_get_interpolation_type(track_idx))
		for k in range(run_anim.track_get_key_count(track_idx)):
			var k_time = run_anim.track_get_key_time(track_idx, k)
			if k_time <= slash_anim.length:
				var k_val = run_anim.track_get_key_value(track_idx, k)
				if tr_type == Animation.TYPE_ROTATION_3D:
					slash_anim.rotation_track_insert_key(new_tr, k_time, k_val)
				elif tr_type == Animation.TYPE_POSITION_3D:
					slash_anim.position_track_insert_key(new_tr, k_time, k_val)
				elif tr_type == Animation.TYPE_SCALE_3D:
					slash_anim.scale_track_insert_key(new_tr, k_time, k_val)

	# 2. Copy authentic right arm, right hand (Wrist.R & all fingers), chest and neck from native sword_slash
	for track_idx in range(slash_source.get_track_count()):
		var path = str(slash_source.track_get_path(track_idx))
		var is_upper_right = ("Chest" in path or "Neck" in path or "Shoulder.R" in path or "UpperArm.R" in path or "LowerArm.R" in path or "Wrist.R" in path or "Thumb" in path or "Index" in path or "Middle" in path or "Ring" in path or "Pinky" in path)
		if not is_upper_right:
			continue
		var tr_type = slash_source.track_get_type(track_idx)
		var new_tr = slash_anim.add_track(tr_type)
		slash_anim.track_set_path(new_tr, path)
		slash_anim.track_set_interpolation_type(new_tr, slash_source.track_get_interpolation_type(track_idx))
		for k in range(slash_source.track_get_key_count(track_idx)):
			var k_time = slash_source.track_get_key_time(track_idx, k)
			if k_time >= sword_start and k_time <= (sword_start + sword_duration):
				var target_t = (k_time - sword_start) / speed_ratio
				if target_t <= slash_anim.length:
					var k_val = slash_source.track_get_key_value(track_idx, k)
					if tr_type == Animation.TYPE_ROTATION_3D:
						slash_anim.rotation_track_insert_key(new_tr, target_t, k_val)
					elif tr_type == Animation.TYPE_POSITION_3D:
						slash_anim.position_track_insert_key(new_tr, target_t, k_val)
					elif tr_type == Animation.TYPE_SCALE_3D:
						slash_anim.scale_track_insert_key(new_tr, target_t, k_val)

	var lib = anim_player.get_animation_library("")
	if lib:
		if lib.has_animation("axe_slash"):
			lib.remove_animation("axe_slash")
		lib.add_animation("axe_slash", slash_anim)
	

	


func _spawn_slash_effect() -> void:
	var slash_scn = preload("res://scenes/effects/slash_effect.tscn")
	var slash = slash_scn.instantiate()
	slash.position = Vector3(0.04, 0.92, -0.75)
	player_rig.add_child(slash)

func _animate_sword_slash(p: float) -> void:
	if not right_hand:
		return
		
	# Phase 1: Powerful Instant Forward Diagonal Slash (p < 0.60)
	if p < 0.60:
		var s: float = ease(p / 0.60, -2.2)
		right_hand.position.x = lerpf(0.44, -0.25, s)
		right_hand.position.y = lerpf(1.10, 0.62, s)
		right_hand.position.z = lerpf(0.12, -0.52, s)
		right_hand.rotation.x = lerpf(deg_to_rad(45.0), deg_to_rad(-85.0), s)
		right_hand.rotation.y = lerpf(deg_to_rad(20.0), deg_to_rad(-75.0), s)
		right_hand.rotation.z = lerpf(deg_to_rad(-15.0), deg_to_rad(52.0), s)
		_check_sword_hit()
		
	# Phase 2: Fluid follow-through & return to walk stance (0.60 <= p <= 1.0)
	else:
		var s3: float = ease((p - 0.60) / 0.40, 2.0)
		right_hand.position.x = lerpf(-0.25, 0.44, s3)
		right_hand.position.y = lerpf(0.62, 0.77, s3)
		right_hand.position.z = lerpf(-0.52, -0.05, s3)
		right_hand.rotation.x = lerpf(deg_to_rad(-85.0), deg_to_rad(-20.0), s3)
		right_hand.rotation.y = lerpf(deg_to_rad(-75.0), deg_to_rad(-42.0), s3)
		right_hand.rotation.z = lerpf(deg_to_rad(52.0), deg_to_rad(36.0), s3)

func _trigger_drill_attack() -> void:
	if active_weapon_node and active_weapon_node.has_method("start_drilling"):
		active_weapon_node.start_drilling()
		
	# Play drill punch/thrust pose on character armature
	if anim_player:
		if anim_player.has_animation("drill_thrust"):
			anim_player.play("drill_thrust", 0.04)
			anim_player.speed_scale = 1.3
		elif anim_player.has_animation("punch_right"):
			anim_player.play("punch_right", 0.04)
			anim_player.speed_scale = 1.3
		elif anim_player.has_animation("CharacterArmature|Punch_Right"):
			anim_player.play("CharacterArmature|Punch_Right", 0.04)
			anim_player.speed_scale = 1.3
			
	# Start high-torque drill motor whir
	_current_attack_player = SoundManager.play_drill(self)

func _process_drill_posture(_delta: float) -> void:
	var p: float = clampf(attack_timer / DRILL_ATTACK_DURATION, 0.0, 1.0)
	var body_pitch: float = 0.0
	var body_lunge_z: float = 0.0
	var body_shudder_z: float = 0.0
	var body_shudder_roll: float = 0.0
	
	if p < 0.22:
		# Phase 1: Aggressive forward lunge & brace into the drill
		var t_w = p / 0.22
		var s_w = ease(t_w, -2.0)
		body_pitch = lerpf(0.0, deg_to_rad(14.0), s_w)
		body_lunge_z = lerpf(0.0, -0.32, s_w)
	elif p < 0.72:
		# Phase 2: High-torque active boring phase with pneumatic recoil shudder
		if anim_player and (anim_player.current_animation == "punch_right" or anim_player.current_animation == "drill_thrust" or anim_player.current_animation == "CharacterArmature|Punch_Right"):
			anim_player.seek(0.24, true)
		body_pitch = deg_to_rad(14.0) + sin(attack_timer * 130.0) * deg_to_rad(1.2)
		body_shudder_z = sin(attack_timer * 170.0) * 0.022
		body_shudder_roll = sin(attack_timer * 210.0) * deg_to_rad(1.8)
		body_lunge_z = -0.32 + body_shudder_z
	else:
		# Phase 3: Heavy mechanical kickback & smooth recovery
		var t_r = (p - 0.72) / 0.28
		var s_r = ease(t_r, 2.0)
		body_pitch = lerpf(deg_to_rad(14.0), 0.0, s_r)
		body_lunge_z = lerpf(-0.32, 0.0, s_r)
		
	player_rig.position.y = 0.08
	player_rig.position.z = body_lunge_z
	player_rig.rotation.x = deg_to_rad(3.5) + body_pitch
	player_rig.rotation.y = current_steer_yaw
	player_rig.rotation.z = current_steer_roll + body_shudder_roll

func _process_drill_attack_logic(delta: float) -> void:
	attack_timer += delta
	var p: float = attack_timer / DRILL_ATTACK_DURATION
	var drill_node = active_weapon_node
	
	var run_rot = Vector3(195.0, 30.0, 45.0)
	var thrust_rot = Vector3(25.0, -103.0, -96.0)
	
	if p < 0.15:
		# Phase 1: Smoothly raise & orient the drill forward into thrust alignment
		if drill_node:
			var t_in = p / 0.15
			var s_in = ease(t_in, -2.0)
			drill_node.rotation_degrees = run_rot.lerp(thrust_rot, s_in)
			drill_node.position = Vector3.ZERO
			drill_node.scale = Vector3(0.00040, 0.00040, 0.00040)
	elif p < 0.74:
		# Phase 2: Active pneumatic boring with high-frequency reciprocating vibration
		if drill_node:
			var jitter_bore = sin(attack_timer * 220.0) * 0.00035
			var jitter_lat = sin(attack_timer * 170.0) * 0.0001
			drill_node.rotation_degrees = thrust_rot + Vector3(
				sin(attack_timer * 190.0) * 1.5,
				cos(attack_timer * 160.0) * 1.2,
				sin(attack_timer * 230.0) * 1.8
			)
			drill_node.position = Vector3(jitter_lat, jitter_bore * 0.25, jitter_bore)
			drill_node.scale = Vector3(0.00040, 0.00040, 0.00040)
			
		# Rhythmic camera rumble while boring
		camera_shake_time = max(camera_shake_time, 0.06)
		
		# Multi-tick grinding checks spaced ~0.08s apart
		if attack_timer - _drill_last_tick_time >= 0.08:
			_drill_last_tick_time = attack_timer
			var is_finishing = (p >= 0.52)
			_check_drill_hit(is_finishing)
	elif p < 1.0:
		# Phase 3: Recoil dampening and smooth return to running carry posture
		if drill_node:
			var t_out = (p - 0.74) / 0.26
			var s_out = ease(t_out, 2.0)
			drill_node.rotation_degrees = thrust_rot.lerp(run_rot, s_out)
			drill_node.position = drill_node.position.lerp(Vector3.ZERO, clampf(t_out * 4.0 * delta * 60.0, 0.0, 1.0))
			drill_node.scale = Vector3(0.00040, 0.00040, 0.00040)
	else:
		is_attacking = false
		attack_timer = 0.0
		_drill_last_tick_time = 0.0
		_attack_hit_target = false
		_current_attack_player = null
		if drill_node:
			if drill_node.has_method("stop_drilling"):
				drill_node.stop_drilling()
			drill_node.rotation_degrees = run_rot
			drill_node.position = Vector3.ZERO
			drill_node.scale = Vector3(0.00040, 0.00040, 0.00040)
		if anim_player and anim_player.has_animation("run"):
			anim_player.play(_run_anim_name(), 0.14)
			anim_player.speed_scale = 1.02

func _check_drill_hit(is_finishing: bool) -> void:
	_try_hit_boss_melee(2.7, 1.1)
	for en in (enemy_nodes if not enemies_suspended else []):
		if not en or not is_instance_valid(en):
			continue
		var dz: float = en.global_position.z - player_rig.global_position.z
		var dx: float = abs(en.global_position.x - player_rig.global_position.x)
		# Forward cylindrical drilling hit-box directly in front of the drill
		if dz >= -2.7 and dz <= 0.40 and dx <= 1.1:
			_drill_enemy(en, is_finishing)

func _drill_enemy(enemy: Node3D, is_finishing: bool) -> void:
	if is_finishing:
		if enemy.has_meta("is_hit"):
			return
		if _enemy_survives_hit(enemy):
			return # tougher (Level 3) zombies take more than one hit
		enemy.set_meta("is_hit", true)
		if not _attack_hit_target:
			_attack_hit_target = true
			if _current_attack_player and is_instance_valid(_current_attack_player):
				_current_attack_player.stop()
				_current_attack_player.queue_free()
				_current_attack_player = null
			SoundManager.play_hit(self)
		_trigger_kill_notification()
		_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 0.85, 0.2))
		camera_shake_time = max(camera_shake_time, 0.12)
		
		var data: Dictionary = enemy_data.get(enemy, {})
		var ap: AnimationPlayer = data.get("anim_player", null)
		if ap:
			var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
			if ap.has_animation(death_anim):
				ap.play(death_anim, 0.08)
				ap.speed_scale = 1.6
		
		_add_score(100)
		if score_label:
			score_label.text = str(score)
			
		if score >= VICTORY_SCORE:
			score = VICTORY_SCORE
			if score_label:
				score_label.text = str(score)
			_trigger_victory()
			
		# Violent spiral drill penetration knockback (zombie spins like a bored corkscrew)
		var tween = create_tween().set_parallel(true)
		tween.tween_property(enemy, "position:y", 1.35, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(enemy, "position:z", enemy.position.z - 3.2, 0.3)
		tween.tween_property(enemy, "rotation:y", enemy.rotation.y + PI * 4.0, 0.3)
		tween.tween_property(enemy, "scale", Vector3.ZERO, 0.3)
		
		await tween.finished
		_recycle_enemy(enemy)
	else:
		# Grinding contact tick (sparks, shudder, friction crunch)
		if enemy.has_meta("is_hit"):
			return
		_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 0.85, 0.2))
		camera_shake_time = max(camera_shake_time, 0.07)
		SoundManager.play_hit(self)
		enemy.position.z -= 0.18
		var tw = create_tween()
		tw.tween_property(enemy, "scale", Vector3(1.18, 0.88, 1.18), 0.04)
		tw.tween_property(enemy, "scale", Vector3.ONE, 0.04)

func _check_sword_hit() -> void:
	_try_hit_boss_melee(2.2, 1.0)
	for en in (enemy_nodes if not enemies_suspended else []):
		if not en or not is_instance_valid(en):
			continue
		var dz: float = en.global_position.z - player_rig.global_position.z
		var dx: float = abs(en.global_position.x - player_rig.global_position.x)
		# Melee attack range matching the forward crescent slash
		if dz >= -2.2 and dz <= 0.40 and dx <= 1.0:
			_slash_enemy(en)

func _trigger_kill_notification() -> void:
	award_kill_bp()
	zombie_kills += 1
	_register_punk_combo()
	if not kill_notification or not kill_multiplier_label:
		return
		
	kill_multiplier_label.text = "%dx" % zombie_kills
	kill_notification.visible = true
	
	if _kill_tween and _kill_tween.is_valid():
		_kill_tween.kill()
		
	kill_notification.modulate.a = 1.0
	kill_notification.scale = Vector2(1.22, 1.22)
	
	_kill_tween = create_tween()
	_kill_tween.tween_property(kill_notification, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_interval(1.6)
	_kill_tween.tween_property(kill_notification, "modulate:a", 0.0, 0.35)
	_kill_tween.tween_callback(func():
		kill_notification.visible = false
	)

func _spawn_medkit(forced_z: float = -45.0) -> void:
	var medkit_scene = preload("res://scenes/items/medkit_pickup.tscn")
	var medkit = medkit_scene.instantiate()
	
	var spawn_z: float = forced_z
	var chosen_x: float = lane_positions.pick_random()
	
	# Pick a lane not obstructed by a nearby obstacle
	var candidates = lane_positions.duplicate()
	candidates.shuffle()
	for cand_x in candidates:
		var blocked = false
		for obs in obstacle_nodes:
			if is_instance_valid(obs) and abs(obs.position.x - cand_x) < 0.6 and abs(obs.position.z - spawn_z) < 3.5:
				blocked = true
				break
		if not blocked:
			chosen_x = cand_x
			break
			
	medkit.position = Vector3(chosen_x, 0.0, spawn_z)
	var street_tiles = $StreetTiles
	if street_tiles:
		street_tiles.add_child(medkit)
	else:
		add_child(medkit)
	active_medkits.append(medkit)

func _collect_medkit(medkit: Node3D) -> void:
	Profile.record_medkit()
	if not is_instance_valid(medkit):
		return
		
	var heal_amount = 3
	if "heal_amount" in medkit:
		heal_amount = medkit.heal_amount
	# Adventurer passive: seasoned survivor gets more out of every medkit
	if is_adventurer_active:
		heal_amount += ADVENTURER_MEDKIT_BONUS
		
	var old_hp = current_hp
	current_hp = mini(max_hp, current_hp + heal_amount)
	var hp_gained = current_hp - old_hp
	
	# Play collection animation on medkit
	if medkit.has_method("collect"):
		medkit.collect()
	else:
		medkit.queue_free()
		
	# Play crisp medical recovery chime SFX
	SoundManager.play_heal(self)
	
	# Update HUD Health Bar
	_update_health_bar(false)
	
	# Visual heal burst effect around the player
	_spawn_heal_burst(player_rig.global_position + Vector3(0, 0.9, 0))
	
	# If HP restored above critical threshold, immediately stop heartbeat & clear red vignette
	if current_hp > 3:
		if _heartbeat_player and is_instance_valid(_heartbeat_player) and _heartbeat_player.playing:
			_heartbeat_player.stop()
		_vignette_intensity = 0.0
		if _vignette_mat:
			_vignette_mat.set_shader_parameter("vignette_intensity", 0.0)
			_vignette_mat.set_shader_parameter("pulse", 0.0)
			
	# Floating HUD heal notification
	_show_heal_notification(hp_gained)

func _spawn_heal_burst(pos: Vector3) -> void:
	var burst = CPUParticles3D.new()
	burst.amount = 20
	burst.lifetime = 0.65
	burst.one_shot = true
	burst.explosiveness = 0.88
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.45
	burst.direction = Vector3(0, 1, 0)
	burst.spread = 50.0
	burst.gravity = Vector3(0, 1.2, 0)
	burst.initial_velocity_min = 1.0
	burst.initial_velocity_max = 2.4
	
	var pmesh = QuadMesh.new()
	pmesh.size = Vector2(0.12, 0.12)
	burst.mesh = pmesh
	
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(0.25, 1.0, 0.45, 0.95)
	burst.material_override = mat
	
	get_tree().root.add_child(burst)
	burst.global_position = pos # must be set after entering the tree
	burst.emitting = true
	
	get_tree().create_timer(1.0).timeout.connect(burst.queue_free)

func _show_heal_notification(hp_gained: int) -> void:
	if health_container:
		var tw = create_tween().set_parallel(true)
		health_container.modulate = Color(0.5, 1.4, 0.7)
		health_container.scale = Vector2(1.10, 1.10)
		tw.tween_property(health_container, "modulate", Color.WHITE, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(health_container, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
	var label = Label.new()
	var text_msg = "+%d%% HP" % (hp_gained * 10) if hp_gained > 0 else "MAX HP"
	label.text = text_msg + " [MEDKIT]"
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.25, 1.0, 0.5))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.15, 0.05, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	
	if has_node("UI/HealthContainer"):
		var hc = $UI/HealthContainer
		hc.add_child(label)
		label.position = Vector2(hc.size.x * 0.5 - 65, -34)
		
		var tw = create_tween().set_parallel(true)
		label.scale = Vector2(0.6, 0.6)
		tw.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(label, "position:y", -64.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(label, "modulate:a", 0.0, 0.25)
		tw.chain().tween_callback(label.queue_free)

func _spawn_hit_sparks(pos: Vector3) -> void:
	var sparks = CPUParticles3D.new()
	sparks.amount = 14
	sparks.lifetime = 0.25
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.direction = Vector3(0.0, 0.8, 1.0)
	sparks.spread = 55.0
	sparks.gravity = Vector3(0, -9.0, 0)
	sparks.initial_velocity_min = 2.5
	sparks.initial_velocity_max = 5.2
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.2
	
	var spark_mat = StandardMaterial3D.new()
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.85, 0.35, 1.0)
	
	var mesh = SphereMesh.new()
	mesh.material = spark_mat
	mesh.radius = 0.025
	mesh.height = 0.05
	mesh.radial_segments = 4
	mesh.rings = 3
	sparks.mesh = mesh
	
	add_child(sparks)
	sparks.global_position = pos
	sparks.emitting = true
	get_tree().create_timer(0.35).timeout.connect(sparks.queue_free)

func _slash_enemy(enemy: Node3D) -> void:
	if enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	if not _attack_hit_target:
		_attack_hit_target = true
		if _current_attack_player and is_instance_valid(_current_attack_player):
			_current_attack_player.stop()
			_current_attack_player.queue_free()
			_current_attack_player = null
		SoundManager.play_hit(self)
	_trigger_kill_notification()
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 0.85, 0.2))
	camera_shake_time = max(camera_shake_time, 0.08)
	
	var data: Dictionary = enemy_data.get(enemy, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
		if ap.has_animation(death_anim):
			ap.play(death_anim, 0.08)
			ap.speed_scale = 1.6
	
	_add_score(100)
	if score_label:
		score_label.text = str(score)
		
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
		
	var tween = create_tween().set_parallel(true)
	tween.tween_property(enemy, "position:y", 1.2, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(enemy, "position:z", enemy.position.z - 2.5, 0.3)
	tween.tween_property(enemy, "rotation:y", enemy.rotation.y + PI * 2.0, 0.3)
	tween.tween_property(enemy, "scale", Vector3.ZERO, 0.3)
	
	await tween.finished
	_recycle_enemy(enemy)

func _trigger_skill() -> void:
	if is_builder_active:
		_trigger_builder_car_skill()
	elif is_swat_active:
		_trigger_swat_shield_skill()
	elif is_agent_active:
		_trigger_agent_stealth_skill()
	elif is_adventurer_active:
		_throw_molotov()
	elif is_king_active:
		_trigger_king_flight_skill()
	else:
		_trigger_laser_skill()

func _trigger_builder_car_skill() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory or is_builder_driving:
		return
		
	is_builder_driving = true
	builder_car_time = 0.0
	
	# Instantiate Builder Rampage Car
	var car_scene = preload("res://scenes/city/builder_rampage_car.tscn")
	builder_car_node = car_scene.instantiate()
	builder_car_node.name = "ActiveBuilderCar"
	$Player.add_child(builder_car_node)
	builder_car_node.position = Vector3(0.0, -0.08, 0.0)
	
	# Mount player model inside dozer cabin
	var char_model = player_rig.get_node_or_null("Model")
	if char_model:
		char_model.position = Vector3(0.0, 0.32, 0.75)
		char_model.scale = Vector3(0.88, 0.88, 0.88)
		char_model.rotation = Vector3(-0.02, PI, 0.0)
	player_rig.position.y = 0.08
	player_rig.scale = Vector3.ONE
	player_rig.rotation = Vector3.ZERO
	
	if anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle", 0.12)
		
	# Starter ignition sound & engine rumble
	SoundManager.play_car_crash(self)
	_car_engine_player = SoundManager.play_car_engine(self)
	camera_shake_time = max(camera_shake_time, 0.25)
	LandingImpactEffect.spawn(self, $Player.global_position)
	
	# Update HUD countdown
	if btn_skill:
		btn_skill.disabled = false
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % BUILDER_SKILL_DURATION
	if lbl_skill:
		lbl_skill.text = "🚗 15.0s"

func _exit_builder_car() -> void:
	if not is_builder_driving:
		return
	is_builder_driving = false
	
	if _car_engine_player and is_instance_valid(_car_engine_player):
		_car_engine_player.stop()
		_car_engine_player.queue_free()
		_car_engine_player = null
		
	if builder_car_node and is_instance_valid(builder_car_node):
		LandingImpactEffect.spawn(self, builder_car_node.global_position)
		SoundManager.play_landing_impact(self)
		camera_shake_time = max(camera_shake_time, 0.18)
		var car_to_free = builder_car_node
		builder_car_node = null
		var exit_tween = create_tween().set_parallel(true)
		exit_tween.tween_property(car_to_free, "position:z", car_to_free.position.z - 7.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		exit_tween.tween_property(car_to_free, "scale", Vector3.ZERO, 0.45)
		exit_tween.chain().tween_callback(car_to_free.queue_free)
		
	var char_model = player_rig.get_node_or_null("Model")
	if char_model:
		var model_drop = create_tween().set_parallel(true)
		model_drop.tween_property(char_model, "position", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		model_drop.tween_property(char_model, "scale", Vector3.ONE, 0.22)
		model_drop.tween_property(char_model, "rotation", Vector3(0, PI, 0), 0.22)
		model_drop.chain().tween_callback(func():
			char_model.position = Vector3.ZERO
			char_model.scale = Vector3.ONE
			char_model.rotation = Vector3(0, PI, 0)
			if anim_player and anim_player.has_animation("run"):
				anim_player.play(_run_anim_name(), 0.12)
				anim_player.speed_scale = 1.02
		)
	player_rig.position.y = 0.08
	player_rig.scale = Vector3.ONE
	player_rig.rotation = Vector3.ZERO
	
	# 40-second cooldown
	skill_cooldown_timer = BUILDER_SKILL_COOLDOWN
	if btn_skill:
		btn_skill.disabled = true
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % BUILDER_SKILL_COOLDOWN
	if lbl_skill:
		lbl_skill.text = "MOBIL [E]"

func _trigger_king_flight_skill() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory or is_king_flying:
		return
		
	is_king_flying = true
	king_lightning_charges = KING_TOTAL_STRIKES
	king_flight_time = 0.0
	king_strike_cooldown = 0.2
	_king_cast_pitch = 0.0
	
	# High voltage audio cue
	SoundManager.play_lightning_charge(self)
	
	# Ground liftoff impact
	LandingImpactEffect.spawn(self, player_rig.global_position)
	camera_shake_time = max(camera_shake_time, 0.16)
	
	# Stash axe in right hand so King uses bare hands for lightning
	if right_hand:
		right_hand.visible = false
		
	# Float animation
	if anim_player:
		for h_anim in ["idle_neutral", "idle"]:
			if anim_player.has_animation(h_anim):
				anim_player.play(h_anim, 0.25)
				break
				
	# Electric spark aura
	_setup_king_aura()
	
	# Update HUD charges & 15s flight duration
	if btn_skill:
		btn_skill.disabled = false
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % KING_MAX_FLIGHT_DURATION
	if lbl_skill:
		lbl_skill.text = "⚡ 5/5"

func _fire_king_lightning_strike() -> void:
	if not is_king_flying or is_game_over or is_paused or is_victory:
		return
	if king_strike_cooldown > 0.0 or king_lightning_charges <= 0:
		return
		
	king_strike_cooldown = 0.20
	king_lightning_charges -= 1
	_king_cast_pitch = deg_to_rad(14.0)
	
	# Play crisp high-impact lightning sound effect immediately on click
	SoundManager.play_lightning(self)
	
	# Update HUD charges
	if lbl_skill:
		lbl_skill.text = "⚡ %d/5" % king_lightning_charges
		
	# Target nearest zombie or ground ahead
	var target_enemy = _find_nearest_lightning_target()
	var target_pos: Vector3
	if target_enemy:
		target_pos = target_enemy.global_position
	else:
		target_pos = Vector3(player_rig.global_position.x, 0.0, player_rig.global_position.z - 10.0)
		
	if _boss_alive():
		target_pos = boss_target.global_position
		_hit_boss("lightning")
	# Spawn lightning VFX + camera shake
	LightningStrikeEffect.spawn(self, target_pos)
	camera_shake_time = max(camera_shake_time, 0.22)
	
	# Hand spark burst on casting
	_spawn_king_hand_cast_sparks()
	
	# Eliminate zombies in blast AoE (2.6m radius)
	_blast_lightning_aoe(target_pos, 2.6)
	
	# After 5 strikes, descend back
	if king_lightning_charges <= 0:
		get_tree().create_timer(0.32).timeout.connect(func():
			if is_king_flying and not is_game_over and not is_victory:
				_land_king()
		)

func _find_nearest_lightning_target() -> Node3D:
	var nearest: Node3D = null
	var min_dist: float = 9999.0
	var player_pos = player_rig.global_position
	
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		var dz = en.global_position.z - player_pos.z
		if dz >= 0.5 or dz < -28.0:
			continue
		var dist = player_pos.distance_to(en.global_position)
		if dist < min_dist:
			min_dist = dist
			nearest = en
	return nearest

func _blast_lightning_aoe(center: Vector3, radius: float) -> void:
	var hit_count = 0
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		var dist = Vector2(en.global_position.x - center.x, en.global_position.z - center.z).length()
		if dist <= radius:
			_lightning_hit_enemy(en)
			hit_count += 1
	if hit_count > 0:
		_trigger_kill_notification()

func _lightning_hit_enemy(enemy: Node3D) -> void:
	if enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 1.1, 0.0))
	
	var data: Dictionary = enemy_data.get(enemy, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
		if ap.has_animation(death_anim):
			ap.play(death_anim, 0.05)
			ap.speed_scale = 1.8
			
	_add_score(150)
	if score_label:
		score_label.text = str(score)
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
		
	var tween = create_tween().set_parallel(true)
	tween.tween_property(enemy, "position:y", 2.2, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(enemy, "position:z", enemy.position.z - 4.5, 0.38)
	tween.tween_property(enemy, "rotation:y", enemy.rotation.y + PI * 3.0, 0.38)
	tween.tween_property(enemy, "rotation:x", deg_to_rad(-45.0), 0.38)
	tween.tween_property(enemy, "scale", Vector3.ZERO, 0.25).set_delay(0.12)
	
	await tween.finished
	_recycle_enemy(enemy)

func _setup_king_aura() -> void:
	if king_aura_node and is_instance_valid(king_aura_node):
		king_aura_node.queue_free()
		
	var aura = Node3D.new()
	aura.name = "KingAura"
	player_rig.add_child(aura)
	king_aura_node = aura
	
	# Electric spark aura
	var parts = CPUParticles3D.new()
	parts.amount = 22
	parts.lifetime = 0.4
	parts.explosiveness = 0.2
	parts.randomness = 0.6
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = 0.8
	parts.direction = Vector3(0, 1, 0)
	parts.spread = 180.0
	parts.gravity = Vector3(0, 0, 0)
	parts.initial_velocity_min = 0.6
	parts.initial_velocity_max = 2.0
	
	var sm = SphereMesh.new()
	sm.radius = 0.026
	sm.height = 0.052
	sm.radial_segments = 4
	sm.rings = 3
	var smat = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.88, 0.28, 0.95)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = smat
	parts.mesh = sm
	parts.position = Vector3(0, 1.2, 0)
	aura.add_child(parts)
	
	# Cyan arcs
	var parts_cyan = CPUParticles3D.new()
	parts_cyan.amount = 16
	parts_cyan.lifetime = 0.35
	parts_cyan.explosiveness = 0.3
	parts_cyan.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts_cyan.emission_sphere_radius = 0.6
	parts_cyan.direction = Vector3(0, 1, 0)
	parts_cyan.gravity = Vector3(0, 0, 0)
	parts_cyan.initial_velocity_min = 0.5
	parts_cyan.initial_velocity_max = 1.6
	
	var sm_c = SphereMesh.new()
	sm_c.radius = 0.022
	sm_c.height = 0.044
	sm_c.radial_segments = 4
	sm_c.rings = 3
	var smat_c = StandardMaterial3D.new()
	smat_c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat_c.albedo_color = Color(0.3, 0.88, 1.0, 0.9)
	smat_c.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm_c.material = smat_c
	parts_cyan.mesh = sm_c
	parts_cyan.position = Vector3(0, 1.35, 0)
	aura.add_child(parts_cyan)
	
	# Light
	var aura_light = OmniLight3D.new()
	aura_light.light_color = Color(1.0, 0.86, 0.35)
	aura_light.light_energy = 2.5
	aura_light.omni_range = 4.8
	aura_light.position = Vector3(0, 1.2, 0)
	aura.add_child(aura_light)

func _spawn_king_hand_cast_sparks() -> void:
	var sparks = CPUParticles3D.new()
	sparks.amount = 16
	sparks.lifetime = 0.22
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.direction = Vector3(0, -0.6, -1.0)
	sparks.spread = 65.0
	sparks.gravity = Vector3(0, -4.0, 0)
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = 5.5
	
	var sm = SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.4, 0.9, 1.0)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = mat
	sparks.mesh = sm
	sparks.position = player_rig.position + Vector3(0.25, 1.1, -0.5)
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(0.3).timeout.connect(sparks.queue_free)

func _land_king() -> void:
	if not is_king_flying:
		return
	is_king_flying = false
	
	if king_aura_node and is_instance_valid(king_aura_node):
		king_aura_node.queue_free()
		king_aura_node = null
		
	var land_tween = create_tween().set_parallel(false)
	land_tween.tween_property(player_rig, "position:y", 0.08, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	land_tween.tween_callback(func():
		LandingImpactEffect.spawn(self, player_rig.global_position)
		SoundManager.play_landing_impact(self)
		camera_shake_time = max(camera_shake_time, 0.22)
		
		# Restore axe in King's hand!
		if right_hand:
			right_hand.visible = true
			
		player_rig.rotation.x = 0.0
		if contact_shadow:
			contact_shadow.scale = Vector3.ONE
			contact_shadow.transparency = 0.0
			
		if anim_player and anim_player.has_animation("run"):
			anim_player.play(_run_anim_name(), 0.12)
			anim_player.speed_scale = 1.02
			
		# Initiate 40-second cooldown
		skill_cooldown_timer = KING_SKILL_COOLDOWN
		if btn_skill:
			btn_skill.disabled = true
		if skill_cooldown_bar:
			skill_cooldown_bar.visible = true
			skill_cooldown_bar.value = 100.0
		if skill_cooldown_label:
			skill_cooldown_label.visible = true
			skill_cooldown_label.text = "%.1fs" % KING_SKILL_COOLDOWN
		if lbl_skill:
			lbl_skill.text = "PETIR [E]"
	)

func _trigger_laser_skill() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory:
		return
		
	skill_cooldown_timer = SKILL_COOLDOWN
	if btn_skill:
		btn_skill.disabled = true
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % SKILL_COOLDOWN
		
	# Auto-aim: find nearest active enemy ahead
	var target_enemy: Node3D = _find_nearest_laser_target()
	if _boss_in_line(LASER_MAX_RANGE, 1.2, 0.05):
		var beam_eyes: Array[Vector3] = _get_player_eye_positions()
		EyeLaserEffect.create_laser(self, beam_eyes[0], beam_eyes[1], boss_target.global_position + Vector3(0, boss_target.aim_height, 0), null)
		SoundManager.play_laser(self)
		camera_shake_time = max(camera_shake_time, 0.16)
		_hit_boss("laser")
		return
	
	# Determine player eye origins
	var eye_positions = _get_player_eye_positions()
	var left_eye: Vector3 = eye_positions[0]
	var right_eye: Vector3 = eye_positions[1]
	
	var target_pos: Vector3
	if target_enemy:
		# Lock aim onto upper chest / head of zombie
		target_pos = target_enemy.global_position + Vector3(0.0, 1.25, 0.0)
	else:
		# No enemy within range - shoot focused laser forward (12.0m)
		var forward_dir = -player_rig.global_transform.basis.z.normalized()
		target_pos = (left_eye + right_eye) * 0.5 + forward_dir * 12.0 + Vector3(0.0, -0.1, 0.0)
		
	# Spawn dual laser beam effect from player's eyes
	EyeLaserEffect.create_laser(self, left_eye, right_eye, target_pos, target_enemy)
	SoundManager.play_laser(self)
	camera_shake_time = max(camera_shake_time, 0.16)
	
	# If an enemy was locked on, eliminate it
	if target_enemy:
		_laser_hit_enemy(target_enemy)

func _find_nearest_laser_target() -> Node3D:
	var nearest_enemy: Node3D = null
	var min_dist: float = 9999.0
	var player_pos = player_rig.global_position
	
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		var dz = en.global_position.z - player_pos.z
		# Only target active enemies in front within laser range (8.0m)
		if dz >= -0.2 or dz < -LASER_MAX_RANGE:
			continue
		var dist = player_pos.distance_to(en.global_position)
		if dist < min_dist:
			min_dist = dist
			nearest_enemy = en
			
	return nearest_enemy

func _get_player_eye_positions() -> Array[Vector3]:
	var skel: Skeleton3D = $Player/Model.find_child("Skeleton3D", true, false)
	var head_pos: Vector3 = player_rig.global_position + Vector3(0.0, 1.66, 0.0)
	var forward: Vector3 = -player_rig.global_transform.basis.z.normalized()
	var right: Vector3 = player_rig.global_transform.basis.x.normalized()
	var up: Vector3 = player_rig.global_transform.basis.y.normalized()
	
	if skel:
		var head_bone = skel.find_bone("Head")
		if head_bone != -1:
			head_pos = skel.global_transform * skel.get_bone_global_pose(head_bone).origin
	
	var eye_height_offset = up * 0.04
	var eye_forward_offset = forward * 0.12
	var eye_side_offset = right * 0.055
	
	var left_eye = head_pos - eye_side_offset + eye_height_offset + eye_forward_offset
	var right_eye = head_pos + eye_side_offset + eye_height_offset + eye_forward_offset
	return [left_eye, right_eye]

func _laser_hit_enemy(enemy: Node3D) -> void:
	if enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	_trigger_kill_notification()
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 1.25, 0.0))
	camera_shake_time = max(camera_shake_time, 0.14)
	
	var data: Dictionary = enemy_data.get(enemy, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
		if ap.has_animation(death_anim):
			ap.play(death_anim, 0.08)
			ap.speed_scale = 1.6
	
	_add_score(100)
	if score_label:
		score_label.text = str(score)
		
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
		
	var tween = create_tween().set_parallel(true)
	tween.tween_property(enemy, "position:y", 1.4, 0.28).set_delay(0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(enemy, "position:z", enemy.position.z - 3.2, 0.35).set_delay(0.12)
	tween.tween_property(enemy, "rotation:y", enemy.rotation.y + PI * 2.5, 0.35).set_delay(0.12)
	tween.tween_property(enemy, "scale", Vector3.ZERO, 0.25).set_delay(0.18)
	
	await tween.finished
	_recycle_enemy(enemy)

func _init_enemy_traits(en: Node3D, data: Dictionary) -> void:
	var bias: float = 1.0
	if en.position.x > 0.4:
		bias = -1.0
	elif en.position.x < -0.4:
		bias = 1.0
	else:
		bias = -1.0 if randf() < 0.5 else 1.0
		
	data["diagonal_bias"] = bias
	# Target offset relative to player: allows natural diagonal crossing approach ("arah serong")
	data["target_offset_x"] = bias * randf_range(0.35, 0.75)
	data["lateral_vel"] = 0.0
	# Zombies recycled later in the run are faster and track the player more tightly
	var d_mult: float = (1.0 + difficulty * 0.5) * zombie_speed_mult
	data["max_lateral_speed"] = randf_range(1.15, 1.45) * (1.0 + difficulty * 0.35)
	data["reaction_rate"] = randf_range(2.0, 2.8) * (1.0 + difficulty * 0.4) # Organic reaction lag: doesn't snap instantly when player dodges
	data["sway_speed"] = randf_range(1.8, 2.6)
	data["sway_phase"] = randf_range(0.0, PI * 2.0)
	data["walk_speed"] = randf_range(0.7, 0.95) * d_mult
	data["run_speed"] = randf_range(1.5, 1.8) * d_mult
	data["turn_speed"] = randf_range(4.5, 5.8)

func _setup_enemy(en: Node3D) -> void:
	var ap: AnimationPlayer = en.find_child("AnimationPlayer", true, false)
	if ap:
		# Ensure movement, attack and idle animations loop seamlessly
		for anim_name in [
			"Walk", "CharacterArmature|Walk",
			"Run", "CharacterArmature|Run",
			"Run_Attack", "CharacterArmature|Run_Attack",
			"Punch", "CharacterArmature|Punch",
			"Idle", "CharacterArmature|Idle"
		]:
			if ap.has_animation(anim_name):
				ap.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		
		var idle_name = "Idle" if ap.has_animation("Idle") else "CharacterArmature|Idle"
		if ap.has_animation(idle_name):
			ap.play(idle_name)
	
	var data: Dictionary = {
		"anim_player": ap,
		"state": "idle",
		"attack_timer": 0.0,
		"has_alerted": false,
		"hp": enemy_max_hp
	}
	_init_enemy_traits(en, data)
	enemy_data[en] = data
	if zombie_hard_hats:
		_attach_hard_hat(en)

func _on_player_hit_by_enemy(_en: Node3D) -> void:
	if is_king_flying or is_builder_driving or is_shield_active or is_stealth_active or player_hurt_cooldown > 0.0 or is_game_over or is_victory:
		return
	player_hurt_cooldown = 0.95
	camera_shake_time = 0.25
	SoundManager.play_player_hurt(self)
	
	# Decrement health: player takes 1 hit (10 hits to die)
	current_hp = max(0, current_hp - enemy_contact_damage)
	_update_health_bar(true)
	
	# Score penalty on hit
	_add_score(-50)
	if score_label:
		score_label.text = str(score)
		
	# Red flash on player light
	if player_light:
		player_light.light_color = Color(1.0, 0.2, 0.2)
		var tween = create_tween()
		tween.tween_property(player_light, "light_color", Color(1.0, 0.95, 0.85), 0.35)
		
	# Check for player death (10 hits taken)
	if current_hp <= 0:
		_trigger_game_over()
		return
		
	# Punk hurt reaction stagger
	if anim_player and anim_player.has_animation("hitrecieve") and not is_attacking:
		anim_player.play("hitrecieve", 0.08)
		anim_player.speed_scale = 1.6
		await get_tree().create_timer(0.28).timeout
		if not is_attacking and anim_player and anim_player.has_animation("run") and not is_victory and not is_game_over:
			anim_player.play(_run_anim_name(), 0.15)
			anim_player.speed_scale = 1.15

const PASS_FADE_START: float = 0.4 # m behind the player: still close enough to read as "just missed"
const PASS_FADE_END: float = 1.8

# Level 4 robots (1.5x a zombie's height) shrink away once they are behind the player, so they never
# fill the camera between it and the player. (Per-object transparency does nothing in the
# Compatibility renderer.) Normal zombies just run off the bottom of the screen as before.
func _fade_passed_enemy(en: Node3D, data: Dictionary, dz: float) -> void:
	var robot = en.get_node_or_null("L4Robot")
	if robot == null:
		return
	var t: float = clampf((dz - PASS_FADE_START) / (PASS_FADE_END - PASS_FADE_START), 0.0, 1.0)
	if t <= 0.0 and not data.get("fading", false):
		return
	data["fading"] = true
	robot.scale = Vector3.ONE * maxf((1.0 - t) * (1.0 - t), 0.001) # shrinks fast at first: clears the view sooner
	if t >= 1.0:
		data["faded"] = true

func _recycle_enemy(en: Node3D) -> void:
	var data: Dictionary = enemy_data.get(en, {})
	if data.get("fading", false):
		var robot = en.get_node_or_null("L4Robot")
		if robot:
			robot.scale = Vector3.ONE
		data["fading"] = false
		data["faded"] = false
	data["state"] = "idle"
	data["has_alerted"] = false
	data["attack_timer"] = 0.0
	en.remove_meta("is_hit")
	en.scale = Vector3.ONE * zombie_base_scale
	data["hp"] = enemy_max_hp
	en.position.y = 0.0
	# Respawn closer as difficulty rises so zombies come back more often.
	# Try a few spots so it doesn't reappear on top of another zombie.
	for attempt in 8:
		en.position.z = -randf_range(lerpf(55.0, 38.0, difficulty), lerpf(80.0, 58.0, difficulty))
		en.position.x = lane_positions.pick_random()
		if not _zombie_spot_taken(en):
			break
	en.rotation.y = 0.0
	en.rotation.z = 0.0
	_init_enemy_traits(en, data)
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var idle_name = "Idle" if ap.has_animation("Idle") else "CharacterArmature|Idle"
		if ap.has_animation(idle_name):
			ap.play(idle_name)

func _get_obstacle_extents(obs: Node3D) -> Vector2:
	if "Barrier" in obs.name:
		return Vector2(0.95, 0.35)
	elif "Log" in obs.name:
		return Vector2(0.95, 0.34) # fallen log across a lane
	elif "Stump" in obs.name:
		return Vector2(0.42, 0.42)
	elif "Rock" in obs.name:
		return Vector2(0.62, 0.5)
	elif "Fence" in obs.name:
		return Vector2(0.95, 0.31) # metal crowd fence, ~1.9 m wide x 0.6 m deep
	elif "Cone" in obs.name or "RoadCone" in obs.name:
		return Vector2(0.25, 0.25)
	return Vector2(0.5, 0.4)

func _resolve_player_obstacle_collisions() -> void:
	if arena_mode:
		return # obstacles are hidden in the boss arena
	# While King is flying in aerial mode, ground obstacles are completely ignored
	if is_king_flying:
		return
	if is_builder_driving:
		_check_car_obstacle_crush()
		return
	# The player's body is an ellipse (shoulders wider than chest-to-back); obstacles are their real
	# shape - round ones (cones, barrels, stumps, rocks) as circles, long ones (barriers, fences, logs,
	# crates) as boxes - slightly inside the visible model, so a hit only counts on real contact.
	for obs in obstacle_nodes:
		if not is_instance_valid(obs) or obs.has_meta("player_hit"):
			continue # an obstacle that already hit the player lets them through (no double hits)
		var c := Vector2(obs.position.x, obs.position.z)
		if _collide_player_with(_obstacle_shape(obs), c) == "hit":
			# Head-on: the player ran into it. One hit, the obstacle is knocked aside and lets the
			# player pass - no teleport across it (that used to drop players into the next obstacle).
			obs.set_meta("player_hit", true)
			steer_velocity = 0.0
			_on_player_hit_obstacle(obs)
			var wobble := create_tween()
			wobble.tween_property(obs, "rotation:z", 0.28 * (1.0 if lane_x < c.x else -1.0), 0.08)
			wobble.tween_property(obs, "rotation:z", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Fallen crane beams too, right after steering (not only when the beams move)
	for h in beam_hazards.duplicate():
		if h["state"] == "down":
			_beam_block_player(h)

const PLAYER_HALF_X := 0.26 # shoulder half-width
const PLAYER_HALF_Z := 0.2  # chest-to-back half-depth

# Where the player's body touches a shape centred at c (x = lane, y = road z), with the player at
# lane px, z = 0: the offset from the shape's closest point to the player, scaled to the player's
# ellipse. Length below 1 means touching; x is the sideways part, y the front/back part.
func _player_contact(shape: Dictionary, c: Vector2, px: float) -> Vector2:
	var p := Vector2(px, 0.0)
	var closest: Vector2
	if shape["round"]:
		closest = c + (p - c).limit_length(shape["r"])
	else:
		closest = Vector2(clampf(p.x, c.x - shape["hx"], c.x + shape["hx"]), clampf(p.y, c.y - shape["hz"], c.y + shape["hz"]))
	var q := p - closest
	return Vector2(q.x / PLAYER_HALF_X, q.y / PLAYER_HALF_Z)

# Player vs one solid shape. Returns "" (apart), "wall" or "hit".
#   - touching with the flank (steered into it, or only clipped its edge): it is a wall - the player
#     slides out to its exact edge, no damage
#   - touching with the front (it is right ahead): a hit. Also when the road edge leaves no room
#     to slide past - the player is never thrown across to the other side.
func _collide_player_with(shape: Dictionary, c: Vector2) -> String:
	var n := _player_contact(shape, c, lane_x)
	if n.length_squared() >= 1.0:
		return ""
	if n == Vector2.ZERO or absf(n.y) > absf(n.x):
		return "hit"
	var side: float = signf(n.x)
	var half_w: float = shape["r"] if shape["round"] else shape["hx"]
	var inside: float = lane_x
	var outside: float = clampf(c.x + side * (half_w + PLAYER_HALF_X + 0.002), -max_lane, max_lane)
	if _player_contact(shape, c, outside).length_squared() < 1.0:
		return "hit"
	for i in 10: # find the edge: the smallest sideways step that clears it
		var mid: float = (inside + outside) * 0.5
		if _player_contact(shape, c, mid).length_squared() < 1.0:
			inside = mid
		else:
			outside = mid
	lane_x = outside
	player_rig.position.x = lane_x
	steer_velocity = minf(steer_velocity, 0.0) if side < 0.0 else maxf(steer_velocity, 0.0)
	return "wall"

# Collision shape of an obstacle: its measured footprint, a touch inside the model
func _obstacle_shape(obs: Node3D) -> Dictionary:
	var ext: Vector2 = _get_obstacle_extents(obs)
	var n := String(obs.name)
	var round_shape := ("Cone" in n or "Stump" in n or "Barrel" in n or "Rock" in n) and not ("Crates" in n)
	if round_shape:
		return {"round": true, "r": minf(ext.x, ext.y) * 0.92, "hx": 0.0, "hz": 0.0}
	return {"round": false, "r": 0.0, "hx": ext.x * 0.95, "hz": ext.y * 0.9}

func _check_car_obstacle_crush() -> void:
	for obs in obstacle_nodes:
		if not is_instance_valid(obs):
			continue
		if obs.has_meta("is_smashed"):
			continue
		var ext: Vector2 = _get_obstacle_extents(obs)
		var car_half_w: float = 1.35 + ext.x
		var car_fwd_z: float = -2.6 - ext.y
		var car_rear_z: float = 1.8 + ext.y
		
		var dx: float = lane_x - obs.position.x
		var dz: float = 0.0 - obs.position.z
		
		if dz >= car_fwd_z and dz <= car_rear_z and abs(dx) <= car_half_w:
			_smash_obstacle_with_car(obs)

func _smash_obstacle_with_car(obs: Node3D) -> void:
	if not is_instance_valid(obs) or obs.has_meta("is_smashed"):
		return
	obs.set_meta("is_smashed", true)
	
	camera_shake_time = max(camera_shake_time, 0.22)
	SoundManager.play_car_crash(self)
	if builder_car_node and is_instance_valid(builder_car_node):
		builder_car_node.trigger_impact_fx()
	LandingImpactEffect.spawn(self, obs.global_position)
	
	_add_score(50)
	if score_label:
		score_label.text = str(score)
		
	var smash_tween = create_tween().set_parallel(true)
	smash_tween.tween_property(obs, "position:y", 2.8, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	smash_tween.tween_property(obs, "position:z", obs.position.z - 9.0, 0.45)
	smash_tween.tween_property(obs, "position:x", obs.position.x + randf_range(-1.8, 1.8), 0.45)
	smash_tween.tween_property(obs, "rotation:x", obs.rotation.x + PI * 2.5, 0.45)
	smash_tween.tween_property(obs, "rotation:z", obs.rotation.z + PI * 2.0, 0.45)
	smash_tween.tween_property(obs, "scale", Vector3.ZERO, 0.45)
	smash_tween.chain().tween_callback(func():
		if is_instance_valid(obs):
			obs.remove_meta("is_smashed")
			obs.position.y = 0.0
			_place_obstacle_ahead(obs)
			obs.rotation = Vector3.ZERO
			obs.scale = Vector3.ONE
	)

func _ram_kill_enemy(enemy: Node3D) -> void:
	if not is_instance_valid(enemy) or enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	
	_trigger_kill_notification()
	
	camera_shake_time = max(camera_shake_time, 0.25)
	SoundManager.play_hit(self)
	SoundManager.play_car_crash(self)
	if builder_car_node and is_instance_valid(builder_car_node):
		builder_car_node.trigger_impact_fx()
	LandingImpactEffect.spawn(self, enemy.global_position)
	
	_add_score(100)
	if score_label:
		score_label.text = str(score)
		
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
		
	var ram_tween = create_tween().set_parallel(true)
	ram_tween.tween_property(enemy, "position:y", 3.2, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ram_tween.tween_property(enemy, "position:z", enemy.position.z - 15.0, 0.45)
	ram_tween.tween_property(enemy, "position:x", enemy.position.x + randf_range(-2.5, 2.5), 0.45)
	ram_tween.tween_property(enemy, "rotation:x", enemy.rotation.x + PI * 4.0, 0.45)
	ram_tween.tween_property(enemy, "rotation:y", enemy.rotation.y + PI * 3.0, 0.45)
	ram_tween.tween_property(enemy, "scale", Vector3.ZERO, 0.45)
	ram_tween.chain().tween_callback(func():
		_recycle_enemy(enemy)
	)

func _on_player_hit_obstacle(_obs: Node3D) -> void:
	if is_king_flying or is_builder_driving or is_shield_active or player_hurt_cooldown > 0.0 or is_game_over or is_victory:
		return
	player_hurt_cooldown = 0.85
	camera_shake_time = 0.22
	SoundManager.play_player_hurt(self)
	
	# Obstacle collision hit
	current_hp = max(0, current_hp - 1)
	_update_health_bar(true)
	
	_add_score(-30)
	if score_label:
		score_label.text = str(score)
		
	# Red flash on player light
	if player_light:
		player_light.light_color = Color(1.0, 0.25, 0.25)
		var tween = create_tween()
		tween.tween_property(player_light, "light_color", Color(1.0, 0.95, 0.85), 0.35)
		
	if current_hp <= 0:
		_trigger_game_over()
		return
		
	# Punk stumble reaction
	if anim_player and anim_player.has_animation("hitrecieve") and not is_attacking:
		anim_player.play("hitrecieve", 0.08)
		anim_player.speed_scale = 1.6
		await get_tree().create_timer(0.25).timeout
		if not is_attacking and anim_player and anim_player.has_animation("run") and not is_victory and not is_game_over:
			anim_player.play(_run_anim_name(), 0.15)
			anim_player.speed_scale = 1.15

func _get_realistic_hp_color(ratio: float) -> Color:
	# Continuous realistic gradient from Emerald Green -> Spring Lime -> Golden Amber -> Warning Orange -> Crimson Red
	if ratio >= 0.70:
		var t: float = (ratio - 0.70) / 0.30
		return Color(0.45, 0.86, 0.22).lerp(Color(0.18, 0.88, 0.38), t)
	elif ratio >= 0.40:
		var t: float = (ratio - 0.40) / 0.30
		return Color(0.92, 0.68, 0.14).lerp(Color(0.45, 0.86, 0.22), t)
	elif ratio >= 0.20:
		var t: float = (ratio - 0.20) / 0.20
		return Color(0.92, 0.32, 0.14).lerp(Color(0.92, 0.68, 0.14), t)
	else:
		var t: float = ratio / 0.20
		return Color(0.85, 0.12, 0.12).lerp(Color(0.92, 0.32, 0.14), t)

func _update_health_bar(is_hit: bool = false) -> void:
	var clamped_hp: int = clampi(current_hp, 0, max_hp)
	var ratio: float = float(clamped_hp) / float(max_hp)
	var target_col: Color = _get_realistic_hp_color(ratio)
	
	if hp_value_label:
		hp_value_label.text = "%d / %d" % [clamped_hp, max_hp]
		hp_value_label.modulate = target_col.lerp(Color.WHITE, 0.45)
		
	if hp_title_label:
		hp_title_label.modulate = target_col
		
	if hp_status_label:
		if clamped_hp >= 8:
			hp_status_label.text = "EXCELLENT"
		elif clamped_hp >= 6:
			hp_status_label.text = "GOOD"
		elif clamped_hp >= 4:
			hp_status_label.text = "CAUTION"
		elif clamped_hp >= 2:
			hp_status_label.text = "DANGER"
		elif clamped_hp == 1:
			hp_status_label.text = "CRITICAL"
		else:
			hp_status_label.text = "DECEASED"
		hp_status_label.modulate = target_col
		
	# Update bar tint color
	if hp_main_bar:
		if hp_main_bar is TextureProgressBar:
			hp_main_bar.tint_progress = target_col
		elif hp_main_bar is ProgressBar:
			if not _hp_fill_style:
				var fill_style = hp_main_bar.get_theme_stylebox("fill")
				if fill_style is StyleBoxFlat:
					_hp_fill_style = fill_style.duplicate()
					hp_main_bar.add_theme_stylebox_override("fill", _hp_fill_style)
			if _hp_fill_style:
				_hp_fill_style.bg_color = target_col

	# Animate main bar value smoothly
	if _hp_main_tween and _hp_main_tween.is_valid():
		_hp_main_tween.kill()
	if hp_main_bar:
		if is_hit:
			_hp_main_tween = create_tween()
			_hp_main_tween.tween_property(hp_main_bar, "value", float(clamped_hp), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			hp_main_bar.value = float(clamped_hp)
		
	# Ghost bar lagging damage effect (hallmark of AAA combat games)
	if is_hit and hp_ghost_bar:
		if _hp_ghost_tween and _hp_ghost_tween.is_valid():
			_hp_ghost_tween.kill()
		_hp_ghost_tween = create_tween()
		_hp_ghost_tween.tween_interval(0.18)
		_hp_ghost_tween.tween_property(hp_ghost_bar, "value", float(clamped_hp), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif hp_ghost_bar:
		hp_ghost_bar.value = float(clamped_hp)
		
	# Container tactical hit impact jolt
	if health_container:
			
		if is_hit:
			var tw = create_tween().set_parallel(true)
			health_container.scale = Vector2(1.08, 1.08)
			tw.tween_property(health_container, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_attacking = false
	steer_velocity = 0.0
	_end_swat_shield(false)
	_end_agent_stealth(false)
	if is_using_drill and active_weapon_node and active_weapon_node.has_method("stop_drilling"):
		active_weapon_node.stop_drilling()
		
	if is_builder_driving:
		is_builder_driving = false
		if _car_engine_player and is_instance_valid(_car_engine_player):
			_car_engine_player.stop()
			_car_engine_player.queue_free()
			_car_engine_player = null
		if builder_car_node and is_instance_valid(builder_car_node):
			builder_car_node.queue_free()
			builder_car_node = null
		player_rig.position = Vector3(0.0, 0.08, 0.0)
		player_rig.scale = Vector3.ONE
		player_rig.rotation = Vector3.ZERO
		var char_model = player_rig.get_node_or_null("Model")
		if char_model:
			char_model.position = Vector3.ZERO
			char_model.scale = Vector3.ONE
			char_model.rotation = Vector3(0, PI, 0)
	
	if is_king_flying:
		is_king_flying = false
		if king_aura_node and is_instance_valid(king_aura_node):
			king_aura_node.queue_free()
			king_aura_node = null
		if right_hand:
			right_hand.visible = true
		player_rig.position.y = 0.08
		player_rig.rotation.x = 0.0
		
	SoundManager.play_game_over(self)
	
	if _heartbeat_player and is_instance_valid(_heartbeat_player):
		_heartbeat_player.stop()
	if _vignette_mat:
		_vignette_mat.set_shader_parameter("vignette_intensity", 0.0)
		_vignette_mat.set_shader_parameter("pulse", 0.0)
	
	if controls_cluster:
		controls_cluster.visible = false
	if pause_btn:
		pause_btn.visible = false
	if kill_notification:
		kill_notification.visible = false
		
	# Reset rig pitch/roll/yaw smoothly to flat ground level so player collapses cleanly onto asphalt
	if player_rig:
		var rig_tw = create_tween().set_parallel(true)
		rig_tw.tween_property(player_rig, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rig_tw.tween_property(player_rig, "rotation:x", 0.0, 0.25)
		rig_tw.tween_property(player_rig, "rotation:y", 0.0, 0.25)
		rig_tw.tween_property(player_rig, "rotation:z", 0.0, 0.25)
		
	# Expand and stretch contact shadow to cover the fallen survivor's body
	if contact_shadow:
		var shadow_tw = create_tween().set_parallel(true)
		shadow_tw.tween_property(contact_shadow, "scale", Vector3(1.8, 1.0, 2.4), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		shadow_tw.tween_property(contact_shadow, "position:z", 0.45, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
	# Start Punk character death collapse animation immediately!
	var death_anim: String = ""
	for d in ["death", "Death", "CharacterArmature|Death"]:
		if anim_player and anim_player.has_animation(d):
			death_anim = d
			break
			
	if death_anim != "":
		var anim_res = anim_player.get_animation(death_anim)
		if anim_res:
			anim_res.loop_mode = Animation.LOOP_NONE
		if not anim_player.animation_finished.is_connected(_on_death_animation_finished):
			anim_player.animation_finished.connect(_on_death_animation_finished)
		anim_player.play(death_anim, 0.06)
		anim_player.speed_scale = 1.0
		
	# Animate health container red flash on fatal blow
	if health_container:
		var bar_tw = create_tween()
		bar_tw.tween_property(health_container, "modulate", Color(1.8, 0.2, 0.2, 1.0), 0.15)
		bar_tw.tween_property(health_container, "modulate", Color(0.6, 0.1, 0.1, 0.5), 0.35)
			
	# Dramatic red lighting flash & steady ambient death glow
	if player_light:
		player_light.light_color = Color(1.0, 0.15, 0.15)
		player_light.light_energy = 2.2
		var light_tw = create_tween()
		light_tw.tween_property(player_light, "light_energy", 1.4, 0.8)

	# Camera cinematic death framing: slight jolt then smooth pull-back & elevate to clearly show the fallen survivor
	if camera_node and not free_roam:
		var cam_jolt = create_tween().set_parallel(false)
		cam_jolt.tween_property(camera_node, "position", camera_base_pos + Vector3(0.0, -0.06, 0.08), 0.08)
		cam_jolt.tween_property(camera_node, "position", camera_base_pos + Vector3(0.0, 0.04, -0.04), 0.1)
		
		var cam_cinematic = create_tween().set_parallel(true)
		cam_cinematic.tween_property(camera_node, "position:y", camera_base_pos.y + 0.4, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		cam_cinematic.tween_property(camera_node, "position:z", camera_base_pos.z + 0.8, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		cam_cinematic.tween_property(camera_node, "rotation:x", deg_to_rad(-17.0), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
	# Wait for the collapse animation to complete and let player clearly witness the fallen survivor terkapar
	await get_tree().create_timer(1.85).timeout
	
	# Show Game Over Modal
	if modal_overlay:
		modal_overlay.visible = true
	if game_over_modal:
		var score_txt = game_over_modal.find_child("ScoreTxt", true, false)
		if score_txt:
			score_txt.text = str(score)
		var kills_txt = game_over_modal.find_child("KillsTxt", true, false)
		if kills_txt:
			kills_txt.text = "%dx" % zombie_kills
		var dist_txt = game_over_modal.find_child("DistTxt", true, false)
		if dist_txt:
			dist_txt.text = "%dm" % int(distance_traveled)
		var wave_txt = game_over_modal.find_child("WaveTxt", true, false)
		if wave_txt:
			wave_txt.text = "LEVEL %d" % Levels.current_level
		_flush_profile()
		_show_bp_earned(game_over_modal)
		game_over_modal.visible = true
		game_over_modal.scale = Vector2(0.85, 0.85)
		game_over_modal.modulate.a = 0.0
		var tw = create_tween().set_parallel(true)
		tw.tween_property(game_over_modal, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(game_over_modal, "modulate:a", 1.0, 0.25)

func _on_retry_pressed() -> void:
	SoundManager.play_click(self)
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.3)
	await tween.finished
	get_tree().reload_current_scene()

func _init_heartbeat_envelope() -> void:
	var stream: AudioStreamWAV = SoundManager.SFX_HEARTBEAT
	if not stream or not stream.data:
		return
	var data: PackedByteArray = stream.data
	var sample_count: int = int(data.size() / 4.0) # 16-bit stereo = 4 bytes
	var fps: int = 50
	var samples_per_bucket: int = int(44100.0 / float(fps))
	var bucket_count: int = int(float(sample_count) / float(samples_per_bucket))
	_heartbeat_env.resize(bucket_count)
	var max_val: float = 1.0
	for b in range(bucket_count):
		var peak: float = 0.0
		var start_sample: int = b * samples_per_bucket
		for s in range(0, samples_per_bucket, 2):
			var byte_idx: int = (start_sample + s) * 4
			if byte_idx + 4 <= data.size():
				var val_l: int = data.decode_s16(byte_idx)
				var val_r: int = data.decode_s16(byte_idx + 2)
				var mag: float = float(max(abs(val_l), abs(val_r)))
				if mag > peak:
					peak = mag
		_heartbeat_env[b] = peak
		if peak > max_val:
			max_val = peak
	for b in range(bucket_count):
		_heartbeat_env[b] /= max_val

func _update_low_hp_heartbeat(delta: float) -> void:
	var hp_ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	var is_low: bool = hp_ratio <= 0.35 and not is_game_over and not is_victory and not is_paused
	
	# Manage heartbeat audio playback
	if is_low:
		if _heartbeat_player == null or not is_instance_valid(_heartbeat_player):
			_heartbeat_player = SoundManager.create_heartbeat_player(self)
			if _heartbeat_player:
				_heartbeat_player.finished.connect(func():
					if (float(current_hp) / float(max_hp)) <= 0.35 and not is_game_over and not is_victory:
						_heartbeat_player.play()
				)
				_heartbeat_player.play()
		elif not _heartbeat_player.playing:
			_heartbeat_player.play()
		
		if _heartbeat_player:
			_heartbeat_player.volume_db = lerpf(_heartbeat_player.volume_db, 0.0, delta * 3.5)
	else:
		if _heartbeat_player and is_instance_valid(_heartbeat_player) and _heartbeat_player.playing:
			_heartbeat_player.volume_db = lerpf(_heartbeat_player.volume_db, -60.0, delta * 5.0)
			if _heartbeat_player.volume_db < -42.0:
				_heartbeat_player.stop()

	# Calculate beat intensity from audio playback position
	var raw_pulse: float = 0.0
	if _heartbeat_player and is_instance_valid(_heartbeat_player) and _heartbeat_player.playing and _heartbeat_env.size() > 0:
		var pos: float = _heartbeat_player.get_playback_position()
		var idx: int = int(pos * 50.0) % _heartbeat_env.size()
		raw_pulse = pow(_heartbeat_env[idx], 1.7)
	
	_current_hb_pulse = lerpf(_current_hb_pulse, raw_pulse, delta * 24.0)
	
	# Update visual vignette intensity
	var target_vignette: float = 0.0
	if is_low:
		# Higher intensity as HP drops lower (0.55 at 35% HP up to 1.0 at critical 5% HP)
		target_vignette = clampf(remap(hp_ratio, 0.35, 0.05, 0.55, 1.0), 0.55, 1.0)
	_vignette_intensity = lerpf(_vignette_intensity, target_vignette, delta * 3.5)
	
	if _vignette_mat:
		_vignette_mat.set_shader_parameter("vignette_intensity", _vignette_intensity)
		_vignette_mat.set_shader_parameter("pulse", _current_hb_pulse)

# Adds a kill bonus (positive) or hit penalty (negative) that persists on top of the distance score.
# Penalties can never push the total below zero.
func _add_score(amount: int) -> void:
	var dist_score: int = int(distance_traveled * 3.5)
	bonus_score = maxi(bonus_score + amount, -dist_score)
	score = dist_score + bonus_score

# Ramps up run speed and zombie count the longer the player survives.
func _update_difficulty(delta: float) -> void:
	survival_time += delta
	difficulty = clampf(survival_time / DIFFICULTY_RAMP_TIME, 0.0, 1.0)
	speed = lerpf(BASE_RUN_SPEED, MAX_RUN_SPEED, difficulty)
	
	var target_count: int = BASE_ZOMBIE_COUNT + int(round(difficulty * float(MAX_ZOMBIE_COUNT - BASE_ZOMBIE_COUNT)))
	if enemy_nodes.size() < target_count and not enemies_suspended:
		_spawn_extra_zombie()

# Clones an existing zombie and drops it far up the road as a fresh enemy.
func _spawn_extra_zombie() -> void:
	var template: Node3D = null
	for en in (enemy_nodes if not enemies_suspended else []):
		if is_instance_valid(en):
			template = en
			break
	if template == null:
		return
	var clone: Node3D = template.duplicate() as Node3D
	$StreetTiles/Enemies.add_child(clone)
	enemy_nodes.append(clone)
	_setup_enemy(clone)
	_recycle_enemy(clone)
	# Push it further ahead so it does not pop in right in front of the player
	clone.position.z -= randf_range(5.0, 20.0)

# ---------------------------------------------------------------- SWAT: shotgun

const SHOTGUN_BLAST_EFFECT = preload("res://scripts/shotgun_blast_effect.gd")
const SWAT_RUN_ANIM: String = "CharacterArmature|Run_Shoot"

# The shotgun follows the right hand's position, but its aim is locked straight down the road
# (plus a recoil kick), so it never swings sideways with the arm animation.
func _update_gun_hold() -> void:
	if not is_using_gun or not right_hand or not active_weapon_node or not is_instance_valid(active_weapon_node):
		return
	var kick: float = 0.0
	if is_attacking:
		kick = maxf(0.0, 1.0 - attack_timer / 0.18)
	var kick_deg: float = 20.0 if is_using_shotgun else 12.0
	var aim := Basis.from_euler(Vector3(deg_to_rad(3.0 + kick_deg * kick), player_rig.global_rotation.y, 0.0))
	active_weapon_node.global_transform = Transform3D(aim, right_hand.global_position + aim * Vector3(0.0, -0.02, 0.06 * kick))

func _fire_shotgun() -> void:
	var forward: Vector3 = _aim_forward()
	var muzzle: Vector3 = player_rig.global_position + Vector3(0.12, 1.05, -0.7)
	if active_weapon_node and is_instance_valid(active_weapon_node):
		muzzle = active_weapon_node.to_global(Vector3(0.0, 0.068, -0.7))
	SHOTGUN_BLAST_EFFECT.spawn(self, muzzle, forward, SHOTGUN_RANGE)
	SoundManager.play_shotgun(self)
	camera_shake_time = max(camera_shake_time, 0.12)
	
	# Pellets hit every zombie inside a cone that widens with distance
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		var dz: float = en.global_position.z - player_rig.global_position.z
		var dx: float = abs(en.global_position.x - player_rig.global_position.x)
		if dz <= 0.4 and dz >= -SHOTGUN_RANGE and dx <= 0.6 + abs(dz) * 0.12:
			_slash_enemy(en)
	
	_try_hit_boss_ranged(SHOTGUN_RANGE, 0.6, 0.12)
	# Rack the pump shortly after the blast
	get_tree().create_timer(0.28).timeout.connect(func():
		if is_instance_valid(self) and not is_game_over:
			SoundManager.play_shotgun_pump(self)
	)

func _process_gun_attack_logic(delta: float) -> void:
	attack_timer += delta
	if attack_timer >= (SHOTGUN_ATTACK_DURATION if is_using_shotgun else PISTOL_ATTACK_DURATION):
		is_attacking = false
		attack_timer = 0.0
		_attack_hit_target = false
		if anim_player and anim_player.has_animation("run"):
			anim_player.play(_run_anim_name(), 0.12)
			anim_player.speed_scale = 1.02

func _process_gun_posture() -> void:
	# Sharp recoil kick that settles back within ~0.2s
	var kick: float = maxf(0.0, 1.0 - attack_timer / 0.2)
	kick = kick * kick
	player_rig.position.y = 0.08
	player_rig.position.z = 0.07 * kick
	player_rig.rotation.x = deg_to_rad(3.5) - deg_to_rad(7.0) * kick
	player_rig.rotation.y = current_steer_yaw
	player_rig.rotation.z = current_steer_roll

# ---------------------------------------------------------------- SWAT: riot shield skill

func _trigger_swat_shield_skill() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory or is_shield_active:
		return
	is_shield_active = true
	shield_time = 0.0
	
	shield_node = preload("res://scenes/items/riot_shield_stylized.tscn").instantiate()
	shield_node.name = "ActiveRiotShield"
	player_rig.add_child(shield_node)
	shield_node.position = Vector3(0.0, 0.9, -0.62)
	shield_node.scale = Vector3(0.05, 0.05, 0.05)
	var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(shield_node, "scale", Vector3(1.45, 1.45, 1.45), 0.22)
	
	SoundManager.play_shield_up(self)
	LandingImpactEffect.spawn(self, player_rig.global_position + Vector3(0.0, 0.05, -0.5))
	camera_shake_time = max(camera_shake_time, 0.1)
	if btn_skill:
		btn_skill.disabled = true

func _process_swat_shield(delta: float) -> void:
	if not is_shield_active:
		return
	shield_time += delta
	var time_left: float = maxf(0.0, SWAT_SHIELD_DURATION - shield_time)
	
	# Gentle hover bob, plus a warning flicker during the last 1.5 seconds
	if shield_node and is_instance_valid(shield_node):
		shield_node.position.y = 0.9 + sin(shield_time * 5.0) * 0.025
		shield_node.visible = time_left > 1.5 or fmod(shield_time * 10.0, 1.0) < 0.6
	
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = (time_left / SWAT_SHIELD_DURATION) * 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % time_left
	if lbl_skill:
		lbl_skill.text = "🛡 %.1fs" % time_left
	
	if time_left <= 0.0:
		_end_swat_shield(true)

func _end_swat_shield(start_cooldown: bool) -> void:
	if not is_shield_active:
		return
	is_shield_active = false
	if shield_node and is_instance_valid(shield_node):
		var old_shield: Node3D = shield_node
		shield_node = null
		old_shield.visible = true
		var out := create_tween().set_parallel(true)
		out.tween_property(old_shield, "scale", Vector3.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		out.chain().tween_callback(old_shield.queue_free)
	if not start_cooldown:
		return
	skill_cooldown_timer = SWAT_SHIELD_COOLDOWN
	if btn_skill:
		btn_skill.disabled = true
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % SWAT_SHIELD_COOLDOWN
	if lbl_skill:
		lbl_skill.text = "PERISAI [E]"

func _shield_bash_enemy(enemy: Node3D) -> void:
	if not is_instance_valid(enemy) or enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	_trigger_kill_notification()
	SoundManager.play_shield_block(self)
	camera_shake_time = max(camera_shake_time, 0.15)
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 0.9, 0.3))
	
	# Shield recoils slightly on impact
	if shield_node and is_instance_valid(shield_node):
		var jolt := create_tween()
		jolt.tween_property(shield_node, "position:z", -0.5, 0.05)
		jolt.tween_property(shield_node, "position:z", -0.62, 0.12)
	
	_add_score(100)
	if score_label:
		score_label.text = str(score)
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
	
	# Zombie is knocked back up the road, tumbling, then recycled
	var data: Dictionary = enemy_data.get(enemy, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
		if ap.has_animation(death_anim):
			ap.play(death_anim, 0.08)
			ap.speed_scale = 1.6
	var knock := create_tween().set_parallel(true)
	knock.tween_property(enemy, "position:z", enemy.position.z - 6.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	knock.tween_property(enemy, "position:y", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	knock.tween_property(enemy, "rotation:x", enemy.rotation.x - PI * 1.5, 0.45)
	knock.tween_property(enemy, "scale", Vector3.ZERO, 0.45).set_delay(0.15)
	knock.chain().tween_callback(func():
		if is_instance_valid(enemy):
			_recycle_enemy(enemy)
	)

# SWAT runs with the shotgun raised (aiming pose) so the gun does not swing sideways
func _run_anim_name() -> String:
	if is_using_gun and anim_player and anim_player.has_animation(SWAT_RUN_ANIM):
		return SWAT_RUN_ANIM
	return "run"

# ---------------------------------------------------------------- Secret Agent: silenced pistol

func _fire_pistol() -> void:
	# A boss in the line of fire takes the shot
	if _boss_in_line(PISTOL_RANGE, 0.75, 0.04):
		var muzzle_b: Vector3 = active_weapon_node.to_global(Vector3(0.0, 0.05, -0.29)) if active_weapon_node and is_instance_valid(active_weapon_node) else player_rig.global_position + Vector3(0.12, 1.05, -0.4)
		var aim_b: Vector3 = boss_target.global_position + Vector3(0, boss_target.aim_height, 0)
		SHOTGUN_BLAST_EFFECT.spawn(self, muzzle_b, (aim_b - muzzle_b).normalized(), muzzle_b.distance_to(aim_b), 1, 0.0, 0.025, Color(0.55, 1.0, 0.75, 1.0))
		SoundManager.play_silenced_pistol(self)
		_hit_boss("pistol")
		return
	# Auto-aim at the nearest zombie in a narrow lane ahead
	var target: Node3D = null
	var best_dz: float = -9999.0
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		var dz: float = en.global_position.z - player_rig.global_position.z
		var dx: float = abs(en.global_position.x - player_rig.global_position.x)
		if dz <= 0.4 and dz >= -PISTOL_RANGE and dx <= 0.75 + abs(dz) * 0.04 and dz > best_dz:
			best_dz = dz
			target = en
	
	var muzzle: Vector3 = player_rig.global_position + Vector3(0.12, 1.05, -0.4)
	if active_weapon_node and is_instance_valid(active_weapon_node):
		muzzle = active_weapon_node.to_global(Vector3(0.0, 0.05, -0.29))
	var dir: Vector3 = _aim_forward()
	var reach: float = PISTOL_RANGE
	if target:
		var aim_point: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
		dir = (aim_point - muzzle).normalized()
		reach = muzzle.distance_to(aim_point)
	SHOTGUN_BLAST_EFFECT.spawn(self, muzzle, dir, reach, 1, 0.0, 0.025, Color(0.55, 1.0, 0.75, 1.0))
	SoundManager.play_silenced_pistol(self)
	camera_shake_time = max(camera_shake_time, 0.04)
	
	if target:
		_slash_enemy(target)
		# Silent takedowns while hidden are worth double
		if is_stealth_active:
			_add_score(100)
			if score_label:
				score_label.text = str(score)

# ---------------------------------------------------------------- Secret Agent: stealth mode skill

func _trigger_agent_stealth_skill() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory or is_stealth_active:
		return
	is_stealth_active = true
	stealth_time = 0.0
	SoundManager.play_stealth_on(self)
	_spawn_stealth_smoke()
	_set_stealth_look(true)
	if btn_skill:
		btn_skill.disabled = true

func _process_agent_stealth(delta: float) -> void:
	if not is_stealth_active:
		return
	stealth_time += delta
	var time_left: float = maxf(0.0, AGENT_STEALTH_DURATION - stealth_time)
	
	# Shimmer the cloak; flicker during the last 1.5 seconds as a warning
	if _stealth_overlay:
		var shimmer: float = 0.32 + sin(stealth_time * 7.0) * 0.08
		if time_left < 1.5 and fmod(stealth_time * 8.0, 1.0) < 0.4:
			shimmer = 0.05
		_stealth_overlay.albedo_color.a = shimmer
	
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = (time_left / AGENT_STEALTH_DURATION) * 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % time_left
	if lbl_skill:
		lbl_skill.text = "👁 %.1fs" % time_left
	
	if time_left <= 0.0:
		_end_agent_stealth(true)

func _end_agent_stealth(start_cooldown: bool) -> void:
	if not is_stealth_active:
		return
	is_stealth_active = false
	_set_stealth_look(false)
	if not start_cooldown:
		return
	SoundManager.play_stealth_off(self)
	skill_cooldown_timer = AGENT_STEALTH_COOLDOWN
	if btn_skill:
		btn_skill.disabled = true
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % AGENT_STEALTH_COOLDOWN
	if lbl_skill:
		lbl_skill.text = "SILUMAN [E]"

# Ghostly see-through look: every mesh on the agent (and the pistol) gets a translucent
# green overlay and partial transparency while stealth is active.
func _set_stealth_look(enabled: bool) -> void:
	if enabled and not _stealth_overlay:
		_stealth_overlay = StandardMaterial3D.new()
		_stealth_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_stealth_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stealth_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_stealth_overlay.albedo_color = Color(0.3, 1.0, 0.7, 0.32)
	var meshes: Array = player_rig.find_children("*", "MeshInstance3D", true, false)
	if active_weapon_node and is_instance_valid(active_weapon_node):
		meshes.append_array(active_weapon_node.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		if mi == contact_shadow:
			continue
		mi.material_overlay = _stealth_overlay if enabled else null
		mi.transparency = 0.6 if enabled else 0.0
	if contact_shadow:
		contact_shadow.transparency = 0.7 if enabled else 0.0
	if player_light:
		player_light.light_color = Color(0.45, 1.0, 0.75) if enabled else Color(1.0, 0.95, 0.85)

func _spawn_stealth_smoke() -> void:
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.amount = 40
	smoke.lifetime = 0.8
	smoke.explosiveness = 0.85
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.45
	var puff := SphereMesh.new()
	puff.radius = 0.12
	puff.height = 0.24
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	smoke.mesh = puff
	smoke.direction = Vector3.UP
	smoke.spread = 80.0
	smoke.gravity = Vector3(0, 0.5, 0)
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.6
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.95, 0.75, 0.7))
	ramp.set_color(1, Color(0.3, 0.45, 0.4, 0.0))
	smoke.color_ramp = ramp
	add_child(smoke)
	smoke.global_position = player_rig.global_position + Vector3(0.0, 0.9, 0.0)
	smoke.emitting = true
	get_tree().create_timer(1.2).timeout.connect(smoke.queue_free)

# ---------------------------------------------------------------- Adventurer: molotov skill

func _throw_molotov() -> void:
	if skill_cooldown_timer > 0.0 or is_game_over or is_paused or is_victory:
		return
	
	# Overhand throw motion (reuses the right punch swing)
	if anim_player and not is_attacking:
		var throw_anim: String = "punch_right" if anim_player.has_animation("punch_right") else "CharacterArmature|Punch_Right"
		if anim_player.has_animation(throw_anim):
			anim_player.play(throw_anim, 0.06)
			anim_player.speed_scale = 1.5
			get_tree().create_timer(0.35).timeout.connect(func():
				if not is_attacking and not is_game_over and not is_victory and anim_player:
					anim_player.play(_run_anim_name(), 0.15)
					anim_player.speed_scale = 1.02
			)
	SoundManager.play_molotov_throw(self)
	
	var start: Vector3 = player_rig.global_position + Vector3(0.25, 1.45, -0.2)
	if right_hand:
		start = right_hand.global_position
	var target: Vector3 = Vector3(lane_x, 0.02, player_rig.global_position.z - MOLOTOV_THROW_DISTANCE)
	if free_roam:
		target = player_rig.global_position + _aim_forward() * MOLOTOV_THROW_DISTANCE
		target.y = 0.02
	
	var bottle: Node3D = preload("res://scenes/items/molotov_stylized.tscn").instantiate()
	add_child(bottle)
	bottle.global_position = start
	# Parabolic arc with tumbling spin; the landing spot drifts toward the player with the road
	var flight := create_tween()
	flight.tween_method(func(p: float):
		if not is_instance_valid(bottle):
			return
		var land: Vector3 = target + Vector3(0.0, 0.0, speed * MOLOTOV_FLIGHT_TIME * p)
		var pos: Vector3 = start.lerp(land, p)
		pos.y += sin(p * PI) * 1.6
		bottle.global_position = pos
		bottle.rotation = Vector3(-p * TAU * 1.5, 0.0, p * 0.6)
	, 0.0, 1.0, MOLOTOV_FLIGHT_TIME)
	flight.tween_callback(func():
		if is_instance_valid(bottle):
			var land_pos: Vector3 = bottle.global_position
			bottle.queue_free()
			_spawn_fire_zone(Vector3(land_pos.x, 0.0, land_pos.z))
	)
	
	# Cooldown starts on throw
	skill_cooldown_timer = MOLOTOV_COOLDOWN
	if btn_skill:
		btn_skill.disabled = true
	if skill_cooldown_bar:
		skill_cooldown_bar.visible = true
		skill_cooldown_bar.value = 100.0
	if skill_cooldown_label:
		skill_cooldown_label.visible = true
		skill_cooldown_label.text = "%.1fs" % MOLOTOV_COOLDOWN

func _spawn_fire_zone(pos: Vector3) -> void:
	if is_game_over or is_victory:
		return
	var zone: Node3D = preload("res://scenes/items/molotov_fire_zone.tscn").instantiate()
	add_child(zone)
	zone.global_position = pos
	# Particles must ride along with the zone as the road scrolls, not trail behind it
	for p in zone.find_children("*", "CPUParticles3D", true, false):
		p.local_coords = true
	zone.scale = Vector3(0.3, 1.0, 0.3)
	create_tween().tween_property(zone, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	active_fire_zones.append({"node": zone, "time": 0.0})
	
	SoundManager.play_molotov_burst(self)
	LandingImpactEffect.spawn(self, pos)
	camera_shake_time = max(camera_shake_time, 0.18)

func _process_fire_zones(delta: float) -> void:
	if active_fire_zones.is_empty():
		return
	var move: float = (speed * 1.35 if is_builder_driving else speed) * delta
	var i: int = active_fire_zones.size() - 1
	while i >= 0:
		var entry: Dictionary = active_fire_zones[i]
		var zone: Node3D = entry["node"]
		if not is_instance_valid(zone):
			active_fire_zones.remove_at(i)
			i -= 1
			continue
		entry["time"] += delta
		zone.position.z += move
		
		if _boss_alive() and boss_target.distance_to_point(zone.global_position) <= FIRE_ZONE_HALF_LENGTH:
			_hit_boss("fire")
		# Burn every zombie standing in the flames
		for en in enemy_nodes:
			if not is_instance_valid(en) or en.has_meta("is_hit"):
				continue
			if abs(en.global_position.x - zone.global_position.x) <= FIRE_ZONE_HALF_WIDTH and abs(en.global_position.z - zone.global_position.z) <= FIRE_ZONE_HALF_LENGTH:
				_burn_enemy(en)
		
		# Burn out: stop emitting, fade the light and scorch, then free
		if entry["time"] >= MOLOTOV_FIRE_DURATION or zone.position.z > 8.0:
			active_fire_zones.remove_at(i)
			for p in zone.find_children("*", "CPUParticles3D", true, false):
				p.emitting = false
			var fade := create_tween().set_parallel(true)
			for l in zone.find_children("*", "OmniLight3D", true, false):
				fade.tween_property(l, "light_energy", 0.0, 0.6)
			fade.tween_property(zone, "scale", Vector3(1.0, 0.01, 1.0), 0.8).set_delay(0.3)
			fade.chain().tween_callback(zone.queue_free)
		i -= 1

func _burn_enemy(enemy: Node3D) -> void:
	if enemy.has_meta("is_hit"):
		return
	if _enemy_survives_hit(enemy):
		return # tougher (Level 3) zombies take more than one hit
	enemy.set_meta("is_hit", true)
	_trigger_kill_notification()
	SoundManager.play_fire_burn(self)
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 0.9, 0.0))
	
	_add_score(100)
	if score_label:
		score_label.text = str(score)
	if score >= VICTORY_SCORE:
		score = VICTORY_SCORE
		if score_label:
			score_label.text = str(score)
		_trigger_victory()
	
	var data: Dictionary = enemy_data.get(enemy, {})
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var death_anim = "Death" if ap.has_animation("Death") else "CharacterArmature|Death"
		if ap.has_animation(death_anim):
			ap.play(death_anim, 0.08)
			ap.speed_scale = 1.3
	
	# Char the zombie black-orange, then let it collapse into the flames
	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.12, 0.06, 0.03)
	char_mat.emission_enabled = true
	char_mat.emission = Color(1.0, 0.35, 0.05)
	char_mat.emission_energy_multiplier = 0.8
	# material_override (not overlay): overlays don't show on skinned meshes in the Compatibility renderer.
	# The original override is restored before the zombie is recycled.
	var burnt_meshes: Array = enemy.find_children("*", "MeshInstance3D", true, false)
	var original_overrides: Array = []
	for mi in burnt_meshes:
		original_overrides.append(mi.material_override)
		mi.material_override = char_mat
	var collapse := create_tween()
	collapse.tween_interval(0.35)
	collapse.tween_property(enemy, "scale", Vector3(1.1, 0.05, 1.1), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_callback(func():
		if is_instance_valid(enemy):
			for k in burnt_meshes.size():
				if is_instance_valid(burnt_meshes[k]):
					burnt_meshes[k].material_override = original_overrides[k]
			_recycle_enemy(enemy)
	)

# ---------------------------------------------------------------- Punk: katana combo bonus

# Kills chained within COMBO_WINDOW seconds build a combo; each step past the first adds bonus score.
func _register_punk_combo() -> void:
	if not is_punk_active or is_game_over:
		return
	combo_count = combo_count + 1 if combo_timer > 0.0 else 1
	combo_timer = COMBO_WINDOW
	if combo_count < 2:
		return
	var bonus: int = mini(COMBO_BONUS_STEP * (combo_count - 1), COMBO_BONUS_MAX)
	_add_score(bonus)
	if score_label:
		score_label.text = str(score)
	_show_combo_popup(combo_count, bonus)

func _show_combo_popup(count: int, bonus: int) -> void:
	# Only one combo popup at a time: the newest replaces the previous one
	if _combo_label and is_instance_valid(_combo_label):
		_combo_label.queue_free()
	var label := Label.new()
	_combo_label = label
	label.text = "COMBO x%d  +%d" % [count, bonus]
	label.add_theme_font_size_override("font_size", 26 + mini(count, 6) * 2)
	label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.6))
	label.add_theme_color_override("font_shadow_color", Color(0.15, 0.0, 0.08, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	$UI.add_child(label)
	var view: Vector2 = get_viewport().get_visible_rect().size
	label.position = Vector2(view.x * 0.5 - 110.0, view.y * 0.3)
	label.pivot_offset = Vector2(110.0, 20.0)
	label.scale = Vector2(1.5, 1.5)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "position:y", view.y * 0.3 - 40.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(label, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(label.queue_free)

# ---------------------------------------------------------------- Levels

# Reads the selected level's tuning from level_manager.gd and, for the construction level,
# swaps the roadside tiles, horizon, lighting and obstacle set before anything else is collected.
func _apply_level_config() -> void:
	Levels.init()
	var cfg: Dictionary = Levels.config()
	VICTORY_SCORE = cfg["victory_score"]
	BASE_RUN_SPEED = cfg["base_speed"]
	MAX_RUN_SPEED = cfg["max_speed"]
	BASE_ZOMBIE_COUNT = cfg["base_zombies"]
	MAX_ZOMBIE_COUNT = cfg["max_zombies"]
	DIFFICULTY_RAMP_TIME = cfg["ramp_time"]
	MEDKIT_DISTANCE_INTERVAL = cfg["medkit_interval"]
	zombie_speed_mult = cfg["zombie_speed_mult"]
	max_hp = cfg.get("max_hp", 10)
	falling_beams_enabled = cfg["falling_beams"]
	obstacle_gap_min = cfg["obstacle_gap"].x
	obstacle_gap_max = cfg["obstacle_gap"].y
	speed = BASE_RUN_SPEED
	if cfg["theme"] == "construction":
		_build_construction_level()
	elif cfg["theme"] == "carnival":
		_build_carnival_level()
	elif cfg["theme"] == "wilderness":
		_build_wilderness_level()
	elif cfg["theme"] == "city":
		_build_city_level()
	_show_level_intro(cfg)
	Profile.init()
	_update_bp_label()

func _build_construction_level() -> void:
	zombie_hard_hats = true

	# Roadside: construction-site tiles replace the ruined-city tiles in place
	_swap_roadside_tiles([
		preload("res://scenes/construction/construction_segment_a.tscn"),
		preload("res://scenes/construction/construction_segment_b.tscn"),
		preload("res://scenes/construction/construction_segment_c.tscn"),
	])

	# Horizon: tower cranes and half-built towers instead of the ruined skyline
	if has_node("DistantHills"):
		$DistantHills.visible = false
	add_child(preload("res://scenes/construction/construction_backdrop.tscn").instantiate())

	# Dusty orange sunset haze
	var we: WorldEnvironment = $WorldEnvironment
	var env: Environment = we.environment.duplicate()
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material.duplicate()
	sky_mat.sky_top_color = Color(0.3, 0.25, 0.24)
	sky_mat.sky_horizon_color = Color(0.86, 0.52, 0.28)
	sky_mat.ground_horizon_color = Color(0.5, 0.35, 0.22)
	sky_mat.ground_bottom_color = Color(0.14, 0.1, 0.08)
	env.sky = env.sky.duplicate()
	env.sky.sky_material = sky_mat
	env.ambient_light_color = Color(0.62, 0.48, 0.38)
	env.ambient_light_energy = 0.5
	env.fog_light_color = Color(0.72, 0.5, 0.32)
	env.fog_density = 0.0085
	we.environment = env
	var sun: DirectionalLight3D = $DirectionalLight3D
	sun.light_color = Color(1.0, 0.76, 0.52)

	# Obstacles: a new, denser layout built mostly from the metal fences
	var obs_parent: Node3D = $StreetTiles/Obstacles
	for old in obs_parent.get_children():
		obs_parent.remove_child(old)
		old.queue_free()
	var fence_scn: PackedScene = preload("res://assetMantep/3d/obstacle/Fence by Quaternius - JfSPlkPhRD.glb")
	var barrier_scn: PackedScene = preload("res://assetMantep/3d/obstacle/Barrier Single by Quaternius - wCUxgt2jSP.glb")
	var cone_scn: PackedScene = preload("res://assetMantep/3d/obstacle/Road Cone by smallbigsquare - ZPhinXAGtY.glb")
	# One obstacle per row, ~7.5 m apart, alternating sides; wide ones never block the centre
	var layout: Array = [
		[fence_scn, "Fence1", Vector3(-1.8, 0, -12.0)],
		[cone_scn, "RoadCone1", Vector3(0.9, 0, -19.5)],
		[fence_scn, "Fence2", Vector3(1.8, 0, -27.0)],
		[cone_scn, "RoadCone2", Vector3(-0.9, 0, -34.5)],
		[barrier_scn, "Barrier1", Vector3(0.9, 0, -42.0)],
		[fence_scn, "Fence3", Vector3(-0.9, 0, -49.5)],
		[cone_scn, "RoadCone3", Vector3(0.0, 0, -57.0)],
		[barrier_scn, "Barrier2", Vector3(-1.8, 0, -64.5)],
	]
	for entry in layout:
		var obs: Node3D = entry[0].instantiate()
		obs.name = entry[1]
		obs.position = entry[2]
		obs_parent.add_child(obs)

func _show_level_intro(cfg: Dictionary) -> void:
	var accent: Color = Color(1.0, 0.62, 0.2) if cfg["theme"] == "construction" else Color(0.45, 0.85, 1.0)
	var box := VBoxContainer.new()
	box.name = "LevelIntro"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 150.0
	box.offset_left = -400.0
	box.offset_right = 400.0
	var lines: Array = [
		["LEVEL %d" % Levels.current_level, 54, accent],
		[cfg["name"], 32, Color(1, 1, 1)],
		[cfg["tagline"], 18, Color(0.95, 0.9, 0.8)],
	]
	for line in lines:
		var lbl := Label.new()
		lbl.text = line[0]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", line[1])
		lbl.add_theme_color_override("font_color", line[2])
		lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		lbl.add_theme_constant_override("shadow_offset_x", 3)
		lbl.add_theme_constant_override("shadow_offset_y", 3)
		box.add_child(lbl)
	$UI.add_child(box)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.35)
	tw.tween_interval(2.4)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(box.queue_free)

# The zombie's head bone sits ~0.93 m up and the (big, cartoon) skull tops out ~0.42 m above it
const HARD_HAT_HEIGHT: float = 0.33
const HARD_HAT_FORWARD: float = 0.02
const HARD_HAT_SIZE: float = 1.9

# Level 2 zombies are construction workers: a yellow hard hat rides on the head bone.
func _attach_hard_hat(en: Node3D) -> void:
	var skel: Skeleton3D = en.find_child("Skeleton3D", true, false)
	if not skel or skel.find_child("HardHatMount", false, false):
		return # duplicated zombies already carry the hat from their template
	var bone: int = -1
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).to_lower().ends_with("head"):
			bone = i
			break
	if bone == -1:
		return
	var mount := BoneAttachment3D.new()
	mount.name = "HardHatMount"
	mount.bone_name = skel.get_bone_name(bone)
	skel.add_child(mount)
	var hat: Node3D = preload("res://scenes/construction/hard_hat.tscn").instantiate()
	mount.add_child(hat)
	# The head bone is scaled x100 (centimetre rig) and its axes point roughly forward, not up.
	# Work out where the hat should sit in world space (upright, on top of the skull, using the
	# rest pose) and convert that into the bone's local space; it then follows the head as it animates.
	var bone_world: Transform3D = skel.global_transform * skel.get_bone_global_rest(bone)
	var body: Basis = en.global_transform.basis.orthonormalized()
	var target := Transform3D(body.scaled(Vector3.ONE * HARD_HAT_SIZE), bone_world.origin + body.y * HARD_HAT_HEIGHT + body.z * HARD_HAT_FORWARD)
	hat.transform = bone_world.affine_inverse() * target

# ---------------------------------------------------------------- Level 2: falling steel beams

func _process_falling_beams(delta: float) -> void:
	if not falling_beams_enabled:
		return
	var move: float = (speed * 1.35 if is_builder_driving else speed) * delta

	beam_timer -= delta
	if beam_timer <= 0.0:
		_spawn_falling_beam()
		# Drops get more frequent as the run gets harder
		beam_timer = lerpf(randf_range(5.0, 7.5), randf_range(2.6, 4.0), difficulty)

	var i: int = beam_hazards.size() - 1
	while i >= 0:
		var h: Dictionary = beam_hazards[i]
		var node = h["node"] # untyped: may already be freed
		var marker = h["marker"] # untyped: freed once the beam lands
		h["time"] += delta
		if is_instance_valid(node):
			node.position.z += move
		if is_instance_valid(marker):
			marker.position.z += move

		match h["state"]:
			"warn":
				if is_instance_valid(marker):
					# Pulsing red target that tightens as the drop gets closer
					var t: float = clampf(h["time"] / BEAM_WARNING_TIME, 0.0, 1.0)
					var pulse: float = 0.5 + 0.5 * sin(h["time"] * lerpf(10.0, 26.0, t))
					marker.scale = Vector3.ONE * lerpf(1.25, 1.0, t)
					h["mat"].albedo_color.a = lerpf(0.25, 0.6, pulse)
				if h["time"] >= BEAM_WARNING_TIME:
					h["state"] = "fall"
					node.visible = true
					var drop := create_tween()
					drop.tween_property(node, "position:y", 0.0, BEAM_FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					drop.tween_callback(_beam_impact.bind(h))
			"down":
				_beam_block_player(h)
				if is_instance_valid(node) and node.position.z > 9.0:
					node.queue_free()
					beam_hazards.erase(h)
		i -= 1

func _spawn_falling_beam() -> void:
	if is_game_over or is_victory:
		return
	# Usually aimed at the player's lane, sometimes a random one
	var x: float = lane_positions.pick_random()
	if randf() < 0.6:
		var best: float = 99.0
		for lp in lane_positions:
			if abs(lp - lane_x) < best:
				best = abs(lp - lane_x)
				x = lp
	x = clampf(x, -max_lane + 0.1, max_lane - 0.1)
	# Half the drops land right on the player's row, the rest further up the road where the
	# fallen beam then becomes an extra obstacle to steer around
	var travel: float = speed * (BEAM_WARNING_TIME + BEAM_FALL_TIME)
	var preferred: float = 0.0 if randf() < 0.55 else randf_range(4.0, 8.0)
	# A beam lying beside an obstacle could wall off the road, so land it on a row that will be
	# clear of obstacles (>= 3.5 m from any). Everything scrolls together, so compare spawn-time z.
	var z: float = NAN
	for ahead in [preferred, 0.0, 4.5, 6.0, 7.5, 9.0, 10.5]:
		var candidate: float = -travel - ahead
		var clear := true
		for obs in obstacle_nodes:
			if abs(obs.position.z - candidate) < 3.5:
				clear = false
				break
		if clear:
			z = candidate
			break
	if is_nan(z):
		beam_timer = 0.8 # no safe row right now; try again shortly
		return

	var marker := Node3D.new()
	marker.name = "BeamWarning"
	add_child(marker)
	marker.position = Vector3(x, 0.04, z)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.12, 0.08, 0.4)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 24
	disc.material = mat
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc
	disc_mi.scale = Vector3(BEAM_HALF_LENGTH + 0.15, 1.0, 0.75)
	marker.add_child(disc_mi)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	ring.rings = 24
	ring.ring_segments = 4
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.85, 0.1)
	ring.material = ring_mat
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring
	ring_mi.scale = Vector3(BEAM_HALF_LENGTH + 0.15, 1.0, 0.75)
	marker.add_child(ring_mi)
	var bang := Label3D.new()
	bang.text = "!"
	bang.font_size = 160
	bang.pixel_size = 0.006
	bang.modulate = Color(1.0, 0.15, 0.1)
	bang.outline_size = 24
	bang.outline_modulate = Color(0, 0, 0)
	bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bang.no_depth_test = true
	bang.position = Vector3(0, 1.8, 0)
	marker.add_child(bang)

	var beam: Node3D = preload("res://scenes/construction/steel_beam_bundle.tscn").instantiate()
	add_child(beam)
	beam.position = Vector3(x, 14.0, z)
	beam.rotation.y = randf_range(-0.12, 0.12)
	beam.visible = false

	beam_hazards.append({"node": beam, "marker": marker, "mat": mat, "time": 0.0, "state": "warn"})
	SoundManager.play_beam_alarm(self)

func _beam_impact(h: Dictionary) -> void:
	var node = h["node"] # untyped: may already be freed
	h["state"] = "down"
	if is_instance_valid(h["marker"]):
		h["marker"].queue_free()
	if not is_instance_valid(node):
		return
	# Chains snap off once it lands
	for chain_name in ["ChainL", "ChainR", "HookRing"]:
		var c = node.get_node_or_null(chain_name)
		if c:
			c.visible = false
	SoundManager.play_beam_impact(self)
	LandingImpactEffect.spawn(self, node.global_position)
	camera_shake_time = max(camera_shake_time, 0.3)

	# Crushes any zombie underneath
	for en in (enemy_nodes if not enemies_suspended else []):
		if not is_instance_valid(en) or en.has_meta("is_hit"):
			continue
		if abs(en.global_position.x - node.global_position.x) <= BEAM_HALF_LENGTH + 0.2 and abs(en.global_position.z - node.global_position.z) <= 0.8:
			_slash_enemy(en)

	# Direct hit on the player
	# (inside the red warning ellipse it showed - its corners used to count too)
	var dx: float = abs(player_rig.global_position.x - node.global_position.x)
	var dz: float = abs(player_rig.global_position.z - node.global_position.z)
	if (dx / (BEAM_HALF_LENGTH + PLAYER_HALF_X)) ** 2 + (dz / 0.75) ** 2 <= 1.0:
		_on_player_hit_by_beam()

func _on_player_hit_by_beam() -> void:
	# Airborne King, the Builder's car and the SWAT shield all shrug it off
	if is_king_flying or is_builder_driving or is_shield_active or is_game_over or is_victory:
		return
	player_hurt_cooldown = 1.0
	camera_shake_time = max(camera_shake_time, 0.45)
	SoundManager.play_player_hurt(self)
	current_hp = max(0, current_hp - BEAM_DAMAGE)
	_update_health_bar(true)
	_add_score(-80)
	if score_label:
		score_label.text = str(score)
	if player_light:
		player_light.light_color = Color(1.0, 0.2, 0.2)
		create_tween().tween_property(player_light, "light_color", Color(1.0, 0.95, 0.85), 0.4)
	if current_hp <= 0:
		_trigger_game_over()

# A beam lying on the road blocks the player like any other obstacle.
func _beam_block_player(h: Dictionary) -> void:
	var node = h["node"] # untyped: may already be freed
	if not is_instance_valid(node) or is_king_flying or node.has_meta("player_hit"):
		return
	var c := Vector2(node.position.x, node.position.z)
	if not is_builder_driving:
		# Same rules as every other obstacle: its side is a wall, running into it costs 1 HP once
		# and the player stumbles over it - no shove across the road
		if _collide_player_with({"round": false, "r": 0.0, "hx": BEAM_HALF_LENGTH, "hz": BEAM_HALF_DEPTH}, c) == "hit":
			node.set_meta("player_hit", true)
			steer_velocity = 0.0
			_on_player_hit_obstacle(node)
		return
	if abs(c.y) >= BEAM_HALF_DEPTH + PLAYER_HALF_Z or abs(lane_x - c.x) >= BEAM_HALF_LENGTH + PLAYER_HALF_X:
		return
	# The rampage car just knocks it off the road
	h["state"] = "gone"
	SoundManager.play_car_crash(self)
	var fly := create_tween().set_parallel(true)
	fly.tween_property(node, "position", node.position + Vector3(signf(node.position.x - lane_x + 0.01) * 4.0, 2.5, -6.0), 0.45)
	fly.tween_property(node, "scale", Vector3.ZERO, 0.45)
	fly.chain().tween_callback(node.queue_free)
	beam_hazards.erase(h)
	_add_score(50)

# ---------------------------------------------------------------- Obstacle spacing & zombie crowding

const WIDE_OBSTACLE_LANES: Array[float] = [-1.8, -0.9, 0.9, 1.8] # never the centre: always leaves a gap

# Sends a passed obstacle back up the road.
# Level 1 keeps its original random respawn. Levels with an obstacle gap (level 2) queue it behind
# the farthest obstacle, so there is only ever one obstacle per row and the road can't be walled off.
func _place_obstacle_ahead(obs: Node3D) -> void:
	obs.remove_meta("player_hit") # solid again on its next pass
	obs.rotation.z = 0.0
	if obstacle_gap_min <= 0.0:
		obs.position.z -= randf_range(obstacle_recycle_min, obstacle_recycle_max)
		obs.position.x = lane_positions.pick_random()
		# Prevent spawning directly inside an active enemy
		for other_en in enemy_nodes:
			if is_instance_valid(other_en) and abs(obs.position.z - other_en.position.z) < 2.5:
				obs.position.z -= 4.0
		return
	var farthest: float = -20.0
	for other in obstacle_nodes:
		if other != obs and is_instance_valid(other):
			farthest = minf(farthest, other.position.z)
	obs.position.z = farthest - randf_range(obstacle_gap_min, obstacle_gap_max)
	var wide: bool = _get_obstacle_extents(obs).x > 0.5
	obs.position.x = WIDE_OBSTACLE_LANES.pick_random() if wide else lane_positions.pick_random()

func _zombie_touching_obstacle(en: Node3D) -> bool:
	for obs in obstacle_nodes:
		if not is_instance_valid(obs):
			continue
		var ext: Vector2 = _get_obstacle_extents(obs)
		if abs(en.position.x - obs.position.x) < ext.x + 0.4 and abs(en.position.z - obs.position.z) < ext.y + 0.45:
			return true
	return false

# True if another living zombie already stands within ~3 m up the same lane.
func _zombie_spot_taken(en: Node3D) -> bool:
	for other in enemy_nodes:
		if other == en or not is_instance_valid(other) or other.has_meta("is_hit"):
			continue
		if abs(other.position.x - en.position.x) < 0.8 and abs(other.position.z - en.position.z) < 3.0:
			return true
	return false

# Zombies have no physics bodies, so chasers converge on the same spot and merge into one
# flickering blob. Gently push overlapping zombies apart sideways (and a little front/back).
const ZOMBIE_SPACING_X: float = 0.7
const ZOMBIE_SPACING_Z: float = 0.8

func _separate_zombies() -> void:
	var alive: Array = []
	for en in (enemy_nodes if not enemies_suspended else []):
		if is_instance_valid(en) and not en.has_meta("is_hit") and en.position.z < 3.0:
			alive.append(en)
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			var a: Node3D = alive[i]
			var b: Node3D = alive[j]
			var dx: float = b.position.x - a.position.x
			var dz: float = b.position.z - a.position.z
			if abs(dx) >= (ZOMBIE_SPACING_X * zombie_base_scale) or abs(dz) >= (ZOMBIE_SPACING_Z * zombie_base_scale):
				continue
			# Exactly stacked: pick a stable direction from their order in the list
			var dir: float = signf(dx) if abs(dx) > 0.001 else (1.0 if i % 2 == 0 else -1.0)
			var push: float = ((ZOMBIE_SPACING_X * zombie_base_scale) - abs(dx)) * 0.5
			a.position.x = clampf(a.position.x - dir * push, -enemy_x_limit, enemy_x_limit)
			b.position.x = clampf(b.position.x + dir * push, -enemy_x_limit, enemy_x_limit)
			# If the road edge stopped the sideways push, separate them along the road instead
			if abs(b.position.x - a.position.x) < (ZOMBIE_SPACING_X * zombie_base_scale) * 0.9:
				var back: Node3D = a if a.position.z < b.position.z else b
				back.position.z -= ((ZOMBIE_SPACING_Z * zombie_base_scale) - abs(dz)) * 0.5

# ---------------------------------------------------------------- Level 1: realistic dead city

# Replaces every StreetTiles/Roadside* tile in place, cycling through the given segments in order
# (Roadside1 = segments[0], Roadside2 = segments[1], ...), so neighbouring tiles line up.
func _swap_roadside_tiles(segments: Array) -> void:
	var street_tiles: Node3D = $StreetTiles
	var seg_idx: int = 0
	for child in street_tiles.get_children():
		if not child.name.begins_with("Roadside"):
			continue
		var tile: Node3D = segments[seg_idx % segments.size()].instantiate()
		seg_idx += 1
		tile.transform = child.transform
		var tile_name: String = child.name
		var at: int = child.get_index()
		street_tiles.remove_child(child)
		child.queue_free()
		tile.name = tile_name
		street_tiles.add_child(tile)
		street_tiles.move_child(tile, at)

# Textured buildings with shops, burnt cars, litter, live downed power lines, a burning skyline,
# overcast smoky light and falling ash.
func _build_city_level() -> void:
	_swap_roadside_tiles([
		preload("res://scenes/city_v2/city_segment_a.scn"),
		preload("res://scenes/city_v2/city_segment_b.scn"),
		preload("res://scenes/city_v2/city_segment_c.scn"),
	])
	if has_node("DistantHills"):
		$DistantHills.visible = false
	add_child(preload("res://scenes/city_v2/city_backdrop.scn").instantiate())

	# Dark, overgrown city at night: green-tinged moonlight and thick humid haze
	var we: WorldEnvironment = $WorldEnvironment
	var env: Environment = we.environment.duplicate()
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material.duplicate()
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.04)
	sky_mat.sky_horizon_color = Color(0.09, 0.12, 0.11)
	sky_mat.ground_horizon_color = Color(0.06, 0.08, 0.07)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	env.sky = env.sky.duplicate()
	env.sky.sky_material = sky_mat
	env.ambient_light_color = Color(0.32, 0.42, 0.4)
	env.ambient_light_energy = 0.42
	env.fog_light_color = Color(0.06, 0.09, 0.08)
	env.fog_density = 0.02
	env.glow_bloom = 0.18
	env.tonemap_exposure = 1.0
	we.environment = env
	var sun: DirectionalLight3D = $DirectionalLight3D
	sun.light_color = Color(0.55, 0.7, 0.75) # moonlight
	sun.light_energy = 0.32

	# Faintly glowing spores drifting through the dark (kept the node name FallingAsh for the tests)
	var ash := CPUParticles3D.new()
	ash.name = "FallingAsh"
	ash.position = Vector3(0, 1.5, -10.0) # stays well below the camera (y 3.8) so no spore fills the screen
	ash.amount = 90
	ash.lifetime = 7.0
	ash.preprocess = 7.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(8.0, 1.2, 16.0)
	ash.direction = Vector3(0.1, 0.2, 0.3)
	ash.spread = 180.0
	ash.gravity = Vector3(0.05, -0.04, 0.6)
	ash.initial_velocity_min = 0.05
	ash.initial_velocity_max = 0.25
	ash.angular_velocity_min = -90.0
	ash.angular_velocity_max = 90.0
	var flake := BoxMesh.new()
	flake.size = Vector3(0.018, 0.018, 0.018)
	var flake_mat := StandardMaterial3D.new()
	flake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_mat.albedo_color = Color(0.55, 0.9, 0.45)
	flake.material = flake_mat
	ash.mesh = flake
	add_child(ash)

# ---------------------------------------------------------------- Level 3: wilderness, boss arenas

var level3_director: Node = null
var level4_director: Node = null

# Level 4 (carnival): phases, robots and bosses are run by scripts/level4/level4_director.gd
func _build_carnival_level() -> void:
	level4_director = preload("res://scripts/level4/level4_director.gd").new()
	level4_director.name = "Level4Director"
	add_child(level4_director)
	level4_director.setup(self)

# Phase 1-3 (forest, swamp, river) and their bosses are run by scripts/level3/level3_director.gd
func _build_wilderness_level() -> void:
	level3_director = preload("res://scripts/level3/level3_director.gd").new()
	level3_director.name = "Level3Director"
	add_child(level3_director)
	level3_director.setup(self)

# Rebuild the scrolling tile list after the director swaps the roadside tiles for a new phase
func _rebuild_track_nodes() -> void:
	track_nodes.clear()
	var street_tiles: Node3D = $StreetTiles
	for child in street_tiles.get_children():
		if child.name != "Obstacles" and child.name != "Enemies" and child is Node3D:
			track_nodes.append(child)

func _idle_anim_name() -> String:
	if anim_player:
		for n in ["CharacterArmature|Idle_Gun", "idle", "CharacterArmature|Idle"]:
			if is_using_gun and n == "CharacterArmature|Idle_Gun" and anim_player.has_animation(n):
				return n
			if n != "CharacterArmature|Idle_Gun" and anim_player.has_animation(n):
				return n
	return "idle"

# Generic damage from bosses / hazards. Same immunities as every other hit (flying King, Builder car,
# SWAT shield) plus a short invulnerability window.
func _damage_player(amount: int, shake: float = 0.35) -> bool:
	if is_king_flying or is_builder_driving or is_shield_active or player_hurt_cooldown > 0.0 or is_game_over or is_victory:
		return false
	player_hurt_cooldown = 0.9
	camera_shake_time = max(camera_shake_time, shake)
	SoundManager.play_player_hurt(self)
	current_hp = max(0, current_hp - amount)
	_update_health_bar(true)
	if player_light:
		player_light.light_color = Color(1.0, 0.2, 0.2)
		create_tween().tween_property(player_light, "light_color", Color(1.0, 0.95, 0.85), 0.4)
	if anim_player and anim_player.has_animation("hitrecieve") and not is_attacking:
		anim_player.play("hitrecieve", 0.08)
		anim_player.speed_scale = 1.6
	if current_hp <= 0:
		_trigger_game_over()
	return true

# Zombies with more than 1 HP (Level 3) flinch instead of dying until their last hit.
# Returns true while the zombie survives (callers then skip the kill). Rapid repeat hits from the
# same swing within 0.35 s are ignored.
func _enemy_survives_hit(enemy: Node3D) -> bool:
	if enemy_max_hp <= 1:
		return false
	var data: Dictionary = enemy_data.get(enemy, {})
	var now: float = game_clock
	if now - data.get("last_hit", -10.0) < 0.35:
		return true
	data["last_hit"] = now
	var hp: int = data.get("hp", enemy_max_hp) - 1
	data["hp"] = hp
	if hp <= 0:
		return false
	# Hit reaction: flinch animation, knock back, sparks + thud
	var ap: AnimationPlayer = data.get("anim_player", null)
	if ap:
		var react := "HitReact" if ap.has_animation("HitReact") else "CharacterArmature|HitReact"
		if ap.has_animation(react):
			ap.play(react, 0.05)
			ap.speed_scale = 1.4
	SoundManager.play_hit(self)
	_spawn_hit_sparks(enemy.global_position + Vector3(0.0, 1.1 * zombie_base_scale * 0.6, 0.0))
	camera_shake_time = max(camera_shake_time, 0.06)
	var knock := create_tween()
	knock.tween_property(enemy, "position:z", enemy.position.z - 0.7, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return true

# ---- boss hit plumbing (bosses implement boss_base.gd: take_hit, distance_to_point, aim_height)

func _boss_alive() -> bool:
	return boss_target != null and is_instance_valid(boss_target) and boss_target.is_alive()

func _hit_boss(source: String) -> bool:
	if not _boss_alive():
		return false
	# Keep our own reference: the killing blow clears boss_target (defeated signal) mid-call
	var b: Node3D = boss_target
	var spark_at: Vector3 = b.global_position + Vector3(0, b.aim_height, 0) + (player_rig.global_position - b.global_position).normalized() * 0.8
	if b.has_method("spark_point"):
		spark_at = b.spark_point(player_rig.global_position) # long bodies: spark where the hit lands
	if not b.take_hit(source):
		return false
	SoundManager.play_hit(self)
	_spawn_hit_sparks(spark_at)
	camera_shake_time = max(camera_shake_time, 0.1)
	return true

# Melee: the weapon reaches ~reach_z in front of the player
func _try_hit_boss_melee(reach_z: float, reach_x: float) -> bool:
	if not _boss_alive():
		return false
	var p: Vector3 = player_rig.global_position
	var f: Vector3 = _aim_forward()
	_hit_boss_minions([p + f * 0.6, p + f * reach_z * 0.5, p + f * reach_z], reach_x + 0.3)
	if _attack_hit_boss:
		return false
	for d in [0.6, reach_z * 0.5, reach_z]:
		if boss_target.distance_to_point(p + f * d) <= reach_x:
			_attack_hit_boss = true
			return _hit_boss("melee")
	return false

# Projectiles: sample a cone along -Z that widens with distance
func _boss_in_line(range_m: float, half_width: float, widen: float) -> bool:
	if not _boss_alive():
		return false
	var p: Vector3 = player_rig.global_position
	var pts: Array = []
	var d := 0.5
	while d <= range_m:
		pts.append(p + _aim_forward() * d)
		d += 0.5
	_hit_boss_minions(pts, half_width + 0.4)
	for q in pts:
		if boss_target.distance_to_point(q) <= half_width + Vector2(q.x - p.x, q.z - p.z).length() * widen:
			return true
	return false

# Boss minions (river serpents) take hits from the same swings / shots that can reach the boss
func _hit_boss_minions(points: Array, reach: float) -> void:
	if boss_target and is_instance_valid(boss_target) and boss_target.has_method("hit_minions"):
		if boss_target.hit_minions(points, reach):
			SoundManager.play_zombie_hit(self)

func _try_hit_boss_ranged(range_m: float, half_width: float, widen: float) -> bool:
	if _attack_hit_boss or not _boss_in_line(range_m, half_width, widen):
		return false
	_attack_hit_boss = true
	return _hit_boss("ranged")

# Free roam: an attack started roughly toward the boss snaps the player to face it
func _arena_aim_assist() -> void:
	if not free_roam or not _boss_alive():
		return
	var p: Vector3 = player_rig.global_position
	var b: Vector3 = boss_target.spark_point(p) if boss_target.has_method("spark_point") else boss_target.global_position
	var to_b := Vector2(b.x - p.x, b.z - p.z)
	if to_b.length() > 10.0 + boss_target.hit_radius:
		return
	var f := _aim_forward()
	if abs(to_b.angle_to(Vector2(f.x, f.z))) > deg_to_rad(75.0):
		return
	arena_face_yaw = atan2(-to_b.x, -to_b.y)
	current_steer_yaw = arena_face_yaw

# ---------------------------------------------------------------- Battle Points (scripts/profile.gd)
# Every enemy killed earns BP; bosses double the BP earned in their phase (see level3_director.gd).
# The run's BP is shown in the HUD and on the win / game-over screens and saved as it goes.
var run_bp: int = 0
var phase_kill_bp: int = 0      # BP from kills since the current phase began (boss doubles this)
var _bp_label: Label = null
var _bp_save_timer: float = 0.0
var _dist_recorded: float = 0.0

func award_kill_bp(n: int = Profile.BP_PER_KILL) -> void:
	Profile.record_kill()
	phase_kill_bp += n
	add_run_bp(n)

func add_run_bp(n: int) -> void:
	Profile.add_bp(n)
	run_bp += n
	_update_bp_label(true)

func _update_bp_label(pop: bool = false) -> void:
	if _bp_label == null or not is_instance_valid(_bp_label):
		var cluster: Node = $UI.find_child("HUDCluster", true, false)
		if cluster == null:
			return
		_bp_label = Label.new()
		_bp_label.name = "BPValue"
		_bp_label.add_theme_font_size_override("font_size", 20)
		_bp_label.add_theme_color_override("font_color", Color("c39a5b"))
		_bp_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		_bp_label.add_theme_constant_override("shadow_offset_x", 2)
		_bp_label.add_theme_constant_override("shadow_offset_y", 2)
		_bp_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bp_label.pivot_offset = Vector2(20, 12)
		cluster.add_child(_bp_label)
	_bp_label.text = "  BP +%d" % run_bp
	if pop:
		_bp_label.scale = Vector2(1.25, 1.25)
		var tw := _bp_label.create_tween()
		tw.tween_property(_bp_label, "scale", Vector2.ONE, 0.2)

func _tick_profile(delta: float) -> void:
	_bp_save_timer += delta
	if _bp_save_timer >= 20.0:
		_bp_save_timer = 0.0
		_flush_profile()

func _flush_profile() -> void:
	Profile.record_distance(distance_traveled - _dist_recorded)
	_dist_recorded = distance_traveled
	Profile.save()

func _show_bp_earned(modal: Control) -> void:
	if modal == null:
		return
	# the win screen has a rewards cell: it now shows the Battle Points (no more placeholder gold/exp)
	var gold: Label = modal.find_child("GoldReward", true, false)
	if gold:
		gold.text = "+%d BP" % run_bp
		var exp_l: Label = modal.find_child("ExpReward", true, false)
		if exp_l:
			exp_l.text = "TOTAL %d BP" % Profile.bp
		var head: Label = gold.get_parent().get_parent().get_node_or_null("Label")
		if head:
			head.text = "BATTLE POINT"
		return
	var box: Node = modal.find_child("VBox", true, false)
	if box == null:
		return
	var l: Label = box.get_node_or_null("BPEarned")
	if l == null:
		l = Label.new()
		l.name = "BPEarned"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color("c39a5b"))
		box.add_child(l)
		var stats_box: Node = box.find_child("StatsBox", false, false)
		if stats_box == null:
			stats_box = box.find_child("RewardBox", false, false)
		if stats_box:
			box.move_child(l, stats_box.get_index() + 1)
	l.text = "BATTLE POINT  +%d   (TOTAL %d BP)" % [run_bp, Profile.bp]

func _exit_tree() -> void:
	_flush_profile()
