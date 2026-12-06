extends ColorRect

const Connection := preload("res://scenes/teahouse/model_connection.gd")
const Ticket := preload("res://scenes/title/ticket_style.gd")
const FRAME := preload("res://art/teahouse/hud/lacquer_panel.png")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")

@onready var panel: PanelContainer = $Panel
@onready var heading: Label = $Panel/Column/Heading
@onready var scroll: ScrollContainer = $Panel/Column/Scroll
@onready var form: VBoxContainer = $Panel/Column/Scroll/Form
@onready var bundled_button: Button = $Panel/Column/Scroll/Form/Modes/Bundled
@onready var local_button: Button = $Panel/Column/Scroll/Form/Modes/Local
@onready var api_button: Button = $Panel/Column/Scroll/Form/Modes/Api
@onready var address: LineEdit = $Panel/Column/Scroll/Form/Address
@onready var model: LineEdit = $Panel/Column/Scroll/Form/Model
@onready var secret: LineEdit = $Panel/Column/Scroll/Form/Key
@onready var key_label: Label = $Panel/Column/Scroll/Form/KeyLabel
@onready var status: Label = $Panel/Column/Status
@onready var test_button: Button = $Panel/Column/Actions/Test
@onready var save_button: Button = $Panel/Column/Actions/Save
@onready var back: Button = $Panel/Column/Actions/Back

var draft := {}
var caller: Control
var probe: HTTPRequest
var waiting_for_model := false

func _ready() -> void:
	var language: OptionButton = $Panel/Column/Language
	language.add_item("语言 / Language: 中文")
	language.add_item("语言 / Language: English")
	language.select(1 if TranslationServer.get_locale() == "en" else 0)
	language.item_selected.connect(func(index: int): get_node("/root/GameLanguage").choose("en" if index == 1 else "zh"))
	var frame := StyleBoxTexture.new()
	frame.texture = FRAME
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_texture_margin(side,23)
		frame.set_content_margin(side,18)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	panel.add_theme_stylebox_override("panel",frame)
	theme = Theme.new()
	theme.default_font = FACE
	theme.default_font_size = 16
	heading.add_theme_font_size_override("font_size",24)
	heading.add_theme_color_override("font_color",Color("#f3cd86"))
	status.add_theme_color_override("font_color",Color("#a9ddd5"))
	var group := ButtonGroup.new()
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("#456056")
	selected.border_color = Color("#efc580")
	selected.border_width_bottom = 2
	for button: Button in [bundled_button,local_button,api_button]:
		button.button_group = group
		button.custom_minimum_size = Vector2(90,28)
		button.add_theme_stylebox_override("pressed",selected)
		button.add_theme_stylebox_override("hover_pressed",selected)
		button.add_theme_stylebox_override("focus",Ticket.focus_line())
		button.add_theme_color_override("font_pressed_color",Color("#ffe4a3"))
	Ticket.apply(save_button)
	bundled_button.visible = BundledNPC.available
	bundled_button.pressed.connect(_change_mode.bind("bundled"))
	local_button.pressed.connect(_change_mode.bind("local"))
	api_button.pressed.connect(_change_mode.bind("api"))
	address.text_changed.connect(_address_changed)
	model.text_changed.connect(_field_changed.bind("model"))
	secret.text_changed.connect(_field_changed.bind("key"))
	test_button.pressed.connect(_test)
	save_button.pressed.connect(_save)
	back.pressed.connect(_close)
	resized.connect(_layout)

func _layout() -> void:
	panel.size = Vector2(minf(544.0,size.x-16.0),minf(186.0 if OS.has_feature("web") else 368.0,size.y-12.0))
	panel.position = ((size-panel.size)*0.5).round()

func present(from: Control) -> void:
	caller = from
	draft = Connection.read_config()
	show()
	if OS.has_feature("web"):
		scroll.hide()
		test_button.hide()
		save_button.hide()
		status.text = "网页版使用预写对白，语言选择自动保存。"
		panel.size = Vector2(minf(480, size.x-16), 186)
		panel.position = ((size-panel.size)*0.5).round()
		$Panel/Column/Language.grab_focus()
		return
	_change_mode(str(draft.mode))
	_layout()
	(bundled_button if draft.mode=="bundled" and bundled_button.visible else (local_button if draft.mode=="local" else api_button)).grab_focus()

func _change_mode(mode: String) -> void:
	_cancel_probe()
	draft.mode = mode
	bundled_button.set_pressed_no_signal(mode=="bundled")
	for field in [address,model,form.get_node("AddressLabel"),form.get_node("ModelLabel")]:
		field.visible = mode!="bundled"
	local_button.set_pressed_no_signal(mode=="local")
	api_button.set_pressed_no_signal(mode=="api")
	address.text = str(draft.get(mode+"_endpoint",""))
	address.placeholder_text = "http://127.0.0.1:18742/v1" if mode=="local" else "https://服务域名/v1"
	model.text = str(draft.get(mode+"_model",""))
	model.placeholder_text = "服务端显示的模型名"
	key_label.visible = mode=="api"
	secret.visible = mode=="api"
	secret.text = str(draft.api_key) if mode=="api" else ""
	scroll.scroll_vertical = 0
	_message("")
	var order := [local_button,api_button]
	if bundled_button.visible: order.push_front(bundled_button)
	if mode == "bundled": _message(BundledNPC.status if BundledNPC.status else "Qwen2.5 · 随游戏启动，在本机生成台词")
	else: order.append_array([address,model])
	if secret.visible: order.append(secret)
	order.push_front($Panel/Column/Language)
	order.append_array([test_button,save_button,back])
	for i in order.size():
		var control: Control = order[i]
		control.focus_next = control.get_path_to(order[(i+1)%order.size()])
		control.focus_previous = control.get_path_to(order[posmod(i-1,order.size())])

func _address_changed(value: String) -> void:
	var field := str(draft.mode)+"_endpoint"
	var clear_key: bool = draft.mode=="api" and not str(draft.api_key).is_empty() and value.strip_edges().trim_suffix("/")!=str(draft[field]).strip_edges().trim_suffix("/")
	draft[field] = value
	_cancel_probe()
	if clear_key:
		draft.api_key = ""
		secret.clear()
	_message("服务地址已更改，请重新输入密钥" if clear_key else "")

func _field_changed(value: String, field: String) -> void:
	draft["api_key" if field=="key" else str(draft.mode)+"_model"] = value
	_cancel_probe()
	_message("")

func _message(line: String) -> void:
	status.text = line
	status.visible = not line.is_empty()

func _cancel_probe() -> void:
	waiting_for_model = false
	if is_instance_valid(probe):
		probe.cancel_request()
		probe.queue_free()
		probe = null
	test_button.disabled = false

func _test() -> void:
	_cancel_probe()
	var error := Connection.validation_error(draft)
	if not error.is_empty():
		_message(error)
		return
	if draft.mode == "bundled":
		BundledNPC.start()
		if not BundledNPC.ready_to_chat:
			waiting_for_model = BundledNPC.pid > 0
			test_button.disabled = waiting_for_model
			_message(BundledNPC.status)
			return
	var profile := Connection.active(draft)
	probe = HTTPRequest.new()
	probe.max_redirects = 0
	probe.timeout = 8.0
	probe.body_size_limit = 65536
	add_child(probe)
	probe.request_completed.connect(_tested.bind(probe))
	var body := {"model":profile.model,"messages":[{"role":"user","content":"请只回复：好"}],"max_tokens":12,"stream":false}
	if probe.request(profile.endpoint,profile.headers,HTTPClient.METHOD_POST,JSON.stringify(body)) != OK:
		_cancel_probe()
		_message("请求未发出，请检查服务地址")
		return
	_message("正在测试连接…")
	test_button.disabled = true

func _tested(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	if request != probe: return
	probe = null
	request.queue_free()
	test_button.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS:
		_message("连接超时，请检查服务是否启动" if result==HTTPRequest.RESULT_TIMEOUT else "连接失败，请核对地址、网络及服务状态")
		return
	if code < 200 or code >= 300:
		var reason := "请检查密钥与访问权限" if code in [401,403] else "请检查服务地址与模型名"
		_message(tr("服务返回 HTTP %d，%s") % [code,tr(reason)])
		return
	var json := JSON.new()
	var parsed := json.parse(body.get_string_from_utf8()) == OK
	var reply: Variant = json.data
	if parsed and reply is Dictionary and reply.get("choices") is Array and not reply.choices.is_empty():
		var first: Variant = reply.choices[0]
		if first is Dictionary and first.get("message") is Dictionary and first.message.get("content") is String and not first.message.content.strip_edges().is_empty():
			_message("连接成功，模型已返回测试回复")
			return
	_message("已连接服务，未收到可用的对话回复")

func _save() -> void:
	_cancel_probe()
	var error := Connection.validation_error(draft)
	if not error.is_empty():
		_message(error)
	elif Connection.save_config(draft) != OK:
		_message("设置写入失败，请检查存档目录")
	else:
		_message("已保存，下一次对白与排灯将使用此配置")

func _close() -> void:
	_cancel_probe()
	if Connection.read_config().mode != "bundled" and BundledNPC.pid > 0:
		BundledNPC.stop()
	hide()
	secret.clear()
	draft.clear()
	if is_instance_valid(caller):
		caller.grab_focus()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not waiting_for_model: return
	if BundledNPC.ready_to_chat:
		_test()
	elif BundledNPC.pid <= 0:
		_cancel_probe()
		_message(BundledNPC.status)
