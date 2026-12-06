extends Control

signal reply_chosen(index: int)

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const PAPER_TEXTURE := preload("res://art/teahouse/hud/speech_paper.png")
const REPLY_IDLE := preload("res://art/teahouse/hud/reply_idle.png")
const REPLY_HOVER := preload("res://art/teahouse/hud/reply_hover.png")
const INK := Color("#59505a")
const PAPER := Color("#fff0cd")
const ROW_GAP := 3

var speech_skin: StyleBoxTexture
var idle_skin: StyleBoxTexture
var hover_skin: StyleBoxTexture
var speech := Label.new()
var source_text := ""
var replies: Array[Button] = []
var anchor := Vector2.ZERO
var in_view := false
var active := false
var speech_rect := Rect2()
var tail_root := Vector2.ZERO
var tail_tip := Vector2.ZERO
var lateral := false
var point_right := true
var fade: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	speech_skin = _skin(PAPER_TEXTURE, 11)
	idle_skin = _skin(REPLY_IDLE, 7)
	hover_skin = _skin(REPLY_HOVER, 7)
	for reply_skin in [idle_skin, hover_skin]:
		reply_skin.set_texture_margin(SIDE_LEFT, 28)
		reply_skin.content_margin_left = 32
	speech.name = "Speech"
	speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech.add_theme_font_override("font", FACE)
	speech.add_theme_font_size_override("font_size", 16)
	speech.add_theme_color_override("font_color", Color("#383747"))
	speech.add_theme_constant_override("line_spacing", 3)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(speech)
	resized.connect(_position_content)
	visible = false

func _skin(texture: Texture2D, margin: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, margin)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

func track_head(at: Vector2, on_screen: bool) -> void:
	var pixel := at.round()
	if pixel == anchor and in_view == on_screen:
		return
	anchor = pixel
	in_view = on_screen
	visible = active and in_view
	if visible:
		_position_content()

func present(text: String) -> void:
	var changed := not active or speech.text != text
	active = true
	visible = in_view
	speech.text = text
	if changed:
		if fade:
			fade.kill()
		modulate.a = 0.0
		fade = create_tween()
		fade.tween_property(self, "modulate:a", 1.0, 0.13)
	_position_content()

func set_source(text: String) -> void:
	source_text = text
	_position_content()

func dismiss() -> void:
	active = false
	visible = false
	source_text = ""
	set_choices(PackedStringArray())

func set_choices(options: PackedStringArray) -> void:
	while replies.size() > options.size():
		var old: Button = replies.pop_back()
		old.hide()
		old.queue_free()
	for i in options.size():
		if i == replies.size():
			var button := Button.new()
			button.name = "Reply%d" % (i+1)
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.add_theme_font_override("font", FACE)
			button.add_theme_font_size_override("font_size", 16)
			for state in ["normal", "hover", "pressed"]:
				button.add_theme_stylebox_override(state, idle_skin if state == "normal" else hover_skin)
			button.add_theme_stylebox_override("focus", hover_skin)
			for ink in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				button.add_theme_color_override(ink, Color("#fff1d3"))
			var number := Label.new()
			number.text = str(i + 1)
			number.mouse_filter = Control.MOUSE_FILTER_IGNORE
			number.add_theme_font_override("font", FACE)
			number.add_theme_font_size_override("font_size", 16)
			number.add_theme_color_override("font_color", Color("#ffdda3"))
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			number.anchor_bottom = 1.0
			number.offset_left = 2
			number.offset_right = 24
			button.add_child(number)
			button.pressed.connect(_on_reply.bind(i))
			add_child(button)
			replies.append(button)
		replies[i].text = options[i]
	_position_content()

func _on_reply(index: int) -> void:
	if active and visible:
		reply_chosen.emit(index)

func _position_content() -> void:
	if not active or not in_view or size.x < 1.0:
		return
	var screen_margin := 8.0
	var max_width := minf(286, size.x - 2*screen_margin)
	var available := maxf(32, max_width - 25)
	var text_width := 32.0
	for line in speech.text.split("\n"):
		var natural := FACE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var line_count := maxf(1.0, ceilf(natural / available))
		text_width = maxf(text_width, minf(available, ceilf(natural / line_count / 16.0) * 16.0))
	var text_size := FACE.get_multiline_string_size(speech.text, HORIZONTAL_ALIGNMENT_LEFT, text_width, 16)
	var lines := maxi(1, roundi(text_size.y / FACE.get_height(16)))
	var byline_height := 14 if not source_text.is_empty() else 0
	var width := maxf(text_width, FACE.get_string_size(source_text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
	var bubble_size := Vector2(width + 25, text_size.y + 3 * (lines-1) + 16 + byline_height).ceil()
	point_right = anchor.x < size.x * 0.56
	lateral = anchor.y + 4.0 < bubble_size.y + screen_margin
	var bubble_x := anchor.x - 42 if point_right else anchor.x + 42 - bubble_size.x
	var bubble_y := anchor.y - bubble_size.y - 9
	if lateral:
		bubble_x = anchor.x + 38 if point_right else anchor.x - 38 - bubble_size.x
		bubble_y = anchor.y - 16
	var top_left := Vector2(clampf(bubble_x, screen_margin, maxf(screen_margin,size.x-screen_margin-bubble_size.x)),clampf(bubble_y,screen_margin,maxf(screen_margin,size.y-screen_margin-bubble_size.y))).round()
	speech_rect = Rect2(top_left, bubble_size)
	speech.position = top_left + Vector2(12,7 + byline_height)
	speech.size.x = width+1
	speech.size.y = bubble_size.y-12-byline_height
	if lateral:
		tail_root = Vector2(speech_rect.position.x+1 if point_right else speech_rect.end.x-2, clampf(anchor.y,speech_rect.position.y+8,speech_rect.end.y-8))
		tail_tip = tail_root + Vector2(-10 if point_right else 10, 3)
	else:
		tail_root = Vector2(clampf(anchor.x+6 if point_right else anchor.x-6, speech_rect.position.x+10, speech_rect.end.x-10),speech_rect.end.y-3)
		tail_tip = Vector2(clampf(anchor.x,tail_root.x-10,tail_root.x+10), tail_root.y+9)
	var longest := 98.0
	for button in replies:
		longest = maxf(longest, FACE.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 44)
	var face_clearance := clampf(roundf(size.y * 0.10), 42, 68)
	var side_room := size.x-anchor.x-face_clearance-screen_margin if point_right else anchor.x-face_clearance-screen_margin
	width = minf(longest, minf(285,maxf(124,side_room)))
	var x := anchor.x+face_clearance if point_right else anchor.x-face_clearance-width
	if lateral:
		x = speech_rect.position.x if point_right else speech_rect.end.x-width
	x = clampf(x,screen_margin,maxf(screen_margin,size.x-width-screen_margin))
	var heights: Array[float] = []
	var total := 0.0
	for button in replies:
		var h := maxf(28, FACE.get_multiline_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,width-42,16).y+8)
		heights.append(h)
		total += h + ROW_GAP
	var y := minf(speech_rect.end.y+4, size.y-total-screen_margin)
	for i in replies.size():
		replies[i].position = Vector2(x,y).round()
		replies[i].size = Vector2(width,heights[i]).ceil()
		y += heights[i]+ROW_GAP
	queue_redraw()

func _draw() -> void:
	if not visible or not active or speech_rect.size.x <= 0.0:
		return
	draw_style_box(speech_skin,speech_rect)
	if not source_text.is_empty():
		draw_string(FACE, speech_rect.position + Vector2(12,16), source_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#695950"))
	# Draw the narrow tail one pixel row or column at a time to keep its diagonal stepped.
	if lateral:
		for i in 10:
			var x := tail_root.x + i * (-1 if point_right else 1)
			var y := tail_root.y + floorf(float(i)/4.0)
			var span := maxi(1,5-floori(float(i)/2.0))
			draw_rect(Rect2(x,y,1,span),INK)
			if span > 2:
				draw_rect(Rect2(x,y+1,1,span-2),PAPER)
	else:
		for i in range(10):
			var cx := roundf(lerpf(tail_root.x,tail_tip.x,float(i)/9.0))
			var span := maxi(1,8-i)
			var x := cx-floorf(float(span)/2.0)
			draw_rect(Rect2(x,tail_root.y+i,span,1),INK)
			if span > 2:
				draw_rect(Rect2(x+1,tail_root.y+i,span-2,1),PAPER)
