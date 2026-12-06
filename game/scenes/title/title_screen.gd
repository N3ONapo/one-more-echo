extends Control

signal slot_chosen(kind: StringName, slot: int, overwrite: bool)
signal quit_requested

const TicketStyle := preload("res://scenes/title/ticket_style.gd")
const MODEL_SETTINGS := preload("res://scenes/title/model_settings.tscn")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const TitleStage := preload("res://scenes/title/title_stage.gd")
const PAPER := Color("#fff0d0")
const AI_PLATE := Color("#253c49", 0.80)
const AI_EDGE := Color("#7fb5aa")
const AI_PAGES := [
	["下一段路，怎么走？", "你在灯市打中了几次、有没有跟上锣点、挨了几下，游戏都记着。清场后走右门。等「编排已到」再按 E 进看棚。",
	"AI 能改哪两件事？", "它从三套点灯玩法里挑一套，再选要不要搭桥。灯离得远，就踩准拍子打；正中有桥就直走，没桥就绕右棚。", "看「本地 AI 编排」或「API 编排」就知道模型选了路。看到「规则备谱」，就是游戏先接手了。"],
	["木兰为什么认得你？", "上回你护送传令兵，木兰看见了。这回再到织机前和她说话，她就能提起那封平安信。",
	"没看见的事呢？", "把戏簿给她看，她也能聊起你在别处做的事。但看戏簿才知道，和当时就在场，不是一回事。", "游戏记下谁看见了什么，AI 用角色的口气来说。它没回话，就用写好的台词。"],
	["不懂戏，也能看懂水旗吗？", "在《白蛇传》里，先别盯着浪。看两位旗手：谁在翻旗？走到他面前按 E，再躲开那边的浪。",
	"把你看懂的事带出这场戏", "到了上层，旗手会换边。两次都认对，戏簿就记下「看旗识浪」。下回把它给角色看，听听他怎么接话。", "认旗由游戏判定，不靠 AI 打分。翻到下一页，看看散场后能带走什么。"],
	["散场后，能带走什么？", "收场时，戏单会列出你唱过哪几折、挣了多少喝彩。再看下面的散场手记，找找有没有你刚做过的事。",
	"这几句话是谁写的？", "游戏先记下经历，配上看戏的小窍门。比如你护过船灯，AI 就可能把那一路的灯火写进手记。", "写着「AI 散场手记」才是模型改写的。只写「散场手记」也能看。回标题，点「设置」可测试连接。"],
]

@onready var river: TextureRect = $River
@onready var board: TextureRect = $Board
@onready var bank: TextureRect = $NearBank
@onready var mark: TextureRect = $Mark
@onready var chapter: Label = $Chapter
@onready var start: Button = $Start
@onready var alternate: Button = $Alternate
@onready var guide: Button = $Guide
@onready var settings_button: Button = $Settings
@onready var quit_button: Button = $Quit
var settings_panel: Control
var slots_panel: Control
var slot_kind: StringName
@onready var ai_link: Button = $AiLink
@onready var lantern_note: ColorRect = $LanternNote
@onready var ai_paper: NinePatchRect = $LanternNote/Paper
@onready var ai_back: Button = $LanternNote/Paper/Back
@onready var ai_prev: Button = $LanternNote/Paper/Prev
@onready var ai_next: Button = $LanternNote/Paper/Next
var ai_page := 0
var ai_pulse: Tween
# Once the note has been opened in this session the link stops breathing.
static var ai_note_seen := false
@onready var shade = $HelpShade
var stage: Control
# 一次启动只推一次门，之后回到标题直接是门开着的景
static var door_seen := false

func _ready() -> void:
	for item: Control in [chapter, guide, alternate, settings_button, quit_button, ai_link]:
		item.add_theme_font_override("font", FACE)
		item.add_theme_font_size_override("font_size", 16)
	chapter.add_theme_color_override("font_color", Color("#824740"))
	chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for link: Button in [start, alternate, guide, settings_button, quit_button]:
		_style_menu(link)
	_style_ai_link()
	start.pressed.connect(open_slots.bind(&"new"))
	alternate.pressed.connect(open_slots.bind(&"continue"))
	guide.pressed.connect(_open_guide)
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(func(): quit_requested.emit())
	ai_link.pressed.connect(_open_ai_note)
	for button: Button in [ai_prev, ai_back, ai_next]:
		TicketStyle.apply(button)
	ai_prev.pressed.connect(_turn_ai_page.bind(-1))
	ai_next.pressed.connect(_turn_ai_page.bind(1))
	ai_back.pressed.connect(_close_ai_note)
	var actions := [start, alternate, guide, settings_button, quit_button]
	if OS.has_feature("web"):
		quit_button.hide()
		actions.erase(quit_button)
	for i in actions.size():
		var item: Button = actions[i]
		item.focus_neighbor_top = item.get_path_to(actions[posmod(i-1,actions.size())])
		item.focus_neighbor_bottom = item.get_path_to(actions[(i+1)%actions.size()])
		item.focus_next = item.focus_neighbor_bottom
		item.focus_previous = item.focus_neighbor_top
		item.focus_neighbor_right = item.get_path_to(ai_link)
	ai_link.focus_neighbor_left = ai_link.get_path_to(start)
	ai_link.focus_previous = ai_link.get_path_to(actions.back())
	ai_link.focus_next = ai_link.get_path_to(start)
	actions.back().focus_next = actions.back().get_path_to(ai_link)
	start.focus_previous = start.get_path_to(ai_link)
	resized.connect(_layout)
	_layout()
	_mount_stage()

func _mount_stage() -> void:
	stage = TitleStage.new()
	stage.name = "LiveStage"
	add_child(stage)
	move_child(stage, 0)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 活景取代静态的河与近岸；木板、海报、菜单仍是原来那一套，门开了才原位露出
	river.hide()
	bank.hide()
	if door_seen:
		stage.show_open()
		return
	for item in _chrome():
		item.modulate.a = 0.0
	ai_link.hide()
	_intro_active = true
	stage.door_opened.connect(_begin_menu)
	stage.play_card()

var _intro_active := false

func _chrome() -> Array[Control]:
	return [board, mark, chapter, start, alternate, guide, settings_button, quit_button]

# 门推开到位：木板在原位露出，菜单可用
func _begin_menu() -> void:
	door_seen = true
	_intro_active = false
	var reveal := create_tween().set_parallel(true)
	for item in _chrome():
		reveal.tween_property(item, "modulate:a", 1.0, 0.7)
	ai_link.show()
	(alternate if alternate.visible else start).grab_focus()

# 开场期间的按键、点击只用来推进开场：标题卡上是「按任意键」，门在动时是跳过
func _consume_intro_input(event: InputEvent) -> bool:
	if not _intro_active:
		return false
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed() and not (event is InputEventKey and event.echo)
	if not pressed:
		return false
	get_viewport().set_input_as_handled()
	if stage.state == &"card":
		stage.accept_card_key()
	else:
		stage.skip_door()
	return true

func present(chapter_title: String) -> void:
	chapter.text = chapter_title
	start.text = "新游戏"
	alternate.text = "继续游戏"
	_layout()
	var state = get_node("/root/RunState")
	var saved := false
	for slot: Dictionary in state.slots_summary():
		if slot.status == "saved": saved = true
	(alternate if saved else start).grab_focus()

# Idle entries are bare text. The focused entry takes the ticket face, so the ticket is the only selection mark.
func _style_menu(button: Button) -> void:
	button.flat = false
	button.add_theme_font_override("font", FACE)
	button.add_theme_font_size_override("font_size", 16)
	var text_box := StyleBoxEmpty.new()
	text_box.content_margin_left = 5
	text_box.content_margin_right = 32
	text_box.content_margin_bottom = 1
	button.add_theme_stylebox_override("normal", text_box)
	# 票只跟着焦点走：鼠标进入就取得焦点，悬停本身不画票，避免鼠标停着不动、键盘又移走焦点时两张票同时亮。
	button.add_theme_stylebox_override("hover", text_box)
	button.add_theme_stylebox_override("pressed", TicketStyle.face(TicketStyle.TICKET_DOWN))
	button.add_theme_stylebox_override("hover_pressed", TicketStyle.face(TicketStyle.TICKET_DOWN))
	button.add_theme_stylebox_override("focus", TicketStyle.face(TicketStyle.TICKET_HOVER))
	button.add_theme_color_override("font_color", Color("#e4d8df"))
	# Whatever the mouse touches takes focus and the ticket, so hover and press use the ticket's ink.
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, TicketStyle.INK)
	button.add_theme_color_override("font_hover_color", Color("#e4d8df"))
	button.add_theme_color_override("font_focus_color", TicketStyle.INK)
	button.mouse_entered.connect(button.grab_focus)
	button.add_theme_color_override("font_outline_color", Color("#3d4565"))
	button.add_theme_constant_override("outline_size", 2)
	# Buttons have no per-state outline, so drop it while the light ticket face is showing.
	button.focus_entered.connect(button.add_theme_constant_override.bind("outline_size", 0))
	button.focus_exited.connect(button.add_theme_constant_override.bind("outline_size", 2))
	button.focus_entered.connect(_light_ticket.bind(button, true, text_box))
	button.focus_exited.connect(_light_ticket.bind(button, false, text_box))

func _light_ticket(button: Button, lit: bool, idle: StyleBox) -> void:
	button.add_theme_stylebox_override("hover", TicketStyle.face(TicketStyle.TICKET_HOVER) if lit else idle)
	button.add_theme_color_override("font_hover_color", TicketStyle.INK if lit else Color("#e4d8df"))

func _style_ai_link() -> void:
	ai_link.flat = false
	for state in ["normal", "hover", "pressed", "focus"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = AI_PLATE.lightened(0.10) if state != "normal" else AI_PLATE
		plate.border_color = PAPER if state != "normal" else AI_EDGE
		plate.set_border_width_all(1)
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		plate.content_margin_top = 2
		plate.content_margin_bottom = 2
		ai_link.add_theme_stylebox_override(state, plate)
	ai_link.add_theme_color_override("font_color", PAPER)
	if not ai_note_seen:
		ai_pulse = create_tween().set_loops()
		ai_pulse.tween_property(ai_link, "modulate:a", 0.72, 1.4).set_trans(Tween.TRANS_SINE)
		ai_pulse.tween_property(ai_link, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)

func open_slots(kind: StringName) -> void:
	slot_kind = kind
	var state = get_node("/root/RunState")
	if not is_instance_valid(slots_panel):
		slots_panel = preload("res://scenes/teahouse/save_slot_picker.gd").new()
		add_child(slots_panel)
		slots_panel.slot_selected.connect(func(id: int, overwrite: bool):
			slot_chosen.emit(slot_kind,id,overwrite))
		slots_panel.back_requested.connect(close_slots)
	slots_panel.present(kind,state.slots_summary(),state.active_slot)

func close_slots() -> void:
	if is_instance_valid(slots_panel): slots_panel.dismiss()
	(alternate if slot_kind == &"continue" else start).grab_focus()

func _layout() -> void:
	if not is_node_ready() or size.x < 1 or size.y < 1:
		return
	var canvas := river.texture.get_size()
	var painting_scale := maxf(size.x / canvas.x, size.y / canvas.y)
	var extent := (canvas * painting_scale).ceil()
	# Crop the quiet bank first on a narrow window so the theatre remains in frame
	var offset := ((size - extent) * Vector2(0.67, 0.48)).round()
	for layer: TextureRect in [river, bank]:
		layer.position = offset
		layer.size = extent
	# The printed chapter and the ticket share the scale of the foreground noticeboard.
	var ui_scale := maxf(1.0, floorf(minf(size.y / 320.0, size.x / 540.0)))
	var panel_width := 215.0
	var poster_height := minf(226.0, size.y/ui_scale-135.0)
	var poster_size := mark.texture.get_size() * (poster_height/226.0)
	var top := maxf(2.0, (size.y/ui_scale - poster_height - 129.0) * 0.5)
	board.position = Vector2.ZERO
	board.size = Vector2(roundf(235 * ui_scale), size.y)
	mark.position = (Vector2((panel_width-poster_size.x)*0.5+4.0,top)*ui_scale).round()
	mark.size = (poster_size * ui_scale).round()
	chapter.position = mark.position + Vector2(0,roundf(poster_height*0.074*ui_scale))
	chapter.scale = Vector2.ONE * ui_scale
	chapter.size = Vector2(poster_size.x,20)
	var y := top + poster_height + 3.0
	for button: Button in [start, alternate, guide, settings_button, quit_button]:
		button.scale = Vector2.ONE * ui_scale
		button.size = Vector2(120,30)
		button.position = (Vector2((panel_width-120.0)*0.5+4.0,y)*ui_scale).round()
		y += button.size.y + 1.0
	ai_link.scale = Vector2.ONE * ui_scale
	ai_link.size = Vector2(124, 24)
	ai_link.position = (size - (ai_link.size + Vector2(8, 6)) * ui_scale).round()
	_layout_ai_note()

func _layout_ai_note() -> void:
	var width := 448.0
	var y := 16.0
	for name_in_note: String in ["Heading", "Directions", "Memory", "Witness", "Fallback"]:
		var label: Label = ai_paper.get_node(name_in_note)
		if name_in_note in ["Memory", "Fallback"]:
			y += 8.0
		label.position = Vector2(18, y)
		label.size = Vector2(width - 36, 0)
		y += label.get_minimum_size().y + 2
	ai_prev.size = Vector2(104, 26)
	ai_back.size = Vector2(112, 26)
	ai_next.size = ai_prev.size
	ai_prev.position = Vector2(18, y + 4)
	ai_back.position = Vector2((width - ai_back.size.x) * 0.5, y + 4)
	ai_next.position = Vector2(width - 18 - ai_next.size.x, y + 4)
	ai_paper.size = Vector2(width, ai_back.position.y + ai_back.size.y + 14)
	var fit := minf((size.x - 12) / width, (size.y - 12) / ai_paper.size.y)
	ai_paper.scale = Vector2.ONE * (floorf(fit) if fit >= 1.0 else maxf(0.1, fit))
	ai_paper.position = ((size - ai_paper.size * ai_paper.scale) * 0.5).round()

func _open_ai_note() -> void:
	ai_note_seen = true
	if is_instance_valid(ai_pulse): ai_pulse.kill()
	ai_link.modulate.a = 1.0
	lantern_note.show()
	ai_page = 0
	_turn_ai_page(0)
	ai_back.grab_focus()

func _turn_ai_page(direction: int) -> void:
	ai_page = posmod(ai_page + direction, AI_PAGES.size())
	var contents: Array = AI_PAGES[ai_page]
	var labels := ["Heading", "Directions", "Memory", "Witness", "Fallback"]
	for i in labels.size():
		var label: Label = ai_paper.get_node(labels[i])
		label.text = contents[i] if i > 0 else "%d / %d　%s" % [ai_page + 1, AI_PAGES.size(), contents[0]]
	_layout_ai_note()

func _close_ai_note() -> void:
	lantern_note.hide()
	ai_link.grab_focus()

func _open_guide() -> void:
	shade.open_from(guide, "回到戏台")

func _open_settings() -> void:
	if not is_instance_valid(settings_panel):
		settings_panel = MODEL_SETTINGS.instantiate()
		add_child(settings_panel)
	settings_panel.present(settings_button)

func _input(event: InputEvent) -> void:
	if _consume_intro_input(event):
		return
	if not is_visible_in_tree() or shade.visible or (is_instance_valid(slots_panel) and slots_panel.visible) or (is_instance_valid(settings_panel) and settings_panel.visible):
		return
	if lantern_note.visible:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
			get_viewport().set_input_as_handled()
			if event.is_echo():
				return
			if event.is_action_pressed(&"ui_cancel"):
				_close_ai_note()
			elif event.is_action_pressed(&"ui_left"):
				_turn_ai_page(-1)
			elif event.is_action_pressed(&"ui_right"):
				_turn_ai_page(1)
			elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev"):
				var buttons := [ai_prev, ai_back, ai_next]
				var index := buttons.find(get_viewport().gui_get_focus_owner())
				buttons[posmod(index + (-1 if event.is_action_pressed(&"ui_focus_prev") else 1), buttons.size())].grab_focus()
			elif event.is_action_pressed(&"ui_accept"):
				var focused := get_viewport().gui_get_focus_owner()
				if focused == ai_next: _turn_ai_page(1)
				elif focused == ai_prev: _turn_ai_page(-1)
				else: _close_ai_note()
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if OS.has_feature("web"): return
		quit_button.grab_focus()
		quit_requested.emit()
		return
	if event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if not event.is_pressed() or event.is_echo():
			return
		if ai_link.has_focus():
			_open_ai_note()
		elif guide.has_focus():
			_open_guide()
		elif quit_button.has_focus():
			quit_requested.emit()
		elif settings_button.has_focus():
			_open_settings()
		elif alternate.has_focus():
			open_slots(&"continue")
		else:
			open_slots(&"new")
