extends Control
## The title owns storage and navigation. This panel only emits the player's choice.
signal slot_selected(slot: int, overwrite: bool)
signal back_requested

const Ticket := preload("res://scenes/title/ticket_style.gd")
const PAPER := preload("res://art/title/playbill_paper.png")
const INK := Color("#493749")
const RUST := Color("#873f42")
const MUTED := Color("#6a625d")
const PAGE := Vector2(432,244)
const NUMERALS: Array[String] = ["一号票","二号票","三号票"]

var page := NinePatchRect.new()
var heading := Label.new()
var note := Label.new()
var list := Control.new()
var confirmation := Label.new()
var back := Button.new()
var replace := Button.new()
var tickets: Array[Button] = []
var summaries: Array = []
var mode: StringName
var pending := 0
var submitting := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var veil := ColorRect.new()
	veil.color = Color("#19283cc7")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.texture = PAPER
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		page.set_patch_margin(side,12)
	page.size = PAGE
	add_child(page)
	_label(heading,Vector2(16,8),Vector2(400,38),32)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(list)
	list.position = Vector2(18,51)
	list.size = Vector2(396,117)
	for i in 3:
		var button := Button.new()
		button.name = "Slot%d" % (i+1)
		button.accessibility_name = NUMERALS[i]
		_ticket(button)
		list.add_child(button)
		button.position = Vector2(0,i*40)
		button.size = Vector2(396,36)
		_field(button,"Number",Vector2(12,0),Vector2(81,36))
		_field(button,"Place",Vector2(94,0),Vector2(193,36))
		_field(button,"Stamps",Vector2(286,0),Vector2(77,36))
		button.pressed.connect(_pick.bind(i+1))
		tickets.append(button)
	_label(confirmation,Vector2(39,65),Vector2(354,74),16)
	confirmation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(note,Vector2(18,170),Vector2(396,38),16)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color",RUST)
	for button: Button in [back,replace]:
		_ticket(button)
		page.add_child(button)
		button.size = Vector2(136,28)
	back.pressed.connect(_go_back)
	replace.pressed.connect(_confirm)
	resized.connect(_fit)
	hide()

func _label(label: Label, pos: Vector2, extent: Vector2, pixels: int) -> void:
	page.add_child(label)
	label.position = pos
	label.size = extent
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Ticket.FACE)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",INK)

func _field(button: Button, key: String, pos: Vector2, extent: Vector2) -> void:
	var label := Label.new()
	label.name = key
	button.add_child(label)
	label.position = pos
	label.size = extent
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Ticket.FACE)
	label.add_theme_font_size_override("font_size",16)

func _ticket(button: Button) -> void:
	Ticket.apply(button)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		var source: String = "hover" if state=="focus" else ("normal" if state=="disabled" else state)
		var skin: StyleBoxTexture = button.get_theme_stylebox(source).duplicate()
		skin.set_texture_margin(SIDE_LEFT,9)
		skin.set_texture_margin(SIDE_RIGHT,30)
		skin.set_texture_margin(SIDE_TOP,6)
		skin.set_texture_margin(SIDE_BOTTOM,6)
		if state=="disabled":
			skin.modulate_color = Color("#d2c9bd")
		button.add_theme_stylebox_override(state,skin)

func present(kind: StringName, slots: Array, active_slot: int = 0) -> void:
	mode = kind
	summaries = slots.duplicate(true)
	pending = 0
	submitting = false
	note.text = ""
	_fit()
	show()
	_show_list(active_slot)

func _summary(id: int) -> Dictionary:
	for slot: Dictionary in summaries:
		if int(slot.get("id",0))==id: return slot
	return {"id":id, "status":"empty"}

func _show_list(prefer := 0) -> void:
	pending = 0
	list.show()
	confirmation.hide()
	replace.hide()
	heading.text = "继续哪张戏票？" if mode==&"continue" else "为新游戏选一张票"
	back.text = "返回标题"
	back.position = Vector2(148,204)
	var enabled: Array[Button] = []
	var target: Button
	for i in 3:
		var data := _summary(i+1)
		var button := tickets[i]
		var status := str(data.get("status","empty"))
		var place := "空位"
		var count := ""
		match status:
			"saved":
				place = str(data.get("label","河口渡口"))
				count = "成就 %d" % int(data.get("achievement_count",0))
			"corrupt":
				place = "存档无法读取"
		button.disabled = mode==&"continue" and status!="saved"
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		var number := NUMERALS[i]
		button.get_node("Number").text = number
		button.get_node("Place").text = place
		button.get_node("Stamps").text = count
		for field: Label in button.get_children():
			field.add_theme_color_override("font_color",MUTED if button.disabled else INK)
		button.accessibility_name = "　".join(PackedStringArray([number,place,count])).strip_edges()
		button.tooltip_text = str(data.get("detail","")) if status=="saved" else ""
		if not button.disabled:
			enabled.append(button)
			if (mode==&"continue" and (i+1==prefer or (prefer==0 and data.get("active",false)))) or (mode==&"new" and status=="empty" and not target):
				target = button
	note.text = "还没有可继续的存档" if mode==&"continue" and enabled.is_empty() else "进房、换折时自动存档"
	if mode==&"continue" and not enabled.is_empty():
		note.text += " · 暂停可查成就"
	enabled.append(back)
	_focus_loop(enabled)
	if not target: target = enabled[0]
	target.grab_focus()

func _pick(id: int) -> void:
	if submitting or pending!=0 or tickets[id-1].disabled: return
	note.text = ""
	var data := _summary(id)
	if mode==&"new" and str(data.status)!="empty":
		pending = id
		list.hide()
		confirmation.show()
		heading.text = "覆盖%s？" % NUMERALS[id-1]
		confirmation.text = "这张票的原存档无法读取\n新游戏将替换原文件" if data.status=="corrupt" else "%s　·　成就 %d\n新游戏将替换这张票的进度与成就" % [str(data.get("label","河口渡口")),int(data.get("achievement_count",0))]
		back.text = "保留原档"
		back.position = Vector2(61,204)
		replace.text = "确认覆盖"
		replace.position = Vector2(235,204)
		replace.show()
		_focus_loop([back,replace])
		back.grab_focus()
		return
	submitting = true
	slot_selected.emit(id,false)

func _confirm() -> void:
	if pending!=0 and not submitting:
		submitting = true
		slot_selected.emit(pending,true)

func _go_back() -> void:
	if submitting: return
	if pending!=0:
		var id := pending
		note.text = ""
		_show_list()
		tickets[id-1].grab_focus()
	else:
		back_requested.emit()

func show_error(message: String) -> void:
	submitting = false
	note.text = message
	if pending!=0: back.grab_focus()

func dismiss() -> void:
	pending = 0
	submitting = false
	hide()

func _focus_loop(items: Array) -> void:
	for i in items.size():
		var b: Button = items[i]
		var next := b.get_path_to(items[(i+1)%items.size()])
		var prev := b.get_path_to(items[posmod(i-1,items.size())])
		b.focus_next = next
		b.focus_neighbor_bottom = next
		b.focus_neighbor_right = next
		b.focus_previous = prev
		b.focus_neighbor_top = prev
		b.focus_neighbor_left = prev

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()
	elif event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			var item := get_viewport().gui_get_focus_owner() as Button
			if item and is_ancestor_of(item) and not item.disabled: item.pressed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _fit() -> void:
	if size.x<=0 or size.y<=0: return
	var fit := minf((size.x-8.0)/PAGE.x,(size.y-8.0)/PAGE.y)
	page.scale = Vector2.ONE * (floorf(fit) if fit>=1.0 else maxf(fit,0.1))
	page.position = ((size-page.scale*PAGE)*0.5).round()
