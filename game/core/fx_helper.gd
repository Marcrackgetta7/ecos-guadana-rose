class_name FxHelper
extends RefCounted

const CameraShakerScript = preload("res://core/camera_shaker.gd")


static func spawn_burst(parent: Node, world_pos: Vector2, color: Color, amount: int = 8) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var particles: CPUParticles2D = CPUParticles2D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = amount
	particles.lifetime = 0.24
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 32.0
	particles.initial_velocity_max = 92.0
	particles.scale_amount_min = 1.5
	particles.scale_amount_max = 3.0
	particles.color = color
	particles.global_position = world_pos
	parent.add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


static func attach_camera_shaker(cam: Camera2D) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	if cam.has_node("CameraShaker"):
		return
	var shaker: Node = CameraShakerScript.new()
	shaker.name = "CameraShaker"
	cam.add_child(shaker)
