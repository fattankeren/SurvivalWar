extends Node3D

@export_category("Idle Settings")
@export var base_yaw_deg: float = 25.0
@export var min_look_interval: float = 6.0
@export var max_look_interval: float = 10.0

@export_category("Animated Properties")
@export_range(-1.5, 1.5) var head_yaw: float = 0.0:
	set(v):
		head_yaw = v
		if _mat: _mat.set_shader_parameter("head_yaw", v)

@export_range(-0.5, 0.5) var head_pitch: float = 0.0:
	set(v):
		head_pitch = v
		if _mat: _mat.set_shader_parameter("head_pitch", v)

@export_range(-1.0, 1.0) var chest_breath: float = 0.0:
	set(v):
		chest_breath = v
		if _mat: _mat.set_shader_parameter("chest_breath", v)

@export_range(-1.0, 1.0) var shoulder_lift: float = 0.0:
	set(v):
		shoulder_lift = v
		if _mat: _mat.set_shader_parameter("shoulder_lift", v)

@export_range(-1.0, 1.0) var arm_sway: float = 0.0:
	set(v):
		arm_sway = v
		if _mat: _mat.set_shader_parameter("arm_sway", v)

@export_range(-1.0, 1.0) var torso_twist: float = 0.0:
	set(v):
		torso_twist = v
		if _mat: _mat.set_shader_parameter("torso_twist", v)

@onready var anim_player: AnimationPlayer = $CharacterModel.find_child("AnimationPlayer", true, false) if has_node("CharacterModel") else $AnimationPlayer

var _mat: ShaderMaterial = null
var _look_timer: float = 0.0
var _is_cheering: bool = false
var _is_looking: bool = false
var _base_pos: Vector3
var _base_scale: Vector3

signal hero_tapped(dialog_text: String)

const DIALOGS = [
	"Ready to rock and roll, Commander!",
	"Those zombies don't know what's coming!",
	"Punk's not dead, and neither are we!",
	"Let's shred some zombies!",
	"All amps cranked to the max!"
]

func _ready() -> void:
	_base_pos = position
	_base_scale = scale
	rotation.y = deg_to_rad(base_yaw_deg)
	
	# Reset animated properties
	head_yaw = 0.0
	head_pitch = 0.0
	chest_breath = 0.0
	shoulder_lift = 0.0
	arm_sway = 0.0
	torso_twist = 0.0
	
	# Connect animation finished signal for seamless loop transitions
	refresh_anim_player()
	
	_reset_look_timer()

func refresh_anim_player() -> void:
	if has_node("CharacterModel"):
		var new_ap = $CharacterModel.find_child("AnimationPlayer", true, false)
		if new_ap:
			if is_instance_valid(anim_player) and anim_player != new_ap:
				if anim_player.animation_finished.is_connected(_on_animation_finished):
					anim_player.animation_finished.disconnect(_on_animation_finished)
			anim_player = new_ap
			if not anim_player.animation_finished.is_connected(_on_animation_finished):
				anim_player.animation_finished.connect(_on_animation_finished)
			if anim_player.has_animation("idle") and not anim_player.is_playing():
				anim_player.play("idle")

func _reset_look_timer() -> void:
	_look_timer = randf_range(min_look_interval, max_look_interval)

func _process(delta: float) -> void:
	if _is_cheering:
		return
		
	# Look around trigger timer
	if not _is_looking and anim_player and anim_player.current_animation == "idle":
		_look_timer -= delta
		if _look_timer <= 0.0:
			_trigger_look_around()

func _trigger_look_around() -> void:
	if not anim_player or _is_cheering:
		return
	_is_looking = true
	if anim_player.has_animation("idle_neutral"):
		anim_player.play("idle_neutral", 0.6)
	elif anim_player.has_animation("look_around"):
		anim_player.play("look_around", 0.6)
	else:
		_is_looking = false

func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == "look_around" or anim_name == "idle_neutral" or anim_name == "wave":
		_is_looking = false
		_reset_look_timer()
		# Blend smoothly back to idle animation with 0.6s cross-fade
		if anim_player and not _is_cheering:
			anim_player.play("idle", 0.6)

const CHARACTER_DIALOGS: Dictionary = {
	"Punk": [
		"Ready to rock and roll, Commander!",
		"Those zombies don't know what's coming!",
		"Punk's not dead, and neither are we!",
		"Let's shred some zombies!",
		"All amps cranked to the max!"
	],
	"Swat": [
		"Tactical squad on standby, Commander!",
		"Target locked, clearing the sector!",
		"Armor checked and weapons primed!",
		"Breaching perimeter. Stay behind me!",
		"Zero casualties on my watch!"
	],
	"Worker": [
		"Time to do some heavy demolition!",
		"Drill primed and ready to bore through skulls!",
		"Ain't no zombie breaking through my barricade!",
		"Hard hat on, let's smash some skulls!",
		"Built tough, like a reinforced bunker!",
		"Clock in and wipe them out!"
	],
	"Suit": [
		"Mission parameters acknowledged.",
		"Eliminating the undead with elegance.",
		"They will never see the strike coming.",
		"Class, precision, and complete lethality.",
		"Undercover operation underway."
	],
	"King": [
		"By royal decree, this realm shall survive!",
		"Bow before humanity's resurgence!",
		"Our crown does not waver in the dark!",
		"Charge with honor, valiant warriors!",
		"The throne demands victory!"
	],
	"Adventurer": [
		"New wasteland uncharted? Let's explore!",
		"Packed my gear, ready for anything out there!",
		"I've survived wilder expeditions than this!",
		"Adventure awaits in the apocalypse!",
		"Keep your eyes sharp on the horizon!"
	]
}

func tap_hero() -> void:
	if _is_cheering:
		return
	_is_cheering = true
	SoundManager.play_pop(self)
	
	if anim_player and anim_player.has_animation("wave"):
		anim_player.play("wave", 0.25)
	
	var preset = CharacterManager.get_active_preset()
	var d_list = CHARACTER_DIALOGS.get(preset, DIALOGS)
	var chosen_dialog = d_list[randi() % d_list.size()]
	hero_tapped.emit(chosen_dialog)
	
	# Cheer bounce tween (subtle jump on dais, returns cleanly to base position)
	var tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", _base_pos.y + 0.25, 0.18)
	tween.parallel().tween_property(self, "scale", _base_scale * 1.08, 0.18)
	tween.tween_property(self, "position:y", _base_pos.y, 0.22).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "scale", _base_scale, 0.22)
	await tween.finished
	_is_cheering = false
	if anim_player and not anim_player.is_playing():
		anim_player.play("idle", 0.4)

func _on_tap_area_input_event(_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		tap_hero()
