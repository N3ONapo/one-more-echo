extends ColorRect

signal closed(start_run: bool, skip: bool)
var commit := Callable()
var offer_practice := false
const FONT := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const FRAME := preload("res://art/teahouse/hud/lacquer_panel.png")
@onready var rows: VBoxContainer = $Center/Panel/Rows
@onready var state = get_node("/root/RunState")
@onready var choices: Array[Button] = [rows.get_node("Easy"), rows.get_node("Normal"), rows.get_node("Hard")]
@onready var skip: CheckButton = rows.get_node("Skip")
@onready var back: Button = rows.get_node("Back")

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 16
	var paper := StyleBoxTexture.new()
	paper.texture = FRAME
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		paper.set_texture_margin(side,22)
		paper.set_content_margin(side,16)
	$Center/Panel.add_theme_stylebox_override("panel",paper)
	$Center/Panel.custom_minimum_size.x = 246
	rows.get_node("Title").add_theme_color_override("font_color",Color("#f5cf89"))
	var buttons: Array[Button] = choices.duplicate()
	skip.visible = offer_practice
	if offer_practice: buttons.append(skip)
	buttons.append(back)
	for i in buttons.size():
		var item := buttons[i]
		item.focus_neighbor_top = item.get_path_to(buttons[posmod(i-1,buttons.size())])
		item.focus_neighbor_bottom = item.get_path_to(buttons[(i+1)%buttons.size()])
		item.focus_previous = item.focus_neighbor_top
		item.focus_next = item.focus_neighbor_bottom
		if i < choices.size():
			item.pressed.connect(_choose.bind(i))
	back.pressed.connect(func(): closed.emit(false,false))
	if not offer_practice and (state.coin_training or state.stone_training):
		rows.get_node("Note").text = tr("行头　亮石 +%d　·　船钱 %d") % [state.stone_training,3+state.coin_training]
		rows.get_node("Note").show()
	choices[1 if offer_practice else state.next_difficulty].grab_focus()

func _choose(level: int) -> void:
	var ok: bool = commit.call(level) if commit.is_valid() else state.choose_difficulty(level)
	if ok:
		closed.emit(true,skip.button_pressed)
	else:
		rows.get_node("Note").text = state.last_slot_error if commit.is_valid() and not state.last_slot_error.is_empty() else "难度未保存，请重试"
		rows.get_node("Note").show()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit(false,false)
	elif event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			var focused := get_viewport().gui_get_focus_owner()
			if focused == skip: skip.button_pressed = not skip.button_pressed
			elif focused in choices or focused == back: focused.emit_signal("pressed")

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction):
		get_viewport().set_input_as_handled()
