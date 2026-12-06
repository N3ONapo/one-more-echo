extends ColorRect
## A pause-time reading of the active ticket. Rewards and settlement belong to the ferry.
const Achievements := preload("res://scenes/campaign/troupe_achievements.gd")
const Ticket := preload("res://scenes/title/ticket_style.gd")
const PAPER := preload("res://art/title/playbill_paper.png")
const INK := Color("#493749")
const SEAL := Color("#984d42")
const PAGE := Vector2(444,252)
const TICKETS: Array[String] = ["一号票","二号票","三号票"]

var paper := NinePatchRect.new()
var ticket: Label
var entries: Dictionary = {}
var back := Button.new()
var caller: Control

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#203143da")
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paper.texture = PAPER
	paper.size = PAGE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		paper.set_patch_margin(side,12)
	add_child(paper)
	var heading := _line("成就戏簿",Vector2(23,11),32)
	heading.add_theme_color_override("font_color",SEAL)
	ticket = _line("",Vector2(189,19))
	ticket.size.x = PAGE.x-212
	ticket.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var y := 51
	for id in Achievements.TITLES:
		var stamp := _line("",Vector2(24,y))
		entries[id] = stamp
		_line(Achievements.CONDITIONS[id],Vector2(24,y+18))
		y += 40
	Ticket.apply(back)
	back.text = "回到暂停"
	back.position = Vector2((PAGE.x-back.size.x)/2,211)
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.pressed.connect(close_book)
	paper.add_child(back)
	resized.connect(_layout)

func _line(words: String, pos: Vector2, pixels := 16) -> Label:
	var line := Label.new()
	line.text = words
	line.position = pos
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font",Ticket.FACE)
	line.add_theme_font_size_override("font_size",pixels)
	line.add_theme_color_override("font_color",INK)
	paper.add_child(line)
	return line

func open_from(button: Control) -> void:
	caller = button
	var state = get_node("/root/RunState")
	var earned: PackedStringArray = state.achievement_ids()
	ticket.text = "%s　·　已获 %d / %d" % [TICKETS[state.active_slot-1],earned.size(),entries.size()]
	for id in entries:
		var got := earned.has(String(id))
		var entry: Label = entries[id]
		entry.text = "%s　%s" % ["已获" if got else "未获",Achievements.TITLES[id]]
		entry.add_theme_color_override("font_color",SEAL if got else Color("#566469"))
	show()
	_layout()
	back.grab_focus()

func close_book() -> void:
	hide()
	if is_instance_valid(caller) and caller.is_visible_in_tree(): caller.grab_focus()
	caller = null

func _layout() -> void:
	if size.x<=0 or size.y<=0: return
	var fit := minf((size.x-8)/PAGE.x,(size.y-8)/PAGE.y)
	paper.scale = Vector2.ONE * (floorf(fit) if fit>=1.0 else maxf(0.1,fit))
	paper.position = ((size-PAGE*paper.scale)*0.5).round()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if not event.is_echo() and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause_game")):
			close_book()
