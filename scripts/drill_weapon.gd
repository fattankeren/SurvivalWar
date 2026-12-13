class_name DrillWeapon
extends Node3D

@onready var drill_model: Node3D = get_node_or_null("DrillModel")
@onready var drill_glint: OmniLight3D = get_node_or_null("DrillGlint")
@onready var drill_sparks: CPUParticles3D = get_node_or_null("DrillSparks")

var _base_pos: Vector3 = Vector3(-2.2, -3.6, -0.1)
var _is_drilling: bool = false
var _drill_time: float = 0.0

func _ready() -> void:
	if drill_model:
		_base_pos = drill_model.position

func _process(delta: float) -> void:
	if _is_drilling:
		_drill_time += delta
		# Rapid high-torque boring vibration (intense mechanical kickback)
		var punch_x = sin(_drill_time * 190.0) * 0.45 # Reciprocating bit boring pulse
		var jitter_y = cos(_drill_time * 160.0) * 0.12
		var jitter_z = sin(_drill_time * 220.0) * 0.12
		if drill_model:
			drill_model.position = _base_pos + Vector3(punch_x, jitter_y, jitter_z)
		if drill_glint:
			drill_glint.light_energy = 1.8 + sin(_drill_time * 90.0) * 0.8
	elif drill_model and drill_model.position != _base_pos:
		drill_model.position = _base_pos
		if drill_glint:
			drill_glint.light_energy = 0.6

func start_drilling() -> void:
	_is_drilling = true
	_drill_time = 0.0
	if drill_sparks:
		drill_sparks.emitting = true
	if drill_glint:
		drill_glint.light_energy = 2.2

func stop_drilling() -> void:
	_is_drilling = false
	if drill_sparks:
		drill_sparks.emitting = false
	if drill_model:
		drill_model.position = _base_pos
	if drill_glint:
		drill_glint.light_energy = 0.6
