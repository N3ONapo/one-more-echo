extends Control

const PORT := 18744
const HELLO_TIMEOUT_MS := 8000
const PHOTO_TIMEOUT_MS := 5000
const JPEG_BYTES_LIMIT := 128 * 1024

@onready var address: Label = %Address
@onready var connection: Label = %Connection
@onready var counter: Label = %Counter
@onready var capture: Button = %Capture
@onready var chime: Button = %Chime
@onready var photo: TextureRect = %Photo
@onready var status: Label = %Status

var server := TCPServer.new()
var peer: WebSocketPeer
var remote_ip := ""
var registered := false
var accept_time := 0
var capture_deadline := 0
var button_count := 0
var last_seq := -1
var has_camera := false

func _ready() -> void:
	capture.pressed.connect(_request_photo)
	chime.pressed.connect(_request_chime)
	var urls := PackedStringArray()
	for ip: String in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127."):
			urls.append("ws://%s:%d/" % [ip, PORT])
	address.text = "同一 Wi-Fi 下，让板子连接电脑的地址\n" + "　".join(urls) if not urls.is_empty() else "连接 Wi-Fi 后重新运行此场景，查看电脑的局域网地址"
	var error := server.listen(PORT, "0.0.0.0")
	if error != OK:
		connection.text = "无法监听端口 %d · %s" % [PORT, error_string(error)]
		set_process(false)

func _process(_delta: float) -> void:
	if server.is_connection_available():
		var tcp := server.take_connection()
		if peer != null:
			tcp.disconnect_from_host()
		else:
			peer = WebSocketPeer.new()
			peer.inbound_buffer_size = JPEG_BYTES_LIMIT * 2
			tcp.set_no_delay(true)
			if peer.accept_stream(tcp) != OK:
				tcp.disconnect_from_host()
				_reset()
				return
			remote_ip = tcp.get_connected_host()
			connection.text = "等待板子报告能力 · " + remote_ip
			accept_time = Time.get_ticks_msec()
	if peer == null:
		return
	peer.poll()
	match peer.get_ready_state():
		WebSocketPeer.STATE_CLOSED:
			_reset()
		WebSocketPeer.STATE_OPEN:
			while peer.get_available_packet_count() > 0 and peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
				var packet := peer.get_packet()
				if peer.was_string_packet():
					_receive_message(packet)
				else:
					_receive_photo(packet)
	if peer != null and not registered and Time.get_ticks_msec() - accept_time > HELLO_TIMEOUT_MS:
		_reset()
	if capture_deadline and Time.get_ticks_msec() > capture_deadline:
		_end_photo("照片等待超时，可再拍一张")

func _receive_message(packet: PackedByteArray) -> void:
	if packet.size() > 4096:
		peer.close(1009, "message too large")
		return
	var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
	if not (parsed is Dictionary):
		peer.close(1003, "expected JSON object")
		return
	var message: Dictionary = parsed
	if message.get("type") == "hello":
		if registered or message.get("protocol") != 1:
			peer.close(1002, "invalid hello")
			return
		if not _apply_capabilities(message):
			return
		registered = true
		status.text = "试按一次按钮，也可以在串口监视器中发送 press"
		return
	if not registered:
		peer.close(1002, "hello required")
		return
	match message.get("type"):
		"capabilities":
			_apply_capabilities(message)
		"button":
			var seq: Variant = message.get("seq")
			if typeof(seq) not in [TYPE_INT, TYPE_FLOAT] or float(seq) != floorf(float(seq)) or float(seq) < 0 or float(seq) > 4294967295:
				return
			if int(seq) > last_seq:
				last_seq = int(seq)
				button_count += 1
				counter.text = "本次联调收到 %d 次按下" % button_count
				status.text = "收到按钮 · 序号 %d" % last_seq
			peer.send_text(JSON.stringify({"type":"ack", "seq":int(seq)}))
		"error":
			_end_photo("板子报告错误 · " + str(message.get("message", "")).left(160))

func _apply_capabilities(message: Dictionary) -> bool:
	if not message.get("camera") is bool or not message.get("speaker") is bool or not message.get("button") is bool:
		peer.close(1002, "invalid capabilities")
		return false
	has_camera = message.camera
	if not has_camera and capture_deadline != 0:
		_end_photo("摄像头已断开，本次拍照已取消")
	capture.disabled = not has_camera or capture_deadline != 0
	chime.disabled = not message.speaker
	connection.text = "已连接 %s　·　按钮%s　摄像头%s　扬声器%s" % [remote_ip,
		"已启用" if message.button else "待配置", "已就绪" if has_camera else "未就绪", "已就绪" if message.speaker else "未就绪"]
	return true

func _request_photo() -> void:
	if not registered or capture.disabled:
		return
	if peer.send_text(JSON.stringify({"type":"capture"})) == OK:
		capture.disabled = true
		capture_deadline = Time.get_ticks_msec() + PHOTO_TIMEOUT_MS
		status.text = "正在等板子回传照片"
	else:
		status.text = "拍照指令未发送"

func _receive_photo(packet: PackedByteArray) -> void:
	if not registered or not capture_deadline:
		return
	if packet.size() < 4 or packet.size() > JPEG_BYTES_LIMIT or packet[0] != 0xff or packet[1] != 0xd8:
		_end_photo("照片格式或大小不符，请使用 QVGA JPEG")
		return
	var picture := Image.new()
	if picture.load_jpg_from_buffer(packet) != OK:
		_end_photo("JPEG 解码失败，可重新拍照")
		return
	photo.texture = ImageTexture.create_from_image(picture)
	_end_photo("已收到照片 · %d × %d · %d 字节" % [picture.get_width(), picture.get_height(), packet.size()])

func _end_photo(message: String) -> void:
	capture_deadline = 0
	capture.disabled = not has_camera
	status.text = message

func _request_chime() -> void:
	if registered and not chime.disabled:
		if peer.send_text(JSON.stringify({"type":"chime"})) == OK:
			status.text = "提示音指令已发出，请听板上的扬声器"
		else:
			status.text = "提示音指令未发送"

func _reset() -> void:
	peer = null
	registered = false
	has_camera = false
	capture_deadline = 0
	last_seq = -1
	capture.disabled = true
	chime.disabled = true
	photo.texture = null
	connection.text = "等待板子连接"
	status.text = "连接已结束，等待板子重新连入"

func _exit_tree() -> void:
	if peer != null:
		peer.close()
	server.stop()
