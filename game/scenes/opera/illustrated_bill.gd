extends Control
## The four paintings are bound to the current bill, including a market visit before boarding.
signal close_requested

const Book := preload("res://scenes/opera/opera_bill.gd")
const Divine := preload("res://scenes/opera/divine_blessings.gd")
const FONT := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const ART := preload("res://art/opera/playbill_scenes.png")
const FRAME := preload("res://art/teahouse/hud/lacquer_panel.png")
const SCENES := [&"market",&"liang_zhu",&"white_snake",&"mulan"]
const CELL := Vector2(224,96)
const GOLD := Color("#f4d399")
const PAPER := Color("#ffedc9")
const JADE := Color("#a7d8c6")

var manifest
var market := false
var frame := NinePatchRect.new()
var spread := Control.new()
var close_button := Button.new()
var cards: Array[Rect2] = []
var heading_at := 0.0
var caption_at := 0.0
var margin := 0.0
var compact := false

static func picture(id: StringName) -> Rect2:
	return Rect2(Vector2(0,CELL.y*SCENES.find(id)),CELL)

static func paint(canvas: Control, id: StringName, rect: Rect2) -> void:
	var region := picture(id)
	var factor := maxf(rect.size.x / CELL.x,rect.size.y / CELL.y)
	var visible_area := rect.size / factor
	region.position += ((CELL-visible_area)*0.5).round()
	region.size = visible_area
	canvas.draw_texture_rect_region(ART,rect,region)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shade := ColorRect.new()
	shade.color = Color("#12232cb8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	frame.texture = FRAME
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		frame.set_patch_margin(side,22)
	frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	frame.add_child(spread)
	spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.draw.connect(_draw_pages)
	frame.add_child(close_button)
	close_button.text = "合上 [M]"
	close_button.accessibility_name = "合上今晚的戏单"
	close_button.add_theme_font_override("font",FONT)
	close_button.add_theme_font_size_override("font_size",16)
	close_button.add_theme_color_override("font_color",PAPER)
	for key in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#3e535b") if key == "normal" else Color("#617770")
		style.border_color = Color("#678a86") if key == "normal" else GOLD
		style.set_border_width_all(1)
		style.draw_center = key != "focus"
		close_button.add_theme_stylebox_override(key,style)
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.pressed.connect(func(): close_requested.emit())
	resized.connect(_fit)
	hide()

func present(current_bill, in_market:bool=false) -> void:
	manifest = current_bill
	market = in_market
	show()
	_fit()
	close_button.grab_focus()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action(&"route_map") or event.is_action(&"pause_game"):
		get_viewport().set_input_as_handled()
		close_requested.emit()

func _fit() -> void:
	if not manifest or size.x < 1 or size.y < 1: return
	var unit := maxf(1.0,floorf(minf(size.x/850,size.y/600)))
	var canvas := size/unit
	compact = canvas.y < 450 or canvas.x < 640
	var sheet := Vector2(minf(820,canvas.x-12),minf(545,canvas.y-12))
	var scale_fit := minf(1.0,minf(sheet.x/354.0,sheet.y/252.0))
	sheet = (sheet/scale_fit).round()
	frame.size = sheet
	frame.scale = Vector2.ONE * unit * scale_fit
	frame.position = ((size-sheet*frame.scale)*0.5).round()
	margin = 13 if compact else 25
	var gap := 6.0 if compact else 12.0
	var top := 42.0 if compact else 63.0
	var bottom := 31.0 if compact else 40.0
	heading_at = 31 if compact else 43
	caption_at = sheet.y - (12 if compact else 16)
	close_button.position = Vector2(sheet.x-margin-80,10 if compact else 17)
	close_button.size = Vector2(80,26 if compact else 29)
	var cell := Vector2(floorf((sheet.x-2*margin-gap)/2),floorf((sheet.y-top-bottom-gap)/2))
	cards.clear()
	for i in 4:
		var origin := Vector2(margin+(i%2)*(cell.x+gap),top+floori(i/2.0)*(cell.y+gap))
		cards.append(Rect2(origin,cell))
	spread.queue_redraw()

func _center(at:Vector2, width:float, words:String, px:int, ink:Color) -> void:
	spread.draw_string(FONT,at,words,HORIZONTAL_ALIGNMENT_CENTER,width,px,ink)

func status_for(index:int) -> String:
	if index == 0:
		if market: return "正在演"
		return "已收锣" if manifest.played_market else "未登场"
	var slot := index - 1
	if market: return "候场"
	if slot < manifest.done: return "已收锣"
	if manifest.engaged and slot == manifest.done: return "正在演"
	if not manifest.engaged and slot < manifest.done + 2: return "船头可选"
	return "候场"

func _draw_pages() -> void:
	if not manifest or cards.size() != 4: return
	_center(Vector2(0,heading_at),frame.size.x,"今晚的戏单",24 if compact else 32,GOLD)
	for i in cards.size():
		var id:StringName = &"market" if i == 0 else manifest.order[i-1]
		var card := cards[i]
		var status := status_for(i)
		var active := status == "正在演"
		var dark := Color("#8c4f42") if active else Color("#374b56")
		var rim := GOLD if active else (JADE if status == "已收锣" else Color("#859e98"))
		spread.draw_rect(card,rim)
		var inner := card.grow(-2)
		var memory := str(manifest.decisions.get(String(id),"")) if i > 0 and i-1 < manifest.done and not market else ""
		var title_h := 24 if compact else 30
		var line_count := clampi(ceili(FONT.get_string_size(memory,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x/(inner.size.x-12)),1,2) if not memory.is_empty() else 0
		if line_count: title_h = 25 + line_count * 18
		var art_box := Rect2(inner.position,Vector2(inner.size.x,inner.size.y-title_h))
		paint(spread,id,art_box)
		var title := "序场　河口夜市" if i == 0 else "%s　%s"%[Book.GENRES[id],Book.TITLES[id]]
		spread.draw_rect(Rect2(Vector2(inner.position.x,art_box.end.y),Vector2(inner.size.x,title_h)),Color("#ead3a8"))
		_center(Vector2(inner.position.x,art_box.end.y+(18 if line_count else title_h*0.5+6)),inner.size.x,title,16,Color("#3c3540"))
		if line_count:
			spread.draw_multiline_string(FONT,Vector2(inner.position.x+6,art_box.end.y+36),memory,HORIZONTAL_ALIGNMENT_CENTER,inner.size.x-12,16,2,Color("#59464d"),TextServer.BREAK_MANDATORY|TextServer.BREAK_GRAPHEME_BOUND)
		var tag_width := FONT.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+14
		var tag := Rect2(art_box.position+Vector2(4,4),Vector2(tag_width,20))
		spread.draw_rect(tag,dark)
		spread.draw_rect(Rect2(tag.position,Vector2(2,tag.size.y)),rim)
		_center(tag.position+Vector2(0,16),tag_width,status,16,PAPER)
	var footer := "三折候场，登船选戏" if market else "信物　%d / 3"%manifest.done
	if not market and not manifest.blessings.is_empty():
		var names := PackedStringArray()
		for id in manifest.blessings: names.append(Divine.NAMES[id])
		footer += "　·　"+" / ".join(names)
	_center(Vector2(0,caption_at),frame.size.x,footer,16,JADE)
