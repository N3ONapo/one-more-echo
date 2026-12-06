extends ColorRect

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const PANEL := preload("res://art/title/playbill_paper.png")
const Guide := preload("res://scenes/teahouse/control_guide.gd")
const INK := Color("#503445")
const TicketStyle := preload("res://scenes/title/ticket_style.gd")
const Art := preload("res://scenes/teahouse/card_illustration.gd")
const CLOSED := preload("res://art/teahouse/hud/four_echo_ready.png")

@onready var panel: Panel = $Panel
@onready var heading: Label = $Panel/Contents/Heading
@onready var keys: GridContainer = $Panel/Contents/Keys
@onready var rule: ColorRect = $Panel/Contents/Rule
@onready var back: Button = $Panel/Contents/Back
var return_focus: Control
var devices := Button.new()
var strip := HBoxContainer.new()

func _ready() -> void:
	heading.add_theme_font_override("font", FACE)
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Color("#923f43"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$Panel/Contents.add_child(strip)
	strip.add_theme_constant_override("separation",4)
	for step in [[Art.TEXTURES[&"gong"], Art.REGIONS[&"gong"], "左键踩拍打"], [Art.TEXTURES[&"box"], Art.REGIONS[&"box"], "空匣自填"], [CLOSED,Rect2(12,8,80,53),"高音即满匣"]]:
		var group := VBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation",1)
		strip.add_child(group)
		var icon := TextureRect.new()
		var picture := AtlasTexture.new()
		picture.atlas = step[0]
		picture.region = step[1]
		icon.texture = picture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y = 32
		group.add_child(icon)
		group.add_child(_label(step[2], INK))
	for binding in Guide.BINDINGS:
		for column in 2:
			keys.add_child(_label(binding[column], Color("#8b4546") if column == 0 else INK))
	var frame := StyleBoxTexture.new()
	frame.texture = PANEL
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame.set_texture_margin(side, 20)
		frame.set_content_margin(side, 20)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	panel.add_theme_stylebox_override("panel", frame)
	if not OS.has_feature("web"):
		devices.text = "键鼠 / 手机  F8"
		$Panel/Contents.add_child(devices)
		TicketStyle.apply(devices)
		devices.pressed.connect(PhoneBox.open_options)
	TicketStyle.apply(back)
	back.pressed.connect(_close)
	resized.connect(_layout)
	_layout()

func _label(words: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FACE)
	label.add_theme_font_size_override("font_size",16)
	label.add_theme_color_override("font_color",tint)
	return label

func _layout() -> void:
	if not is_node_ready() or size.x <= 0 or size.y <= 0:
		return
	var table_size := keys.get_combined_minimum_size()
	var width := maxf(362, table_size.x + 55)
	heading.position = Vector2(27, 16)
	heading.size = Vector2(width - 52, 20)
	strip.position = Vector2(16,41)
	strip.size = Vector2(width-32,54)
	rule.position = Vector2(27, 103)
	rule.size = Vector2(width - 50, 1)
	keys.position = Vector2(roundf((width-table_size.x)/2.0),112)
	keys.size = table_size
	back.position = Vector2(roundf((width-back.size.x)/2.0), keys.position.y + table_size.y + 10)
	if devices.is_inside_tree():
		back.position.x = roundf(width * 0.73 - back.size.x/2)
		devices.position = Vector2(roundf(width * 0.27 - devices.size.x/2),back.position.y)
	panel.size = Vector2(width, back.position.y + back.size.y + 16)
	var available := (size - Vector2(24, 24)) / panel.size
	var fit := minf(available.x, available.y)
	panel.scale = Vector2.ONE * (floorf(fit) if fit >= 1.0 else maxf(0.1, fit))
	panel.position = ((size - panel.size * panel.scale) * 0.5).round()

func open_from(caller: Control, return_text: String) -> void:
	return_focus = caller
	back.text = return_text
	show()
	_layout()
	back.grab_focus()

func _close() -> void:
	hide()
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree():
		return_focus.grab_focus()
	return_focus = null

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or PhoneBox.visible:
		return
	if devices.has_focus() and event.is_action(&"ui_accept"): return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if not event.is_echo() and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause_game")):
			_close()
