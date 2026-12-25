extends Node

const SECRETS_PATH: String = "res://config/supabase_secrets.cfg"

var _url: String = ""
var _anon_key: String = ""
var _is_configured: bool = false


func _ready() -> void:
	load_credentials()


func load_credentials() -> bool:
	if not FileAccess.file_exists(SECRETS_PATH):
		_is_configured = false
		return false

	var config: ConfigFile = ConfigFile.new()
	var err: Error = config.load(SECRETS_PATH)
	if err != OK:
		_is_configured = false
		return false

	_url = str(config.get_value("supabase", "url", ""))
	_anon_key = str(config.get_value("supabase", "anon_key", ""))
	_is_configured = not _url.is_empty() and not _anon_key.is_empty()
	return _is_configured


func is_configured() -> bool:
	return _is_configured


func get_endpoint_url() -> String:
	return _url
