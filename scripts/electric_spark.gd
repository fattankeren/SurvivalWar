extends Node3D

@onready var particles: CPUParticles3D = get_node_or_null("CPUParticles3D")
@onready var embers: CPUParticles3D = get_node_or_null("FireEmbers")
@onready var light: OmniLight3D = get_node_or_null("OmniLight3D")

var _burst_timer: float = 0.0
var _is_sparking: bool = false
var _spark_duration: float = 0.0
var _flicker_phase: float = 0.0

func _ready() -> void:
	# Burst immediately on start so sparks are active in initial view
	_start_spark_burst(randf_range(0.35, 0.6))

func _start_spark_burst(duration: float) -> void:
	_is_sparking = true
	_spark_duration = duration
	_flicker_phase = randf_range(0.0, 10.0)
	if particles:
		particles.emitting = true
		particles.restart()
	if embers:
		embers.emitting = true
		embers.restart()

func _schedule_next_burst() -> void:
	# Balanced interval: not too frequent, not too infrequent
	_burst_timer = randf_range(1.2, 2.4)
	_is_sparking = false
	if particles:
		particles.emitting = false
	if embers:
		embers.emitting = false
	if light:
		light.light_energy = 0.0

func _process(delta: float) -> void:
	if _is_sparking:
		_spark_duration -= delta
		_flicker_phase += delta * 40.0
		if light:
			var flash = abs(sin(_flicker_phase)) * randf_range(1.4, 2.8)
			light.light_energy = flash
		if _spark_duration <= 0.0:
			_schedule_next_burst()
	else:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_start_spark_burst(randf_range(0.22, 0.38))
