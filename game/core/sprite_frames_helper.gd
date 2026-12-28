extends RefCounted


static func _load_sheet(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Texture2D = load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func add_strip_animation(
	frames: SpriteFrames,
	anim_name: StringName,
	sheet: Texture2D,
	frame_size: Vector2i,
	frame_count: int,
	fps: float,
	loop: bool,
	start_col: int = 0
) -> void:
	if sheet == null:
		return
	if frames.has_animation(anim_name):
		frames.remove_animation(anim_name)
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, fps)
	for i: int in range(frame_count):
		var col: int = start_col + i
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * frame_size.x, 0, frame_size.x, frame_size.y)
		frames.add_frame(anim_name, atlas)


static func build_san_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var idle_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_idle.png")
	var walk_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_walk.png")
	var jump_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_jump.png")
	var dash_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_dash.png")
	var melee_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_melee.png")
	var ki_tex: Texture2D = _load_sheet("res://assets/sprites/final/san/san_ki.png")
	var fsize: Vector2i = Vector2i(32, 32)
	add_strip_animation(frames, &"idle", idle_tex, fsize, 4, 6.0, true)
	add_strip_animation(frames, &"walk", walk_tex, fsize, 6, 10.0, true)
	add_strip_animation(frames, &"jump", jump_tex, fsize, 1, 8.0, false, 0)
	add_strip_animation(frames, &"fall", jump_tex, fsize, 1, 8.0, false, 1)
	add_strip_animation(frames, &"dash", dash_tex, fsize, 2, 14.0, true)
	add_strip_animation(frames, &"melee", melee_tex, fsize, 4, 18.0, false)
	add_strip_animation(frames, &"ki", ki_tex, fsize, 3, 14.0, false)
	return frames


static func build_marce_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var idle_tex: Texture2D = _load_sheet("res://assets/sprites/final/marce/marce_idle.png")
	add_strip_animation(frames, &"idle", idle_tex, Vector2i(32, 32), 4, 5.0, true)
	return frames


static func build_drone_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var fsize: Vector2i = Vector2i(24, 24)
	var exprs: Array[String] = ["normal", "happy", "alert", "glitch", "debug"]
	for expr: String in exprs:
		var tex: Texture2D = _load_sheet("res://assets/sprites/final/drone/drone_%s.png" % expr)
		var fps: float = 12.0 if expr == "glitch" else (8.0 if expr == "alert" else 6.0)
		add_strip_animation(frames, StringName(expr), tex, fsize, 4, fps, true)
	return frames


static func build_boss_01_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var fsize: Vector2i = Vector2i(48, 48)
	var idle_tex: Texture2D = _load_sheet("res://assets/sprites/final/boss_01/boss_idle.png")
	var tel_tex: Texture2D = _load_sheet("res://assets/sprites/final/boss_01/boss_telegraph.png")
	var slash_tex: Texture2D = _load_sheet("res://assets/sprites/final/boss_01/boss_slash.png")
	var leap_tex: Texture2D = _load_sheet("res://assets/sprites/final/boss_01/boss_leap.png")
	add_strip_animation(frames, &"idle", idle_tex, fsize, 4, 6.0, true)
	add_strip_animation(frames, &"telegraph", tel_tex, fsize, 3, 8.0, false)
	add_strip_animation(frames, &"slash", slash_tex, fsize, 4, 12.0, false)
	add_strip_animation(frames, &"leap", leap_tex, fsize, 2, 6.0, false)
	return frames
