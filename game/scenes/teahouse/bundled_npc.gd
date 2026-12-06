extends Node
## One local llama.cpp process belongs to this game session.
const Connection := preload("res://scenes/teahouse/model_connection.gd")
const WEIGHTS := "qwen2.5-1.5b-instruct-q4_k_m.gguf"

var pid := -1
var port := -1
var token := ""
var available := false
var ready_to_chat := false
var status := ""
var _server := ""
var _weights := ""
var _health := HTTPRequest.new()
var _poll := Timer.new()
var _deadline := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var folder := "" if OS.has_feature("web") else OS.get_executable_path().get_base_dir()
	var platform := "win-x64"
	var executable := "llama-server.exe"
	if OS.get_name() == "macOS":
		folder = folder.path_join("../Resources").simplify_path()
		platform = "mac-arm64" if Engine.get_architecture_name() == "arm64" else "mac-x64"
		executable = "llama-server"
	folder = folder.path_join("local-npc")
	_weights = folder.path_join(WEIGHTS)
	_server = folder.path_join("runtime").path_join(platform).path_join(executable)
	available = FileAccess.file_exists(_weights) and FileAccess.file_exists(_server)
	_health.timeout = 2.0
	_health.max_redirects = 0
	add_child(_health)
	_health.request_completed.connect(_checked)
	_poll.wait_time = 0.6
	add_child(_poll)
	_poll.timeout.connect(_check)
	Connection.bundled = self
	if Connection.read_config().mode == "bundled":
		start()

func start() -> void:
	if pid > 0 and OS.is_process_running(pid): return
	stop()
	if not available:
		status = "未找到随包模型，请完整解压游戏"
		return
	var listener := TCPServer.new()
	if listener.listen(0, "127.0.0.1") != OK:
		status = "无法打开本机端口"
		return
	port = listener.get_local_port()
	listener.stop()
	token = Crypto.new().generate_random_bytes(24).hex_encode()
	var args := PackedStringArray(["--model", _weights, "--alias", Connection.DEFAULT_MODEL,
		"--offline", "--no-webui", "--ctx-size", "2048", "--parallel", "1", "--threads", "4",
		"--host", "127.0.0.1", "--port", str(port), "--api-key", token, "--log-disable"])
	pid = OS.create_process(_server, args)
	Connection.revision += 1
	if pid <= 0:
		status = "推理程序未能启动"
		return
	status = "正在加载内置模型…"
	_deadline = Time.get_ticks_msec() + 120000
	_poll.start()

func profile() -> Dictionary:
	return {"endpoint": "http://127.0.0.1:%d/v1/chat/completions" % port if pid > 0 else "",
		"model": Connection.DEFAULT_MODEL,
		"headers": PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + token])}

func _check() -> void:
	if not OS.is_process_running(pid):
		stop()
		status = "推理程序已退出，可在设置里重试"
	elif not ready_to_chat and Time.get_ticks_msec() >= _deadline:
		stop()
		status = "模型加载超时，可在设置里重试"
	elif not ready_to_chat and _health.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_health.request("http://127.0.0.1:%d/health" % port)

func _checked(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	if pid <= 0 or result != HTTPRequest.RESULT_SUCCESS or code != 200: return
	var reply: Variant = JSON.parse_string(data.get_string_from_utf8())
	if reply is Dictionary and reply.get("status") == "ok":
		ready_to_chat = true
		Connection.revision += 1
		status = "内置 Qwen2.5 已就绪"
		_poll.start(3.0)

func stop() -> void:
	_poll.stop()
	_poll.wait_time = 0.6
	_health.cancel_request()
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	pid = -1
	ready_to_chat = false
	token = ""
	status = ""

func _exit_tree() -> void:
	stop()
	Connection.bundled = null
