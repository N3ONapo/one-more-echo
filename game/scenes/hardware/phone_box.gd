extends CanvasLayer

const Page := preload("res://scenes/hardware/phone_page.gd")
const QR := preload("res://scenes/hardware/pair_qr.gd")
var menu := preload("res://scenes/hardware/phone_menu.gd").new()
var port := 18745
var http := TCPServer.new()
var sockets := TCPServer.new()
var requests := {}
var peer: WebSocketPeer
var paired := false
var token := ""
var movement := Vector2.ZERO
var last_move := 0
var last_seen := 0
var last_state := ""
var sent := 0
var ips: Array[String] = []
var selected := 0
var panel := VBoxContainer.new()
var label := Label.new()
var qr := TextureRect.new()
var test := false
var hint := Label.new()
var keyboard := Button.new()
var phone := Button.new()
var usb := Button.new()
var was_paused := false
var previous_focus: Control
var previous_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	if OS.has_feature("web"): return
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := PanelContainer.new()
	center.add_child(bg)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#292033")
	style.set_content_margin_all(16)
	bg.add_theme_stylebox_override("panel",style)
	bg.add_child(panel)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr.custom_minimum_size = Vector2(222,222)
	qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel.add_child(qr)
	panel.add_theme_constant_override("separation",8)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(buttons)
	for item in [keyboard,phone,usb]:
		item.custom_minimum_size = Vector2(165,38)
		buttons.add_child(item)
	usb.text = "安卓 USB 体感"
	usb.pressed.connect(_start.bind(true))
	keyboard.text = "只用键鼠"
	keyboard.pressed.connect(_stop)
	phone.pressed.connect(_select_phone)
	get_window().window_input.connect(_window_input)
	test = "--phone-test" in OS.get_cmdline_user_args()
	if test: _start()
	elif "--phone-box" in OS.get_cmdline_user_args(): open_options.call_deferred()

func open_options() -> void:
	if visible or OS.has_feature("web"): return
	previous_focus = get_viewport().gui_get_focus_owner()
	was_paused = get_tree().paused
	get_tree().paused = true
	movement = Vector2.ZERO
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	if not http.is_listening():
		usb.show()
		label.text = "选择操作方式"
		hint.text = "默认使用键鼠，无需手机。按 F8 可随时更换。"
		phone.text = "手机 Wi-Fi 触控"
		keyboard.grab_focus()
	else:
		phone.text = "继续使用手机" if paired else "隐藏配对码"
		phone.grab_focus()

func _dismiss() -> void:
	if not visible: return
	hide()
	get_tree().paused = was_paused
	Input.mouse_mode = previous_mouse
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()

func _select_phone() -> void:
	if http.is_listening(): _dismiss()
	else: _start()

func _window_input(e:InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_F8:
			if visible: _dismiss()
			else: open_options()
		KEY_F9:
			if not visible and not http.is_listening(): return
			_stop()
		KEY_ESCAPE:
			if not visible: return
			if paired: _dismiss()
			else: _stop()
		KEY_LEFT,KEY_RIGHT:
			if not visible or ips.is_empty() or paired or not http.is_listening(): return
			selected = posmod(selected + (1 if e.keycode == KEY_RIGHT else -1),ips.size())
			_show_code()
		_: return
	get_viewport().set_input_as_handled()

func _start(local := false) -> void:
	port = 18745
	ips.clear()
	selected = 0
	hint.text = "← → 换网络　 F9 关闭手机连接"
	phone.text = "重新尝试"
	show()
	qr.hide()
	if test or local:
		if test: port = 18747
		ips.append("127.0.0.1")
	else:
		for ip in IP.get_local_addresses():
			if not ip.is_valid_ip_address() or ":" in ip: continue
			if ip.begins_with("192.168."): ips.push_front(ip)
			elif ip.begins_with("10.") or (ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32)): ips.append(ip)
	if ips.is_empty():
		label.text = "未找到局域网地址，请连接 Wi-Fi 后重新打开"
		return
	var bind_ip := "127.0.0.1" if test or local else "0.0.0.0"
	if http.listen(port,bind_ip) != OK or sockets.listen(port+1,bind_ip) != OK:
		http.stop()
		sockets.stop()
		label.text = "无法开启手机连接，请检查端口 18745 和 18746"
		return
	usb.hide()
	token = Crypto.new().generate_random_bytes(11).hex_encode()
	_show_code()
	set_process(true)

func _show_code() -> void:
	phone.text = "隐藏配对码"
	hint.text = "← → 换网络　 F9 关闭手机连接"
	var url := "http://%s:%d/#%s" % [ips[selected],port,token]
	label.text = "手机四响匣　·　同一 Wi-Fi 下用相机扫码\n" + url
	if ips[selected] == "127.0.0.1":
		label.text = "安卓 USB 体感　·　先在电脑 Chrome 转发以下两个端口\n" + url
		hint.text = "18745 → localhost:18745　 18746 → localhost:18746"
	qr.texture = QR.new().texture(url)
	qr.show()
	if test:
		print("PAIR ",url)
		qr.texture.get_image().save_png("/private/tmp/phone-test-qr.png")

func _stop() -> void:
	_dismiss()
	qr.hide()
	ips.clear()
	http.stop()
	sockets.stop()
	requests.clear()
	peer = null
	paired = false
	movement = Vector2.ZERO
	token = ""
	set_process(false)

func _serve(now:int) -> void:
	if http.is_connection_available() and requests.size() < 8:
		var client := http.take_connection()
		requests[client] = [now,""]
	for client:StreamPeerTCP in requests.keys():
		client.poll()
		var req:Array = requests[client]
		if now-req[0] > 2500 or client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			requests.erase(client)
			continue
		var count := client.get_available_bytes()
		if not count: continue
		req[1] += client.get_string(mini(count,4096))
		if req[1].length() > 8192:
			requests.erase(client)
		elif "\r\n\r\n" in req[1]:
			var ok:bool = req[1].begins_with("GET / HTTP/")
			var body:String = Page.HTML if ok else ""
			var header := "HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if ok else "404 Not Found",body.to_utf8_buffer().size()]
			client.put_data((header+body).to_utf8_buffer())
			requests.erase(client)

func _process(_delta:float) -> void:
	var now := Time.get_ticks_msec()
	_serve(now)
	if movement != Vector2.ZERO and now-last_move > 420: movement = Vector2.ZERO
	if sockets.is_connection_available():
		var tcp := sockets.take_connection()
		if peer == null:
			tcp.set_no_delay(true)
			peer = WebSocketPeer.new()
			peer.inbound_buffer_size = 8192
			if peer.accept_stream(tcp) != OK: peer = null
			last_seen = now
		else: tcp.disconnect_from_host()
	if peer == null: return
	peer.poll()
	if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or now-last_seen > (3500 if paired else 2000):
		peer = null
		movement = Vector2.ZERO
		if paired: _show_code()
		paired = false
		return
	if peer.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	for i in mini(32,peer.get_available_packet_count()):
		var packet := peer.get_packet()
		if packet.size() > 128 or not peer.was_string_packet(): continue
		var msg := packet.get_string_from_utf8()
		if not paired:
			if msg != token:
				peer.close(1008,"pair again")
				return
			paired = true
			_dismiss()
			hint.text = "键鼠仍可使用。按 F9 可立即断开手机。"
			phone.text = "继续使用手机"
			qr.hide()
			label.text = "四响匣已连接　·　F9 结束本次配对"
			last_state = ""
		else: _command(msg,now)
		last_seen = now
	if paired: _sync(now)

func _command(msg:String,now:int) -> void:
	var game := get_tree().current_scene
	if visible or game == null or not game.has_method("perform_action"): return
	if msg.begins_with("menu "):
		menu.handle(game,msg)
		return
	if game.mode != "playing": return
	if msg in ["primary","toggle_box","interact","dodge","pause_game","route_map"]:
		game.perform_action(StringName(msg))
	elif msg.begins_with("move ") or msg.begins_with("look "):
		var parts := msg.split(" ")
		if parts.size() != 3: return
		var vec := Vector2(float(parts[1]),float(parts[2]))
		if not vec.is_finite(): return
		if parts[0] == "move":
			movement = vec.limit_length() if game.mode == "playing" else Vector2.ZERO
			last_move = now
		else: game.look_intent(vec.limit_length(240))

func _sync(now:int) -> void:
	var game := get_tree().current_scene
	var state := {"mode":"menu","slots":[],"loading":false,"beat":-1}
	if game and game.has_method("perform_action") and game.is_node_ready():
		var player:Node = game.get_node_or_null("Player")
		state.mode = game.mode
		if state.mode != "playing": state.menu = menu.read(game)
		else:
			state.explore = game.is_exploring()
			state.map = game.has_node("Interface/PlayChoice") or game.has_node("Interface/IllustratedBill") or "chapter" in game
			state.tea = game.has_method("_start_practice")
		if player:
			state.slots = player.rounds
			state.loading = player.box_open
			if player.beat_clock and player.beat_clock.running: state.beat = player.beat_clock.index
	if visible or state.mode != "playing": movement = Vector2.ZERO
	var data := JSON.stringify(state)
	if data != last_state or now-sent > 800:
		peer.send_text(data)
		last_state = data
		sent = now
