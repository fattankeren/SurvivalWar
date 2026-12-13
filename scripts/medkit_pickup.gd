class_name MedkitPickup
extends Node3D

## 3D floating and rotating medkit pickup item on the highway.
@export var base_height: float = 0.72
@export var bob_amplitude: float = 0.12
@export var bob_speed: float = 3.2
@export var rotate_speed: float = 2.2
@export var heal_amount: int = 3 # Restores 3 HP (30% of max 10 HP)

var _time: float = 0.0
var is_collected: bool = false

@onready var model_node: Node3D = $Model
@onready var ground_ring: MeshInstance3D = $GroundRing
@onready var omni_light: OmniLight3D = $OmniLight3D
@onready var sparkles: CPUParticles3D = get_node_or_null("Sparkles")

func _ready() -> void:
	_time = randf() * TAU
	if model_node:
		model_node.rotation.y = randf() * TAU

func _process(delta: float) -> void:
	if is_collected:
		return
		
	_time += delta
	
	# Smooth floating & levitation
	if model_node:
		model_node.position.y = base_height + sin(_time * bob_speed) * bob_amplitude
		model_node.rotation.y += delta * rotate_speed
		# Dynamic aerodynamic tilting (subtle hover sway)
		model_node.rotation.z = sin(_time * 2.2) * 0.06
		model_node.rotation.x = cos(_time * 2.6) * 0.05
		
	# Ground aura ring pulsing
	if ground_ring:
		var pulse: float = 1.0 + sin(_time * bob_speed) * 0.18
		ground_ring.scale = Vector3(pulse, 1.0, pulse)

func collect() -> void:
	if is_collected:
		return
	is_collected = true
	
	if sparkles:
		sparkles.emitting = false
	
	# Burst collection feedback tween
	var tween = create_tween().set_parallel(true)
	if model_node:
		tween.tween_property(model_node, "position:y", base_height + 0.65, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(model_node, "scale", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if ground_ring:
		tween.tween_property(ground_ring, "scale", Vector3(2.4, 1.0, 2.4), 0.28)
		var mat = ground_ring.material_override
		if mat is StandardMaterial3D:
			tween.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	if omni_light:
		tween.tween_property(omni_light, "light_energy", 3.2, 0.12)
		tween.chain().tween_property(omni_light, "light_energy", 0.0, 0.2)
		
	await tween.finished
	queue_free()
