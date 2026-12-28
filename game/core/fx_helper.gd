class_name FxHelper
extends RefCounted

const CameraShakerScript = preload("res://core/camera_shaker.gd")
const HIT_FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")
const KI_AURA_SHADER: Shader = preload("res://assets/shaders/ki_aura_outline.gdshader")
const GLITCH_RIFT_SHADER: Shader = preload("res://assets/shaders/glitch_rift.gdshader")
const WATER_SHIMMER_SHADER: Shader = preload("res://assets/shaders/water_shimmer.gdshader")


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


static func apply_hit_flash_shader(target: CanvasItem) -> ShaderMaterial:
	if target == null or not is_instance_valid(target):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = HIT_FLASH_SHADER
	mat.set_shader_parameter(&"flash_amount", 0.0)
	target.material = mat
	return mat


static func apply_ki_aura_shader(
	target: CanvasItem,
	outline_color: Color = Color(1.0, 0.164706, 0.521569, 1.0),
	outline_width: float = 1.0,
	pulse_speed: float = 4.0
) -> ShaderMaterial:
	if target == null or not is_instance_valid(target):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = KI_AURA_SHADER
	mat.set_shader_parameter(&"outline_color", outline_color)
	mat.set_shader_parameter(&"outline_width", outline_width)
	mat.set_shader_parameter(&"pulse_speed", pulse_speed)
	mat.set_shader_parameter(&"flash_amount", 0.0)
	target.material = mat
	return mat


static func apply_glitch_rift_shader(
	target: CanvasItem,
	tint_color: Color = Color(1.0, 0.164706, 0.521569, 1.0),
	glitch_strength: float = 0.35,
	scanline_alpha: float = 0.18
) -> ShaderMaterial:
	if target == null or not is_instance_valid(target):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GLITCH_RIFT_SHADER
	mat.set_shader_parameter(&"tint_color", tint_color)
	mat.set_shader_parameter(&"glitch_strength", glitch_strength)
	mat.set_shader_parameter(&"scanline_alpha", scanline_alpha)
	target.material = mat
	return mat


static func apply_water_shimmer_shader(
	target: CanvasItem,
	shimmer_color: Color = Color(0.65, 0.95, 1.0, 0.28),
	wave_speed: float = 1.8,
	wave_density: float = 16.0
) -> ShaderMaterial:
	if target == null or not is_instance_valid(target):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = WATER_SHIMMER_SHADER
	mat.set_shader_parameter(&"shimmer_color", shimmer_color)
	mat.set_shader_parameter(&"wave_speed", wave_speed)
	mat.set_shader_parameter(&"wave_density", wave_density)
	target.material = mat
	return mat


static func trigger_hit_flash(
	target: CanvasItem,
	color: Color = Color(1.0, 0.92, 0.96, 1.0),
	duration: float = 0.10
) -> void:
	if target == null or not is_instance_valid(target):
		return
	var mat: ShaderMaterial = target.material as ShaderMaterial
	if mat == null:
		mat = apply_hit_flash_shader(target)
	if mat == null:
		return
	if target.has_meta(&"hit_flash_tween"):
		var prev_tw: Tween = target.get_meta(&"hit_flash_tween") as Tween
		if prev_tw != null and prev_tw.is_valid():
			prev_tw.kill()
	mat.set_shader_parameter(&"flash_color", color)
	mat.set_shader_parameter(&"flash_amount", 1.0)
	var tw: Tween = target.create_tween()
	tw.tween_method(
		func(val: float) -> void:
			if is_instance_valid(mat):
				mat.set_shader_parameter(&"flash_amount", val),
		1.0,
		0.0,
		duration
	)
	target.set_meta(&"hit_flash_tween", tw)


static func spawn_dash_afterimage(source_sprite: Node2D, tint: Color, lifetime: float = 0.22) -> void:
	if source_sprite == null or not is_instance_valid(source_sprite):
		return
	var src_parent: Node = source_sprite.get_parent()
	if src_parent == null or not is_instance_valid(src_parent):
		return
	var world_parent: Node = src_parent
	if src_parent.is_in_group("player") and src_parent.get_parent() != null:
		world_parent = src_parent.get_parent()

	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.global_position = source_sprite.global_position
	ghost.global_rotation = source_sprite.global_rotation
	ghost.global_scale = source_sprite.global_scale
	ghost.z_index = source_sprite.z_index - 1
	ghost.modulate = Color(tint.r, tint.g, tint.b, 0.65)

	if source_sprite is AnimatedSprite2D:
		var anim_sprite: AnimatedSprite2D = source_sprite as AnimatedSprite2D
		if anim_sprite.sprite_frames == null:
			ghost.queue_free()
			return
		var tex: Texture2D = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
		if tex == null:
			ghost.queue_free()
			return
		ghost.texture = tex
		ghost.flip_h = anim_sprite.flip_h
		ghost.flip_v = anim_sprite.flip_v
		ghost.centered = anim_sprite.centered
		ghost.offset = anim_sprite.offset
	elif source_sprite is Sprite2D:
		var spr: Sprite2D = source_sprite as Sprite2D
		if spr.texture == null:
			ghost.queue_free()
			return
		ghost.texture = spr.texture
		ghost.hframes = spr.hframes
		ghost.vframes = spr.vframes
		ghost.frame = spr.frame
		ghost.region_enabled = spr.region_enabled
		ghost.region_rect = spr.region_rect
		ghost.flip_h = spr.flip_h
		ghost.flip_v = spr.flip_v
		ghost.centered = spr.centered
		ghost.offset = spr.offset
	else:
		ghost.queue_free()
		return

	world_parent.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, lifetime)
	tw.tween_callback(ghost.queue_free)
