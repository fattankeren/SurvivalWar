extends Node3D

@export var base_energy: float = 1.6
@export var min_energy: float = 0.2
@export var max_energy: float = 2.2
@export var flicker_speed: float = 12.0
@export var has_dropout: bool = true

@onready var light: Light3D = get_node_or_null("OmniLight3D")
@onready var emissive_mesh: MeshInstance3D = get_node_or_null("Bulb")

var _noise_seed: float = 0.0
var _dropout_timer: float = 2.0
var _dropout_duration: float = 0.0

func _ready() -> void:
	_noise_seed = randf() * 100.0
	_dropout_timer = randf_range(1.5, 4.5)

func _process(delta: float) -> void:
	_noise_seed += delta * flicker_speed
	
	if has_dropout:
		_dropout_timer -= delta
		if _dropout_timer <= 0.0:
			if _dropout_duration <= 0.0:
				_dropout_duration = randf_range(0.06, 0.22)
			else:
				_dropout_duration -= delta
				if _dropout_duration <= 0.0:
					_dropout_timer = randf_range(2.5, 6.5)
	
	var energy = base_energy
	if _dropout_duration > 0.0:
		energy = min_energy * 0.15
	else:
		var jitter = sin(_noise_seed * 1.7) * 0.25 + cos(_noise_seed * 4.3) * 0.15 + (randf() - 0.5) * 0.1
		energy = clampf(base_energy + jitter, min_energy, max_energy)
		
	if light:
		light.light_energy = energy
