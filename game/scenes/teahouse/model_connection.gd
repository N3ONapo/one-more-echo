extends RefCounted
## Both gameplay ports and the connection test share one profile.
const FILE := "user://npc.cfg"
const DEFAULT_ENDPOINT := "http://127.0.0.1:18742/v1/chat/completions"
const DEFAULT_MODEL := "youyisheng-npc"
static var bundled: Node
static var revision := 0
static var _session_key := ""
static var _key_endpoint := ""

static func is_loopback(url: String) -> bool:
	var host := url.get_slice("://", 1).get_slice("/", 0).to_lower()
	return host.get_slice(":", 0) in ["localhost", "127.0.0.1"] or host == "[::1]" or host.begins_with("[::1]:")

static func read_config() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	var legacy := str(cfg.get_value("npc", "endpoint", DEFAULT_ENDPOINT))
	var legacy_model := str(cfg.get_value("npc", "model", DEFAULT_MODEL))
	var remote := not legacy.is_empty() and not is_loopback(legacy)
	var default_mode := "api" if remote else "local"
	if is_instance_valid(bundled) and bundled.available and legacy == DEFAULT_ENDPOINT and legacy_model == DEFAULT_MODEL:
		default_mode = "bundled"
	var data := {
		"mode": cfg.get_value("connection", "mode", default_mode),
		"local_endpoint": cfg.get_value("connection", "local_endpoint", DEFAULT_ENDPOINT if remote else legacy),
		"local_model": cfg.get_value("connection", "local_model", DEFAULT_MODEL if remote else legacy_model),
		"api_endpoint": cfg.get_value("connection", "api_endpoint", legacy if remote else ""),
		"api_model": cfg.get_value("connection", "api_model", legacy_model if remote else ""),
		"api_key": ""
	}
	if _key_endpoint == _complete_url(str(data.api_endpoint)):
		data.api_key = _session_key
	return data

static func _complete_url(value: String) -> String:
	var base := value.strip_edges().trim_suffix("/")
	if base.is_empty() or base.ends_with("/chat/completions"):
		return base
	return base + ("/chat/completions" if "/" in base.get_slice("://", 1) else "/v1/chat/completions")

static func validation_error(data: Dictionary) -> String:
	var mode := str(data.get("mode", ""))
	if mode == "bundled":
		return "" if is_instance_valid(bundled) and bundled.available else "内置模型文件不完整"
	if mode not in ["local", "api"]: return "请选择本地模型或 API"
	var endpoint := str(data.get(mode + "_endpoint", "")).strip_edges()
	var model := str(data.get(mode + "_model", "")).strip_edges()
	if not (endpoint.begins_with("https://") or endpoint.begins_with("http://")):
		return "服务地址应以 http:// 或 https:// 开头"
	var authority := endpoint.get_slice("://", 1).get_slice("/", 0)
	if authority.is_empty() or "@" in authority or "?" in endpoint or "#" in endpoint or " " in endpoint or "\n" in endpoint or "\r" in endpoint:
		return "请填写服务地址，密钥填在单独一栏"
	if model.is_empty(): return "请填写服务端显示的模型名"
	if mode == "local" and not is_loopback(endpoint):
		return "本地模式使用 localhost 或 127.0.0.1，其他服务请选择 API"
	var key := str(data.get("api_key", ""))
	if mode == "api" and ("\r" in key or "\n" in key): return "请把密钥填在一行"
	if mode == "api" and not key.strip_edges().is_empty() and not endpoint.begins_with("https://") and not is_loopback(endpoint):
		return "发送密钥的远程服务需要 HTTPS 地址"
	return ""

static func active(data: Dictionary) -> Dictionary:
	if OS.has_feature("web"):
		return {"endpoint": "", "model": "", "headers": PackedStringArray()}
	if data.get("mode") == "bundled" and is_instance_valid(bundled):
		return bundled.profile()
	var mode := "api" if data.get("mode") == "api" else "local"
	var endpoint := _complete_url(str(data.get(mode + "_endpoint", "")))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var key := str(data.get("api_key", "")).strip_edges()
	if mode == "api" and not key.is_empty() and (endpoint.begins_with("https://") or is_loopback(endpoint)):
		headers.append("Authorization: Bearer " + key)
	return {"endpoint": endpoint, "model": str(data.get(mode + "_model", "")).strip_edges(), "headers": headers}

static func save_config(data: Dictionary) -> Error:
	if not validation_error(data).is_empty(): return ERR_INVALID_PARAMETER
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	for field in ["mode", "local_endpoint", "local_model", "api_endpoint", "api_model"]:
		cfg.set_value("connection", field, str(data.get(field, "")).strip_edges())
	var temp_file := FILE + ".tmp"
	var error := cfg.save(temp_file)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_file), ProjectSettings.globalize_path(FILE))
	if error == OK:
		_session_key = str(data.get("api_key", "")).strip_edges()
		_key_endpoint = _complete_url(str(data.get("api_endpoint", "")))
		if is_instance_valid(bundled):
			if data.mode == "bundled": bundled.start()
			else: bundled.stop()
		revision += 1
	return error
