extends Node

## Optional on-demand HD artwork packs (hd-2x.pck / hd-3x.pck) for Android
## and Desktop builds, hosted on GitHub Releases.
##
## Web/PWA builds stay on the slim 1x bundle for now (GitHub Releases does
## not serve permissive CORS headers for browser fetches).

const PACK_DIR := "user://packs"
const VALID_TIERS := ["2x", "3x"]
const PACK_URLS := {
	"2x": "https://github.com/ChipCreates/wordsprout-godot/releases/latest/download/hd-2x.pck",
	"3x": "https://github.com/ChipCreates/wordsprout-godot/releases/latest/download/hd-3x.pck",
}
const PACK_LABELS := {
	"2x": "HD 2x Artwork Pack",
	"3x": "Ultra 3x Artwork Pack",
}
const PACK_SIZE_HINTS := {
	"2x": "~850 MB",
	"3x": "~1.6 GB",
}

signal pack_state_changed(tier: String)
signal download_progress(tier: String, bytes_received: int, bytes_total: int)
signal download_finished(tier: String, ok: bool, message: String)

var _http: HTTPRequest
var _active_tier := ""
var _last_reported_bytes := -1

func _ready() -> void:
	set_process(false)
	if not is_supported_platform():
		return
	for tier in VALID_TIERS:
		var path := pack_path(tier)
		if FileAccess.file_exists(path):
			var mounted := ProjectSettings.load_resource_pack(path, true)
			if not mounted:
				push_warning("HDContent: failed to mount %s" % path)

func _process(_delta: float) -> void:
	if _http == null or _active_tier.is_empty():
		set_process(false)
		return
	var received := _http.get_downloaded_bytes()
	var total := _http.get_body_size()
	if received != _last_reported_bytes:
		_last_reported_bytes = received
		download_progress.emit(_active_tier, received, total)

static func is_supported_platform() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless"

static func is_valid_tier(tier: String) -> bool:
	return VALID_TIERS.has(tier)

static func pack_path(tier: String) -> String:
	if not is_valid_tier(tier):
		return ""
	return "%s/hd-%s.pck" % [PACK_DIR, tier]

static func pack_label(tier: String) -> String:
	return str(PACK_LABELS.get(tier, "HD Artwork Pack"))

static func pack_size_hint(tier: String) -> String:
	return str(PACK_SIZE_HINTS.get(tier, ""))

static func pack_url(tier: String) -> String:
	return str(PACK_URLS.get(tier, ""))

static func available_tiers() -> Array[String]:
	if OS.has_feature("web"):
		return []
	if OS.has_feature("android"):
		return ["2x"]
	return ["2x", "3x"]

static func tier_for_scale(scale: float, is_android: bool = false, is_web: bool = false) -> String:
	if is_web:
		return ""
	if not is_android and scale >= 2.5:
		return "3x"
	if scale >= 1.5:
		return "2x"
	return ""

func recommended_tier() -> String:
	if not is_supported_platform():
		return ""
	var scale := 1.0
	if DisplayServer.get_name() != "headless":
		scale = maxf(DisplayServer.screen_get_scale(), float(DisplayServer.screen_get_dpi()) / 96.0)
	return tier_for_scale(scale, OS.has_feature("android"), OS.has_feature("web"))

func is_pack_installed(tier: String) -> bool:
	var path := pack_path(tier)
	return not path.is_empty() and FileAccess.file_exists(path)

func get_installed_tier() -> String:
	if is_pack_installed("3x"):
		return "3x"
	if is_pack_installed("2x"):
		return "2x"
	return ""

func is_downloading() -> bool:
	return not _active_tier.is_empty()

func get_active_download_tier() -> String:
	return _active_tier

func should_prompt() -> bool:
	if not is_supported_platform():
		return false
	var tier := recommended_tier()
	if tier.is_empty():
		return false
	if is_pack_installed(tier) or (tier == "2x" and is_pack_installed("3x")):
		return false
	if bool(GameState.data.get("hd_pack_prompt_dismissed", false)):
		return false
	return true

func dismiss_prompt() -> void:
	GameState.data["hd_pack_prompt_dismissed"] = true
	GameState.save_data()

func download_pack(tier: String) -> bool:
	if not is_supported_platform():
		download_finished.emit(tier, false, "HD artwork packs are not available on this platform.")
		return false
	if not is_valid_tier(tier):
		download_finished.emit(tier, false, "Unknown artwork pack tier: %s" % tier)
		return false
	if OS.has_feature("android") and tier == "3x":
		download_finished.emit(tier, false, "Android devices use the 2x HD artwork pack.")
		return false
	if is_downloading():
		return false
	var url := pack_url(tier)
	if url.is_empty():
		download_finished.emit(tier, false, "No download URL configured for %s." % tier)
		return false
	var dir_err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PACK_DIR))
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		download_finished.emit(tier, false, "Could not create pack folder (error %d)." % dir_err)
		return false

	if _http != null and is_instance_valid(_http):
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.max_redirects = 8
	var tmp_path := pack_path(tier) + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	_http.download_file = tmp_path
	_http.request_completed.connect(_on_download_completed.bind(tier, tmp_path))
	add_child(_http)

	_active_tier = tier
	_last_reported_bytes = -1
	set_process(true)
	var err := _http.request(url)
	if err != OK:
		_cleanup_http()
		_active_tier = ""
		download_finished.emit(tier, false, "Could not start download (error %d)." % err)
		return false
	pack_state_changed.emit(tier)
	return true

func cancel_download() -> void:
	if _active_tier.is_empty():
		return
	var tier := _active_tier
	var tmp_path := pack_path(tier) + ".tmp"
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()
	_cleanup_http()
	_active_tier = ""
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	pack_state_changed.emit(tier)
	download_finished.emit(tier, false, "Download cancelled.")

func remove_pack(tier: String) -> bool:
	if not is_valid_tier(tier):
		return false
	if _active_tier == tier:
		cancel_download()
	var path := pack_path(tier)
	if not FileAccess.file_exists(path):
		return false
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if err != OK:
		return false
	pack_state_changed.emit(tier)
	return true

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, tier: String, tmp_path: String) -> void:
	_cleanup_http()
	_active_tier = ""
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(pack_path(tier))
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
		pack_state_changed.emit(tier)
		var detail := "Download failed (HTTP %d)." % response_code if response_code > 0 else "Download failed (network error %d)." % result
		download_finished.emit(tier, false, detail)
		return
	var file := FileAccess.open(tmp_path, FileAccess.READ)
	var size := file.get_length() if file != null else 0
	if file != null:
		file.close()
	if size <= 0:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
		pack_state_changed.emit(tier)
		download_finished.emit(tier, false, "Downloaded pack was empty.")
		return
	if FileAccess.file_exists(pack_path(tier)):
		DirAccess.remove_absolute(abs_dst)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		pack_state_changed.emit(tier)
		download_finished.emit(tier, false, "Could not save pack (error %d)." % rename_err)
		return
	var mounted := ProjectSettings.load_resource_pack(pack_path(tier), true)
	pack_state_changed.emit(tier)
	if mounted:
		download_finished.emit(tier, true, "%s installed. Restart or reload for all textures." % pack_label(tier))
	else:
		download_finished.emit(tier, false, "Pack saved, but could not be mounted right now.")

func _cleanup_http() -> void:
	set_process(false)
	if _http != null and is_instance_valid(_http):
		_http.queue_free()
	_http = null

static func format_bytes(bytes: int) -> String:
	if bytes < 0:
		return "0 B"
	var value := float(bytes)
	if value < 1024.0:
		return "%d B" % bytes
	value /= 1024.0
	if value < 1024.0:
		return "%.1f KB" % value
	value /= 1024.0
	if value < 1024.0:
		return "%.1f MB" % value
	value /= 1024.0
	return "%.2f GB" % value
