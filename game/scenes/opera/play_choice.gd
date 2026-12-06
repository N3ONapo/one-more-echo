extends Control
## A printed pair of opera tickets. The illustration identifies the item before its effect.
signal chosen(index: int)

const BillArt := preload("res://scenes/opera/illustrated_bill.gd")
const Hud := preload("res://scenes/teahouse/hud.gd")
const PATRON_ART := preload("res://art/opera/patron_figures.png")
const ICONS := preload("res://art/teahouse/hud/ticket_icons.png")
const ITEM_ORDER: Array[StringName] = [
	&"liang_zhu", &"white_snake", &"mulan", &"tour",
	&"town", &"market", &"teahouse", &"wardrobe",
	&"riverside", &"silk", &"chime", &"ribbon",
	&"flute", &"fire_wheels", &"brocade", &"thunder",
]
const EFFECTS := {
	&"liang_zhu":"应灯 · 化蝶", &"white_snake":"避浪 · 击水眼", &"mulan":"送军帖 · 取木梭",
	&"tour":"选戏 · 集三件信物", &"town":"过灯市 · 收场锣", &"market":"直接进灯市", &"teahouse":"回茶棚见小姑娘",
	&"wardrobe":"连拍击发 · 次石双击", &"riverside":"合拍闪避 +1 石", &"silk":"开场挡 1 击",
	&"chime":"首次补石带亮石", &"ribbon":"亮石命中可再闪",
	&"flute":"合拍装石 +1 亮石", &"fire_wheels":"闪避冷却 0.24 秒", &"brocade":"抵挡 1 次伤害", &"thunder":"末石失拍也算合拍",
}

class Ticket extends Button:
	var number := 1
	var item: StringName
	var caption := ""
	var effect := ""

	func configure(id: StringName, title: String) -> void:
		item = id
		caption = title
		effect = EFFECTS[id]
		accessibility_name = "%d　%s" % [number,caption]
		accessibility_description = effect
		queue_redraw()

	func _draw() -> void:
		if not item: return
		var compact := size.y < 152
		var well := Rect2i(10,9,int(size.x)-20,int(size.y)-(55 if compact else 65))
		var lit := has_focus() or is_hovered()
		draw_rect(well,Color("#304958") if lit else Color("#273b4b"))
		var edge := Color("#93c6bc") if lit else Color("#577981")
		draw_rect(Rect2i(well.position.x,well.end.y-2,well.size.x,2),edge)
		var pixel := 2 if compact else 3
		var tile := Vector2i(64,36)
		var index := ITEM_ORDER.find(item)
		var origin := Vector2i(well.get_center()) - tile*pixel/2
		if item in [&"liang_zhu",&"white_snake",&"mulan",&"market",&"town"]:
			BillArt.paint(self,&"market" if item == &"town" else item,Rect2(well).grow(-1))
		elif index >= 12:
			var field := Rect2(well.grow(-3))
			var cell := Vector2(PATRON_ART.get_width()/4.0,PATRON_ART.get_height())
			var extent := (cell*(field.size.y/cell.y)).round()
			var center := field.get_center()
			draw_texture_rect_region(PATRON_ART,Rect2((center-extent*0.5).round(),extent),Rect2(Vector2((index-12)*cell.x,0),cell))
		else:
			draw_texture_rect_region(ICONS,Rect2i(origin,tile*pixel),Rect2i(Vector2i(index%4,index/4)*tile,tile))
		var keybox := Rect2i(well.position+Vector2i(4,4),Vector2i(19,19))
		draw_rect(keybox,Color("#e8bd7e") if lit else Color("#47606b"))
		draw_string(Hud.UI_FONT,keybox.position+Vector2i(0,15),str(number),HORIZONTAL_ALIGNMENT_CENTER,keybox.size.x,16,Hud.DEEP if lit else Hud.PAPER)
		var baseline := int(well.end.y) + (17 if compact else 20)
		draw_string(Hud.UI_FONT,Vector2(0,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,16,Color("#2b2639"))
		draw_string(Hud.UI_FONT,Vector2(0,baseline+(17 if compact else 21)),effect,HORIZONTAL_ALIGNMENT_CENTER,size.x,16,Color("#573747"))

@onready var hud = get_node("../Hud")
var panel := PanelContainer.new()
var rows := VBoxContainer.new()
var heading := Label.new()
var invitation := Label.new()
var prompt := Label.new()
var cards := HBoxContainer.new()
var tickets: Array[Ticket] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shade := ColorRect.new()
	shade.color = Color("#192a36b0")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",hud._frame(Hud.FRAME,23,16,12))
	panel.add_child(rows)
	_add_line(heading,Hud.HONEY,32)
	_add_line(invitation,Hud.PAPER)
	rows.add_child(cards)
	cards.add_theme_constant_override("separation",8)
	for i in 2:
		var ticket := Ticket.new()
		ticket.number = i+1
		ticket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ticket.add_theme_stylebox_override("normal",hud._frame(Hud.BUTTON_READY,9,8,8))
		ticket.add_theme_stylebox_override("hover",hud._frame(Hud.BUTTON_HOVER,9,8,8))
		ticket.add_theme_stylebox_override("pressed",hud._frame(Hud.BUTTON_DOWN,9,8,8))
		ticket.add_theme_stylebox_override("focus",hud._frame(Hud.BUTTON_FOCUS,8))
		ticket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ticket.pressed.connect(func(): chosen.emit(i))
		ticket.mouse_entered.connect(ticket.queue_redraw)
		ticket.mouse_exited.connect(ticket.queue_redraw)
		ticket.focus_entered.connect(ticket.queue_redraw)
		ticket.focus_exited.connect(ticket.queue_redraw)
		cards.add_child(ticket)
		tickets.append(ticket)
	tickets[0].focus_neighbor_bottom = tickets[0].get_path_to(tickets[1])
	tickets[0].focus_neighbor_right = tickets[0].focus_neighbor_bottom
	tickets[1].focus_neighbor_top = tickets[1].get_path_to(tickets[0])
	tickets[1].focus_neighbor_left = tickets[1].focus_neighbor_top
	_add_line(prompt,Hud.AQUA)
	resized.connect(_fit)
	panel.minimum_size_changed.connect(_fit.call_deferred)
	hide()

func _add_line(label: Label, color: Color, pixels := 16) -> void:
	label.add_theme_font_override("font",Hud.UI_FONT)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(label)

func present(title: String, note: String, names: PackedStringArray, ids: Array[StringName], cancel: bool) -> void:
	heading.text = title
	invitation.text = note
	invitation.visible = not note.is_empty()
	prompt.text = "1 / 2 选择" if names.size()>1 else "1 选择"
	if cancel: prompt.text += "　·　Esc 返回"
	for i in tickets.size():
		tickets[i].visible = i < names.size()
		if tickets[i].visible:
			tickets[i].configure(ids[i],names[i])
	show()
	_fit()
	tickets[0].grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action(&"ui_accept"):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		var index := tickets.find(get_viewport().gui_get_focus_owner())
		chosen.emit(maxi(0,index))

func _fit() -> void:
	if not visible or size.x < 1 or size.y < 1: return
	var unit := maxf(1.0,floorf(size.y/640.0))
	var canvas := size/unit
	var compact := canvas.x < 560 or canvas.y < 400
	rows.add_theme_constant_override("separation",4 if compact else 9)
	for ticket in tickets:
		ticket.custom_minimum_size.y = 128 if compact else 186
	var width := 630 if tickets[1].visible else 324
	panel.size = Vector2(minf(width,canvas.x-12),0)
	var fit := minf(unit,(size.y-8)/maxf(1.0,panel.size.y))
	panel.scale = Vector2.ONE*fit
	panel.position = ((size-panel.size*fit)*0.5).round()
