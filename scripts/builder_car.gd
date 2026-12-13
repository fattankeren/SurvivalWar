class_name BuilderCar
extends Node3D

@onready var vehicle_body: Node3D = $VehicleBody
@onready var exhaust_smoke: CPUParticles3D = get_node_or_null("VehicleBody/ExhaustSmoke")
@onready var plow_sparks: CPUParticles3D = get_node_or_null("VehicleBody/PlowSparks")
@onready var headlight_left: SpotLight3D = get_node_or_null("VehicleBody/HeadlightLeft")
@onready var headlight_right: SpotLight3D = get_node_or_null("VehicleBody/HeadlightRight")
@onready var beacon_light: OmniLight3D = get_node_or_null("VehicleBody/BeaconLight")
@onready var driver_mount: Marker3D = get_node_or_null("VehicleBody/DriverMount")

var current_steer_yaw: float = 0.0
var _engine_time: float = 0.0

func _ready() -> void:
	if exhaust_smoke:
		exhaust_smoke.emitting = true

func update_driving(delta: float, _forward_speed: float, steer_ratio: float) -> void:
	_engine_time += delta
	
	# 1. Steer chassis yaw tilt
	var target_yaw = -steer_ratio * deg_to_rad(6.0)
	current_steer_yaw = lerpf(current_steer_yaw, target_yaw, delta * 10.0)
	
	# 2. Heavy diesel engine vibration & track rumble
	if vehicle_body:
		var engine_jitter_y = sin(_engine_time * 50.0) * 0.009
		var engine_jitter_x = cos(_engine_time * 42.0) * 0.004
		var suspension_roll = -steer_ratio * deg_to_rad(5.5)
		var suspension_pitch = -0.02 + sin(_engine_time * 14.0) * 0.008
		
		vehicle_body.position.y = engine_jitter_y
		vehicle_body.position.x = engine_jitter_x
		vehicle_body.rotation.z = lerpf(vehicle_body.rotation.z, suspension_roll, delta * 8.0)
		vehicle_body.rotation.y = current_steer_yaw
		vehicle_body.rotation.x = suspension_pitch

	# 3. Flashing emergency roof beacon light
	if beacon_light:
		var strobe = sin(_engine_time * 18.0)
		beacon_light.light_energy = 3.5 if strobe > 0.0 else 0.5
		beacon_light.visible = true

func trigger_impact_fx() -> void:
	if plow_sparks:
		plow_sparks.restart()
		plow_sparks.emitting = true
	# Temporary body recoil jolt
	if vehicle_body:
		vehicle_body.position.z += 0.12
		var tween = create_tween()
		tween.tween_property(vehicle_body, "position:z", 0.0, 0.14)
