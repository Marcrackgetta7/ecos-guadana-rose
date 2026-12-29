extends Node

const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"

const SFX_POOL_SIZE: int = 8
const SFX_DIR: String = "res://assets/audio/sfx"
const BGM_DIR: String = "res://assets/audio/bgm"
const SANCTUARY_DIR: String = "res://assets/audio/bgm/sanctuary"

const SILENCE_DB: float = -80.0
const DEFAULT_MUSIC_DB: float = 0.0
const SETTINGS_PATH: String = "user://settings.cfg"
const SFX_VOLUME_DB_OVERRIDES: Dictionary = {
	&"sfx_melee_slash": 16.0
}

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next_index: int = 0
var _sfx_paths: Dictionary = {}
var _sfx_cache: Dictionary = {}

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_index: int = 0
var _bgm_paths: Dictionary = {}
var _sanctuary_paths: Array[String] = []
var _last_sanctuary_path: String = ""
var _current_bgm_id: StringName = &""
var _sanctuary_mode: bool = false
var _bgm_tween: Tween = null


func _ready() -> void:
	_setup_players()
	_scan_audio_directories()
	_load_audio_settings()


func _setup_players() -> void:
	for i: int in range(SFX_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.bus = BUS_SFX
		add_child(player)
		_sfx_pool.append(player)

	for i: int in range(2):
		var music_player: AudioStreamPlayer = AudioStreamPlayer.new()
		music_player.name = "BgmPlayer_%d" % i
		music_player.bus = BUS_MUSIC
		music_player.volume_db = SILENCE_DB
		music_player.finished.connect(_on_bgm_finished.bind(i))
		add_child(music_player)
		_bgm_players.append(music_player)


func _scan_audio_directories() -> void:
	_sfx_paths = _collect_audio_map(SFX_DIR, ".wav")
	_bgm_paths = _collect_audio_map(BGM_DIR, ".ogg")
	_sanctuary_paths.clear()
	var sanctuary_map: Dictionary = _collect_audio_map(SANCTUARY_DIR, ".ogg")
	var sorted_keys: Array = sanctuary_map.keys()
	sorted_keys.sort()
	for key_variant: Variant in sorted_keys:
		_sanctuary_paths.append(str(sanctuary_map[key_variant]))


func _collect_audio_map(dir_path: String, extension: String) -> Dictionary:
	var result: Dictionary = {}
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return result

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir():
			var normalized: String = entry
			if normalized.ends_with(".remap"):
				normalized = normalized.trim_suffix(".remap")
			if normalized.ends_with(extension) and not normalized.ends_with(".import"):
				var base_id: StringName = StringName(normalized.get_basename())
				if not result.has(base_id):
					result[base_id] = dir_path.path_join(normalized)
		entry = dir.get_next()
	dir.list_dir_end()
	return result


func play_sfx(sfx_id: StringName, pitch_jitter: float = 0.05) -> void:
	var stream: AudioStream = _get_sfx_stream(sfx_id)
	if stream == null or _sfx_pool.is_empty():
		return

	var player: AudioStreamPlayer = _acquire_sfx_player()
	player.stream = stream
	player.bus = BUS_SFX
	player.volume_db = float(SFX_VOLUME_DB_OVERRIDES.get(sfx_id, 0.0))
	var jitter: float = absf(pitch_jitter)
	player.pitch_scale = maxf(0.05, 1.0 + randf_range(-jitter, jitter))
	player.play()


func play_bgm(track_id: StringName, fade_sec: float = 0.45, target_db_offset: float = 0.0) -> void:
	_sanctuary_mode = false
	var target_db: float = DEFAULT_MUSIC_DB + target_db_offset
	if _current_bgm_id == track_id and _bgm_players[_active_bgm_index].playing:
		_fade_active_bgm_to(target_db, fade_sec)
		return

	if not _bgm_paths.has(track_id):
		push_warning("[AudioManager] BGM no encontrado: %s" % String(track_id))
		return

	var path: String = str(_bgm_paths[track_id])
	var stream: AudioStream = ResourceLoader.load(path) as AudioStream
	if stream == null:
		push_warning("[AudioManager] No se pudo cargar BGM: %s" % path)
		return

	_set_ogg_loop(stream, true)
	_crossfade_to(stream, track_id, fade_sec, target_db)


func play_sanctuary_playlist(fade_sec: float = 0.45, target_db_offset: float = 0.0) -> void:
	if _sanctuary_paths.is_empty():
		push_warning("[AudioManager] Playlist de santuario vacia")
		return

	_sanctuary_mode = true
	var next_path: String = _pick_next_sanctuary_path()
	var stream: AudioStream = ResourceLoader.load(next_path) as AudioStream
	if stream == null:
		push_warning("[AudioManager] No se pudo cargar tema de santuario: %s" % next_path)
		return

	_last_sanctuary_path = next_path
	_set_ogg_loop(stream, false)
	var track_id: StringName = StringName(next_path.get_file().get_basename())
	_crossfade_to(stream, track_id, fade_sec, DEFAULT_MUSIC_DB + target_db_offset)


func stop_bgm(fade_sec: float = 0.5) -> void:
	_sanctuary_mode = false
	_current_bgm_id = &""
	_kill_bgm_tween()

	var current_player: AudioStreamPlayer = _bgm_players[_active_bgm_index]
	var other_player: AudioStreamPlayer = _bgm_players[1 - _active_bgm_index]
	other_player.stop()
	other_player.volume_db = SILENCE_DB

	if not current_player.playing:
		current_player.volume_db = SILENCE_DB
		return

	if fade_sec <= 0.0:
		current_player.stop()
		current_player.volume_db = SILENCE_DB
		return

	_bgm_tween = create_tween()
	_bgm_tween.tween_property(current_player, "volume_db", SILENCE_DB, fade_sec)
	_bgm_tween.tween_callback(current_player.stop)


func set_bus_volume_db(bus_name: StringName, volume_db: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, volume_db)


func get_bus_volume_db(bus_name: StringName) -> float:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		return AudioServer.get_bus_volume_db(bus_idx)
	return 0.0


func set_bus_volume_linear(bus_name: StringName, value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.0001, clamped)))
		AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)
	_save_audio_settings()


func get_bus_volume_linear(bus_name: StringName) -> float:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		if AudioServer.is_bus_mute(bus_idx):
			return 0.0
		return clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_idx)), 0.0, 1.0)
	return 1.0


func _load_audio_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for bus: StringName in [BUS_MASTER, BUS_MUSIC, BUS_SFX]:
		var key: String = String(bus)
		if cfg.has_section_key("audio", key):
			var val: float = clampf(float(cfg.get_value("audio", key, 1.0)), 0.0, 1.0)
			var bus_idx: int = AudioServer.get_bus_index(bus)
			if bus_idx >= 0:
				AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.0001, val)))
				AudioServer.set_bus_mute(bus_idx, val <= 0.001)


func _save_audio_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for bus: StringName in [BUS_MASTER, BUS_MUSIC, BUS_SFX]:
		cfg.set_value("audio", String(bus), get_bus_volume_linear(bus))
	cfg.save(SETTINGS_PATH)


func get_sfx_count() -> int:
	return _sfx_paths.size()


func get_bgm_count() -> int:
	return _bgm_paths.size()


func get_sanctuary_track_count() -> int:
	return _sanctuary_paths.size()


func verify_sfx_loaded(sfx_id: StringName) -> bool:
	return _get_sfx_stream(sfx_id) != null


func _get_sfx_stream(sfx_id: StringName) -> AudioStream:
	if _sfx_cache.has(sfx_id):
		return _sfx_cache[sfx_id] as AudioStream

	if not _sfx_paths.has(sfx_id):
		push_warning("[AudioManager] SFX no encontrado: %s" % String(sfx_id))
		return null

	var path: String = str(_sfx_paths[sfx_id])
	var stream: AudioStream = ResourceLoader.load(path) as AudioStream
	if stream != null:
		_sfx_cache[sfx_id] = stream
	return stream


func _acquire_sfx_player() -> AudioStreamPlayer:
	for i: int in range(_sfx_pool.size()):
		var candidate: AudioStreamPlayer = _sfx_pool[i]
		if not candidate.playing:
			_sfx_next_index = (i + 1) % _sfx_pool.size()
			return candidate

	var player: AudioStreamPlayer = _sfx_pool[_sfx_next_index]
	_sfx_next_index = (_sfx_next_index + 1) % _sfx_pool.size()
	return player


func _pick_next_sanctuary_path() -> String:
	if _sanctuary_paths.size() == 1:
		return _sanctuary_paths[0]

	var candidates: Array[String] = []
	for path: String in _sanctuary_paths:
		if path != _last_sanctuary_path:
			candidates.append(path)
	return candidates[randi() % candidates.size()]


func _fade_active_bgm_to(target_db: float, fade_sec: float) -> void:
	var active_player: AudioStreamPlayer = _bgm_players[_active_bgm_index]
	if is_equal_approx(active_player.volume_db, target_db):
		return
	_kill_bgm_tween()
	if fade_sec <= 0.0:
		active_player.volume_db = target_db
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(active_player, "volume_db", target_db, fade_sec)


func _crossfade_to(stream: AudioStream, track_id: StringName, fade_sec: float, target_db: float = DEFAULT_MUSIC_DB) -> void:
	_kill_bgm_tween()
	var outgoing: AudioStreamPlayer = _bgm_players[_active_bgm_index]
	_active_bgm_index = 1 - _active_bgm_index
	var incoming: AudioStreamPlayer = _bgm_players[_active_bgm_index]

	incoming.stop()
	incoming.stream = stream
	incoming.volume_db = SILENCE_DB if fade_sec > 0.0 else target_db
	incoming.play()
	_current_bgm_id = track_id

	if fade_sec <= 0.0:
		outgoing.stop()
		outgoing.volume_db = SILENCE_DB
		return

	_bgm_tween = create_tween()
	_bgm_tween.set_parallel(true)
	_bgm_tween.tween_property(incoming, "volume_db", target_db, fade_sec)
	if outgoing.playing:
		_bgm_tween.tween_property(outgoing, "volume_db", SILENCE_DB, fade_sec)
		_bgm_tween.chain().tween_callback(outgoing.stop)


func _on_bgm_finished(player_index: int) -> void:
	if _sanctuary_mode and player_index == _active_bgm_index:
		play_sanctuary_playlist(0.8)


func _set_ogg_loop(stream: AudioStream, enabled: bool) -> void:
	if stream is AudioStreamOggVorbis:
		var ogg_stream: AudioStreamOggVorbis = stream as AudioStreamOggVorbis
		ogg_stream.loop = enabled


func _kill_bgm_tween() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
		_bgm_tween = null
