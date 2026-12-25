extends Node

const SECRETS_PATH: String = "res://config/supabase_secrets.cfg"
const DEFAULT_APP_VERSION: String = "0.1.0"

var _url: String = ""
var _anon_key: String = ""
var _is_configured: bool = false


func _ready() -> void:
	load_credentials()


func load_credentials() -> bool:
	if not FileAccess.file_exists(SECRETS_PATH):
		_is_configured = false
		print("[SUPABASE] Modo offline")
		return false

	var config: ConfigFile = ConfigFile.new()
	var err: Error = config.load(SECRETS_PATH)
	if err != OK:
		_is_configured = false
		print("[SUPABASE] Modo offline")
		return false

	_url = str(config.get_value("supabase", "url", "")).strip_edges().trim_suffix("/")
	_anon_key = str(config.get_value("supabase", "anon_key", "")).strip_edges()
	_is_configured = not _url.is_empty() and not _anon_key.is_empty()
	if not _is_configured:
		print("[SUPABASE] Modo offline")
	return _is_configured


func is_configured() -> bool:
	return _is_configured


func get_endpoint_url() -> String:
	return _url


func sync_save(save_data: Dictionary) -> void:
	if not _is_configured:
		return

	var payload: Dictionary = {
		"profile_id": str(save_data.get("profile_id", GameState.current_profile_id)),
		"schema_version": int(save_data.get("schema_version", 1)),
		"app_version": str(save_data.get("app_version", DEFAULT_APP_VERSION)),
		"save_payload": save_data,
		"updated_at": str(save_data.get("updated_at", Time.get_datetime_string_from_system(true, false) + "Z"))
	}
	var endpoint: String = "%s/rest/v1/player_saves?on_conflict=profile_id" % _url
	var headers: PackedStringArray = _build_headers(true)
	_send_post("sync_save", endpoint, headers, payload)


func submit_qa_report(report: Dictionary) -> void:
	if not _is_configured:
		return

	var raw_category: String = str(report.get("category", "bug")).to_lower()
	var mapped_type: String = "bug"
	if raw_category == "ui" or raw_category == "text":
		mapped_type = "text"
	elif raw_category == "idea":
		mapped_type = "idea"
	elif raw_category == "balance":
		mapped_type = "balance"

	var pos_val: Variant = report.get("player_pos", "")
	var comment_text: String = str(report.get("note", report.get("comment", ""))).strip_edges()
	if comment_text.is_empty():
		comment_text = "[%s] Reporte sin nota" % str(report.get("category", "General"))

	var payload: Dictionary = {
		"reporter": "San",
		"app_version": DEFAULT_APP_VERSION,
		"report_type": mapped_type,
		"severity": "medium",
		"comment": comment_text,
		"scene_name": str(report.get("scene", SceneRouter.current_scene_path)),
		"player_mode": "top_down",
		"player_pos": str(pos_val),
		"rift_seed": str(report.get("rift_seed", "")),
		"status": "open"
	}
	var endpoint: String = "%s/rest/v1/qa_reports" % _url
	var headers: PackedStringArray = _build_headers(false)
	_send_post("submit_qa_report", endpoint, headers, payload)


func _build_headers(include_merge_prefer: bool) -> PackedStringArray:
	var headers: PackedStringArray = PackedStringArray([
		"apikey: %s" % _anon_key,
		"Authorization: Bearer %s" % _anon_key,
		"Content-Type: application/json"
	])
	if include_merge_prefer:
		headers.append("Prefer: resolution=merge-duplicates")
	return headers


func _send_post(op_name: String, endpoint: String, headers: PackedStringArray, payload: Dictionary) -> void:
	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(_on_request_completed.bind(op_name, http))
	var body: String = JSON.stringify(payload)
	var err: Error = http.request(endpoint, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		print("[SUPABASE] %s fallback offline (0)" % op_name)
		http.queue_free()


func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	_body: PackedByteArray,
	op_name: String,
	http: HTTPRequest
) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		print("[SUPABASE] %s OK (%d)" % [op_name, response_code])
	else:
		print("[SUPABASE] %s fallback offline (%d)" % [op_name, response_code])
	if is_instance_valid(http):
		http.queue_free()
