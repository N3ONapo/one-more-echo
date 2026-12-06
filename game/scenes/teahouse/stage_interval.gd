extends Control
## The tea bowl stays over the paused scene. The waiting ferry is the end of a run.

signal advance_requested
signal leave_requested(to_title: bool)

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Ticket := preload("res://scenes/title/ticket_style.gd")
const TEA := preload("res://art/teahouse/hud/tea_intermission.png")
const CLAPPERS := preload("res://art/teahouse/hud/dropped_clappers.png")

@onready var landing: TextureRect = $Landing
@onready var sheet: Control = $Print
@onready var emblem: TextureRect = $Print/Emblem
@onready var location: Label = $Print/Place
@onready var heading: Label = $Print/Heading
@onready var body: Label = $Print/Body
@onready var action: Button = $Print/Action
@onready var guide: Button = $Print/Guide
@onready var achievements: Button = $Print/Achievements
@onready var achievement_book = $AchievementBook
@onready var title_button: Button = $Print/Title
@onready var quit_button: Button = $Print/Quit
@onready var playbill = $Playbill

func _ready() -> void:
	for item: Control in [location, heading, body, guide, achievements, title_button, quit_button]:
		item.add_theme_font_override("font", FACE)
		item.add_theme_font_size_override("font_size", 16)
	location.add_theme_color_override("font_color", Color("#a8c7be"))
	heading.add_theme_color_override("font_color", Color("#fae9c9"))
	heading.add_theme_font_size_override("font_size", 32)
	body.add_theme_color_override("font_color", Color("#d6d8cd"))
	body.add_theme_constant_override("line_spacing", 5)
	for link: Button in [guide, achievements, title_button, quit_button]:
		link.add_theme_color_override("font_color", Color("#d2d9cf"))
		link.add_theme_color_override("font_hover_color", Color("#fff0c8"))
		link.add_theme_stylebox_override("focus", Ticket.focus_line())
	Ticket.apply(action)
	action.pressed.connect(func(): advance_requested.emit())
	guide.pressed.connect(func(): playbill.open_from(guide, "回到歇脚处"))
	achievements.pressed.connect(func(): achievement_book.open_from(achievements))
	title_button.pressed.connect(func(): leave_requested.emit(true))
	quit_button.pressed.connect(func(): leave_requested.emit(false))
	resized.connect(_layout)

func present(mode: String, title: String, message: String, next: String, place: String) -> void:
	var failed := mode == "failed"
	landing.visible = failed
	emblem.texture = CLAPPERS if failed else TEA
	location.text = "止步于" + place if failed else place
	heading.text = title
	body.text = message
	body.visible = not message.is_empty()
	action.text = next
	guide.visible = not failed
	achievements.visible = not failed
	var links := [action, title_button, quit_button] if failed else [action, achievements, guide, title_button, quit_button]
	if OS.has_feature("web"):
		quit_button.hide()
		links.erase(quit_button)
	for i in links.size():
		var link: Button = links[i]
		link.focus_neighbor_top = link.get_path_to(links[posmod(i-1,links.size())])
		link.focus_neighbor_bottom = link.get_path_to(links[(i+1)%links.size()])
		link.focus_previous = link.focus_neighbor_top
		link.focus_next = link.focus_neighbor_bottom
	if not failed:
		achievements.focus_neighbor_right = achievements.get_path_to(guide)
		achievements.focus_neighbor_bottom = achievements.get_path_to(title_button)
		guide.focus_neighbor_left = guide.get_path_to(achievements)
		guide.focus_neighbor_top = guide.get_path_to(action)
	show()
	_layout()
	action.grab_focus()

func dismiss() -> void:
	playbill.hide()
	achievement_book.hide()
	hide()

func _layout() -> void:
	if not visible or not is_node_ready() or size.x < 1 or size.y < 1:
		return
	var width := clampf(size.x - 20, 220, 360)
	var y := 0.0
	var art_size := emblem.texture.get_size()
	emblem.size = art_size
	emblem.position = Vector2(roundf((width-art_size.x)/2.0), 0)
	y = art_size.y + 3
	location.position = Vector2(0, y)
	location.size = Vector2(width, 18)
	y += 26
	heading.position = Vector2(0, y)
	heading.size = Vector2(width, 34)
	y += 44
	if body.visible:
		body.position = Vector2(8, y)
		body.size = Vector2(width-16, 0)
		y += body.get_minimum_size().y + 12
	else:
		y += 7
	action.position = Vector2(roundf((width-action.size.x)/2.0), y)
	y += action.size.y
	if achievements.visible:
		for link: Button in [achievements, guide]:
			link.size = Vector2(96,24)
		achievements.position = Vector2(roundf(width/2-99), y+2)
		guide.position = Vector2(roundf(width/2+3), y+2)
		y += 26
	for link: Button in [title_button, quit_button]:
		if link.visible:
			link.size = Vector2(116, 24)
			link.position = Vector2(roundf((width-link.size.x)/2.0), y + 2)
			y += 26
	sheet.size = Vector2(width, y)
	var fit := minf((size.x-14)/width, (size.y-24)/y)
	var scale_px := minf(maxf(1.0, floorf(size.y/308.0)), floorf(fit)) if fit >= 1.0 else maxf(0.1,fit)
	sheet.scale = Vector2.ONE * scale_px
	sheet.position = ((size - sheet.size * scale_px)/2.0).round()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or playbill.visible or achievement_book.visible or not event.is_action(&"ui_accept"):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused in [action, achievements, guide, title_button, quit_button]:
		focused.emit_signal("pressed")
