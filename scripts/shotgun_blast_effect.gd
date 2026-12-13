class_name ShotgunBlastEffect
extends Node3D

## One-shot firearm blast: muzzle flash, tracer(s) along the firing direction and a smoke puff.
## Defaults are the shotgun; the silenced pistol passes 1 tracer, no spread and a tiny flash.

const LIFETIME: float = 0.35


var direction: Vector3 = Vector3.FORWARD
var reach: float = 7.0
var pellet_count: int = 7
var spread_amount: float = 0.12
var flash_radius: float = 0.07
var tint: Color = Color(1.0, 0.9, 0.55, 1.0)
var smoke_amount: int = 14
var _time: float = 0.0
var _flash: MeshInstance3D
var _light: OmniLight3D
var _tracers: Array[MeshInstance3D] = []
var _tracer_mat: StandardMaterial3D

static func spawn(parent: Node, muzzle_pos: Vector3, dir: Vector3, range_m: float, pellets: int = 7, spread: float = 0.12, flash_r: float = 0.07, color: Color = Color(1.0, 0.9, 0.55, 1.0)) -> Node3D:
	var effect = load("res://scripts/shotgun_blast_effect.gd").new()
	effect.direction = dir.normalized()
	effect.reach = range_m
	effect.pellet_count = pellets
	effect.spread_amount = spread
	effect.flash_radius = flash_r
	effect.tint = color
	effect.smoke_amount = 14 if pellets > 1 else 0
	parent.add_child(effect)
	effect.global_position = muzzle_pos
	return effect

func _ready() -> void:
	# Bright additive muzzle flash
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = tint.lerp(Color(1.0, 0.8, 0.35), 0.5)
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = flash_radius
	flash_mesh.height = flash_radius * 2.0
	flash_mesh.radial_segments = 8
	flash_mesh.rings = 4
	_flash = MeshInstance3D.new()
	_flash.mesh = flash_mesh
	_flash.material_override = flash_mat
	add_child(_flash)

	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.light_energy = 1.8 * flash_radius / 0.07
	_light.omni_range = 2.5
	add_child(_light)

	# Pellet tracers fanned out in a cone along the firing direction
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.albedo_color = tint
	var side := direction.cross(Vector3.UP).normalized()
	for i in pellet_count:
		var spread := Vector3(randf_range(-spread_amount, spread_amount), randf_range(-0.04, 0.06) * spread_amount / 0.12, 0.0)
		var pellet_dir := (direction + side * spread.x + Vector3.UP * spread.y).normalized()
		var length := reach * (randf_range(0.75, 1.0) if pellet_count > 1 else 1.0)
		var box := BoxMesh.new()
		box.size = Vector3(0.018, 0.018, length)
		var tracer := MeshInstance3D.new()
		tracer.mesh = box
		tracer.material_override = _tracer_mat
		add_child(tracer)
		tracer.look_at_from_position(pellet_dir * length * 0.5, pellet_dir * length, Vector3.UP)
		_tracers.append(tracer)

	# Grey smoke puff drifting forward (none for a suppressed shot)
	if smoke_amount <= 0:
		return
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.amount = smoke_amount
	smoke.lifetime = 0.5
	smoke.explosiveness = 0.9
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.07
	smoke_mesh.height = 0.14
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 3
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mesh.material = smoke_mat
	smoke.mesh = smoke_mesh
	smoke.direction = direction
	smoke.spread = 25.0
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.4
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.85, 0.85, 0.6))
	ramp.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
	smoke.color_ramp = ramp
	add_child(smoke)
	smoke.emitting = true

func _process(delta: float) -> void:
	_time += delta
	var t: float = clampf(_time / LIFETIME, 0.0, 1.0)
	# Flash is very short and punchy; tracers fade a little slower
	var flash_t: float = clampf(_time / 0.08, 0.0, 1.0)
	_flash.scale = Vector3.ONE * lerpf(1.0, 1.5, flash_t)
	_flash.visible = flash_t < 1.0
	_light.light_energy = lerpf(1.8 * flash_radius / 0.07, 0.0, clampf(_time / 0.1, 0.0, 1.0))
	_tracer_mat.albedo_color.a = 1.0 - clampf(_time / 0.14, 0.0, 1.0)
	if t >= 1.0:
		queue_free()
