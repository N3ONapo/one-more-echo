extends Control
## The playbill follows the same exits as the physical doors in the current run.

signal close_requested

const RunData := preload("res://scenes/campaign/run_state.gd")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const PLAYBILL := preload("res://art/title/playbill_paper.png")
const FLAGS := {
	&"wardrobe": preload("res://art/campaign/sets/prize_echo.png"),
	&"riverside": preload("res://art/campaign/sets/prize_shoe.png"),
	&"tea_stop": preload("res://art/campaign/sets/prize_tea.png"),
	&"backstage": preload("res://art/campaign/sets/prize_case.png"),
	&"drum": preload("res://art/campaign/sets/prize_case.png"),
}
const SHEET := Vector2(556, 302)
const INK := Color("#4f3d4b")
const CINNABAR := Color("#944a50")
const TEAL := Color("#376f72")
const PAPER := Color("#fff0cc")
const BRASS := Color("#b48858")
const GREY := Color("#897d78")
const FADED := Color("#bcae99")

enum Mark { HERE, WALKED, OPEN, SEALED, FUTURE, MISSED }

var trip: RunData
var current: StringName
var marks := {}
var rooms := {}
var edges: Array[Array] = []
var paper := StyleBoxTexture.new()
var close_button := Button.new()
var bill_button: Button
var illustrated_bill: Control
var zoom := 1.0
var origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paper.texture = PLAYBILL
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paper.set_texture_margin(side, 20)
	close_button.text = "收起 [M]"
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.flat = true
	close_button.add_theme_font_override("font", FACE)
	close_button.add_theme_font_size_override("font_size", 16)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close_button.add_theme_color_override(state, PAPER)
	var hover := StyleBoxFlat.new()
	hover.bg_color = CINNABAR
	for state in ["hover", "pressed", "focus"]:
		close_button.add_theme_stylebox_override(state, hover)
	add_child(close_button)
	bill_button = close_button.duplicate()
	bill_button.text = "全本戏单"
	add_child(bill_button)
	bill_button.pressed.connect(_open_bill)
	close_button.pressed.connect(func(): close_requested.emit())
	resized.connect(_layout)
	hide()

func present(state: RunData, room: StringName, exits_open := true) -> void:
	trip = state
	if is_instance_valid(illustrated_bill): illustrated_bill.hide()
	current = room
	var left_guard := trip.guardian_for(&"wardrobe")
	var right_guard := trip.guardian_for(&"riverside")
	rooms = {
		&"market": Rect2(22,135,85,44),
		&"wardrobe": Rect2(143,90,109,44),
		&"riverside": Rect2(143,182,109,44),
		left_guard: Rect2(288,54,125,44),
		&"tea_stop": Rect2(288,135,125,44),
		right_guard: Rect2(288,216,125,44),
		&"stage": Rect2(449,135,85,44),
	}
	edges.clear()
	for place: StringName in rooms:
		for dest: StringName in trip.paths_from(place):
			edges.append([place, dest])
	var future: Array[StringName] = [room]
	var i := 0
	while i < future.size():
		for dest: StringName in trip.paths_from(future[i]):
			if not future.has(dest):
				future.append(dest)
		i += 1
	var next := trip.paths_from(current)
	marks.clear()
	for place: StringName in rooms:
		if place == current:
			marks[place] = Mark.HERE
		elif trip.itinerary.has(place):
			marks[place] = Mark.WALKED
		elif next.has(place):
			marks[place] = Mark.OPEN if exits_open else Mark.SEALED
		else:
			marks[place] = Mark.FUTURE if future.has(place) else Mark.MISSED
	show()
	_layout()
	bill_button.grab_focus()

func _open_bill() -> void:
	if not is_instance_valid(illustrated_bill):
		illustrated_bill = load("res://scenes/opera/illustrated_bill.gd").new()
		add_child(illustrated_bill)
		illustrated_bill.close_requested.connect(_back_to_route)
	var preview := RunData.Bill.new()
	preview.begin(trip.layout_seed)
	illustrated_bill.present(preview,true)

func _back_to_route() -> void:
	illustrated_bill.hide()
	bill_button.grab_focus()

func _layout() -> void:
	var fit := minf((size.x - 12.0) / SHEET.x, (size.y - 12.0) / SHEET.y)
	zoom = floorf(fit) if fit >= 1.0 else maxf(0.1, fit)
	origin = ((size - SHEET * zoom) * 0.5).floor()
	close_button.scale = Vector2.ONE * zoom
	close_button.position = origin + Vector2(443, 12) * zoom
	close_button.size = Vector2(90, 27)
	bill_button.scale = Vector2.ONE * zoom
	bill_button.position = origin + Vector2(336,12) * zoom
	bill_button.size = Vector2(96,27)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(trip):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#252434c9"))
	draw_set_transform(origin, 0.0, Vector2.ONE * zoom)
	draw_style_box(paper, Rect2(Vector2.ZERO, SHEET))
	draw_rect(Rect2(18,12,516,27), INK)
	_text("序场 · 河口夜市", Vector2(26,17), PAPER)
	_text("气血 %d/4" % trip.health, Vector2(169,17), Color("#f0c695"))
	for edge in edges:
		_draw_connection(edge[0],edge[1])
	for place: StringName in rooms:
		_draw_room(place)
	draw_rect(Rect2(22,267,512,1), BRASS)
	var waiting := marks.values().has(Mark.SEALED)
	var legend := [
		[Mark.HERE,"所在"], [Mark.WALKED,"走过"],
		[Mark.SEALED,"待开门"] if waiting else [Mark.OPEN,"可进入"],
		[Mark.FUTURE,"后续"], [Mark.MISSED,"已错过"],
	]
	for i in legend.size():
		var at := Vector2(30 + i * 104, 277)
		_marker(legend[i][0], at + Vector2(0,3), _mark_color(legend[i][0]))
		_text(legend[i][1], at + Vector2(15,-1), INK)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _text(value: String, top: Vector2, color: Color) -> void:
	draw_string(FACE, top + Vector2(0, FACE.get_ascent(16)), value, HORIZONTAL_ALIGNMENT_LEFT, -1,16,color)

func _mark_color(mark: Mark) -> Color:
	match mark:
		Mark.HERE: return CINNABAR
		Mark.WALKED, Mark.OPEN: return TEAL
		Mark.SEALED: return Color("#856541")
		Mark.FUTURE: return Color("#816f65")
		_: return GREY

func _marker(mark: Mark, p: Vector2, col: Color) -> void:
	match mark:
		Mark.HERE:
			draw_colored_polygon(PackedVector2Array([p, p+Vector2(8,5), p+Vector2(0,10)]),col)
		Mark.WALKED:
			draw_polyline(PackedVector2Array([p+Vector2(0,5),p+Vector2(3,8),p+Vector2(9,1)]),col,2)
		Mark.OPEN:
			draw_rect(Rect2(p+Vector2(1,1),Vector2(7,8)),col,false,2)
			draw_rect(Rect2(p+Vector2(4,3),Vector2(1,4)),col)
		Mark.SEALED:
			draw_rect(Rect2(p+Vector2(2,1),Vector2(5,7)),col,false,1)
			draw_rect(Rect2(p+Vector2(0,5),Vector2(9,6)),col)
		Mark.FUTURE:
			draw_rect(Rect2(p+Vector2(1,2),Vector2(7,7)),col,false,1)
		Mark.MISSED:
			draw_line(p+Vector2(1,1),p+Vector2(8,8),col,2)
			draw_line(p+Vector2(8,1),p+Vector2(1,8),col,2)

func _draw_room(place: StringName) -> void:
	var box: Rect2 = rooms[place]
	var mark: Mark = marks[place]
	var accent := _mark_color(mark)
	var bg := Color("#f7e7c6")
	var ink := INK
	match mark:
		Mark.HERE: bg = CINNABAR; ink = PAPER
		Mark.WALKED: bg = Color("#d1ded0")
		Mark.OPEN: bg = Color("#e6edcf")
		Mark.SEALED: bg = Color("#efdeba")
		Mark.MISSED: bg = Color("#dfd1b9"); ink = Color("#796d68")
	draw_rect(Rect2(box.position+Vector2(2,3),box.size), Color("#bba58d"))
	draw_rect(box,bg)
	draw_rect(box,accent,false,2 if mark in [Mark.HERE,Mark.OPEN] else 1)
	_marker(mark,box.position + Vector2(4,4),PAPER if mark == Mark.HERE else accent)
	var label_x := box.position.x + (32 if FLAGS.has(place) else 14)
	if FLAGS.has(place):
		var tint := Color("#cbc0ac") if mark == Mark.MISSED else Color.WHITE
		draw_texture_rect(FLAGS[place],Rect2(box.position+Vector2(10,17),Vector2(19,23)),false,tint)
	_text(RunData.ROOM_NAMES[place],Vector2(label_x,box.position.y+4),ink)
	var goods: String = RunData.PRIZES.get(place,"")
	match place:
		&"market": goods = "两门择一"
		&"tea_stop": goods = "回两格气血"
		&"backstage", &"drum": goods = "宝箱二选一"
		&"stage": goods = "首领"
	_text(goods,Vector2(label_x,box.position.y+24),ink)

func _draw_connection(from: StringName, to: StringName) -> void:
	var a: Rect2 = rooms[from]
	var b: Rect2 = rooms[to]
	var sign_y := signf(b.get_center().y - a.get_center().y)
	var start := Vector2(a.end.x, a.get_center().y + 11 * sign_y)
	var end := Vector2(b.position.x, b.get_center().y - 11 * sign_y)
	var color := Color("#9d8773")
	var dashed := false
	var thickness := 1.0
	var index := trip.itinerary.find(from)
	if index >= 0 and index + 1 < trip.itinerary.size() and trip.itinerary[index + 1] == to:
		color = TEAL
		thickness = 3.0
	elif from == current:
		color = _mark_color(marks[to])
		thickness = 2.0
		dashed = marks[to] == Mark.SEALED
	elif marks[from] == Mark.MISSED or marks[to] == Mark.MISSED:
		color = FADED
		dashed = true
	if dashed:
		draw_dashed_line(start,end,color,thickness,3)
	else:
		draw_line(start,end,color,thickness)
