extends PanelContainer
## A second accolade waits its turn when one action finishes two achievements.
const Book := preload("res://scenes/campaign/troupe_achievements.gd")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
var _pending: Array[StringName] = []
var _remaining := 0.0
var _caption := Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 6
	var tab := StyleBoxFlat.new()
	tab.bg_color = Color("#273d47")
	tab.border_color = Color("#e2bb78")
	tab.set_border_width_all(2)
	tab.content_margin_left = 10
	tab.content_margin_right = 10
	tab.content_margin_top = 4
	tab.content_margin_bottom = 4
	add_theme_stylebox_override("panel",tab)
	_caption.add_theme_font_override("font",FACE)
	_caption.add_theme_font_size_override("font_size",16)
	_caption.add_theme_color_override("font_color",Color("#ffdf9b"))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_caption)
	get_node("/root/RunState").achievement_unlocked.connect(_enqueue)
	get_parent().resized.connect(_fit)
	hide()
	set_process(false)

func _enqueue(id: StringName) -> void:
	_pending.append(id)
	if _remaining <= 0: _next()

func _next() -> void:
	if _pending.is_empty():
		hide()
		set_process(false)
		return
	var id: StringName = _pending.pop_front()
	_caption.text = "成就 · " + str(Book.TITLES[id])
	_remaining = 2.6
	show()
	set_process(true)
	_fit()

func _fit() -> void:
	var host_size: Vector2 = get_parent().size
	size = get_combined_minimum_size()
	position = Vector2((host_size.x-size.x)*0.5,host_size.y-86-size.y).round()

func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining <= 0: _next()
