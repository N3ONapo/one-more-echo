extends Control
## 标题的活景：天空、远景、近景分层缓动，灯呼吸，星闪。
## 开场顺序：标题卡（远景压暗、居中「又一声」、按任意键、耳机提示）→ 按键 → 两扇木门合拢 → 推开 → 菜单在原位露出。
## 画面本身不含菜单，木板、海报和按钮仍在 title_screen。

signal door_opened

const SKY := preload("res://art/title/title_sky.png")
const FAR := preload("res://art/title/ferry_evening.png")
const NEAR := preload("res://art/title/ferry_landing.png")
const DOOR_L := preload("res://art/title/door_left.png")
const DOOR_R := preload("res://art/title/door_right.png")
const PHONES := preload("res://art/title/headphones.png")
const CARD_MARK := preload("res://art/title/first_run_mark.png")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const LIGHTS_PATH := "res://art/title/title_lights.json"
const CANVAS := Vector2(384, 216)

var sky_rect := TextureRect.new()
var far_rect := TextureRect.new()
var near_rect := TextureRect.new()
var glow_layer := Control.new()
var veil := ColorRect.new()
var door := Control.new()
var left_leaf := TextureRect.new()
var right_leaf := TextureRect.new()
var gap_light := ColorRect.new()
var card_mark := TextureRect.new()
var card_prompt := Label.new()
var phones_icon := TextureRect.new()
var phones_text := Label.new()
var lights: Array = []
var stars: Array = []
var clock := 0.0
## card 标题卡 / closing 门合拢 / opening 门推开 / open 已开
var state := &"card"
var card_ready := false
var door_tween: Tween
var _closing := 1.0   # 0 门在屏外，1 门已合拢
var _opened := 0.0    # 0 合拢，1 推开到位

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for rect: TextureRect in [sky_rect, far_rect, near_rect]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(rect)
	sky_rect.texture = SKY
	far_rect.texture = FAR
	near_rect.texture = NEAR
	glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow_layer.draw.connect(_draw_glow)
	add_child(glow_layer)
	_load_lights()
	_build_overlays()
	resized.connect(_layout)
	_layout()

func _load_lights() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LIGHTS_PATH))
	if data is Dictionary:
		lights = data.get("lights", [])
		stars = data.get("stars", [])

func _build_overlays() -> void:
	veil.color = Color("#141a3c", 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(door)
	gap_light.color = Color("#f3d889", 0.0)
	gap_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door.add_child(gap_light)
	for pair in [[left_leaf, DOOR_L], [right_leaf, DOOR_R]]:
		var leaf: TextureRect = pair[0]
		leaf.texture = pair[1]
		leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		leaf.stretch_mode = TextureRect.STRETCH_TILE
		leaf.clip_contents = true
		leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		door.add_child(leaf)
	door.hide()
	card_mark.texture = CARD_MARK
	phones_icon.texture = PHONES
	for rect: TextureRect in [card_mark, phones_icon]:
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.modulate.a = 0.0
		add_child(rect)
	for label: Label in [card_prompt, phones_text]:
		label.add_theme_font_override("font", FACE)
		label.add_theme_font_size_override("font_size", 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.modulate.a = 0.0
		add_child(label)
	card_prompt.text = "按任意键开始"
	card_prompt.add_theme_color_override("font_color", Color("#fff0d0"))
	card_prompt.add_theme_color_override("font_outline_color", Color("#3d4565"))
	card_prompt.add_theme_constant_override("outline_size", 3)
	phones_text.text = "佩戴耳机游玩效果更佳"
	phones_text.add_theme_color_override("font_color", Color("#e4d8df"))

func _scale() -> float:
	return maxf(size.x / CANVAS.x, size.y / CANVAS.y)

func _ui_scale() -> float:
	return maxf(1.0, floorf(minf(size.y / 320.0, size.x / 540.0)))

## 与 title_screen 里木板同宽：门推开后，左扇正好停在木板的位置
func board_width() -> float:
	return roundf(235.0 * _ui_scale())

func _layout() -> void:
	if not is_node_ready() or size.x < 1:
		return
	var s := _scale()
	var extent := (CANVAS * s).ceil()
	var origin := ((size - extent) * Vector2(0.62, 0.5)).round()
	for rect: TextureRect in [sky_rect, far_rect, near_rect]:
		rect.size = extent
		rect.position = origin
	glow_layer.size = size
	veil.size = size
	door.size = size
	_apply_door()
	var ui := _ui_scale()
	var mark_scale := maxf(1.0, floorf(minf(size.y / 180.0, size.x / 300.0)))
	card_mark.size = (CARD_MARK.get_size() * mark_scale).round()
	card_mark.position = ((size - card_mark.size) * 0.5 - Vector2(0, 28 * ui)).round()
	card_prompt.size = Vector2(size.x, 24)
	card_prompt.scale = Vector2.ONE * ui
	card_prompt.pivot_offset = Vector2(size.x * 0.5, 0)
	card_prompt.position = Vector2(0, roundf(card_mark.position.y + card_mark.size.y + 14 * ui))
	phones_icon.size = PHONES.get_size() * ui
	phones_icon.position = Vector2(roundf((size.x - phones_icon.size.x) * 0.5), roundf(size.y - phones_icon.size.y - 52 * ui))
	phones_text.size = Vector2(size.x, 24)
	phones_text.scale = Vector2.ONE * ui
	phones_text.pivot_offset = Vector2(size.x * 0.5, 0)
	phones_text.position = Vector2(0, roundf(size.y - 36 * ui))

# 合拢：两扇从屏外滑到中线。推开：左扇退到木板的位置，右扇滑出屏外。
func _apply_door() -> void:
	var half := size.x * 0.5
	var left_w := maxf(half, board_width())
	var left_edge := lerpf(half, board_width(), _opened)
	left_leaf.size = Vector2(left_w, size.y)
	left_leaf.position = Vector2(lerpf(-left_w, left_edge - left_w, _closing), 0)
	right_leaf.size = Vector2(half, size.y)
	right_leaf.position = Vector2(lerpf(size.x, half + (size.x - half) * _opened, _closing), 0)
	var seam := maxf(2.0, floorf(size.y / 108.0))
	gap_light.size = Vector2(seam * 3.0, size.y)
	gap_light.position = Vector2(half - gap_light.size.x * 0.5, 0)
	var spill := clampf(_opened * 10.0, 0.0, 1.0) * (1.0 - clampf((_opened - 0.12) * 5.0, 0.0, 1.0))
	gap_light.color.a = 0.7 * spill

func _close_to(value: float) -> void:
	_closing = value
	_apply_door()

func _open_to(value: float) -> void:
	_opened = value
	_apply_door()

func _draw_glow() -> void:
	var s := _scale()
	var origin := far_rect.position
	for light: Array in lights:
		var center: Vector2 = origin + Vector2(light[0] + 0.5, light[1] + 0.5) * s
		var radius: float = float(light[2]) * s * 0.9
		var moon: bool = int(light[3]) == 1
		var breath := 0.5 + 0.5 * sin(clock * (0.6 if moon else 1.7) + float(light[0]) * 0.37)
		var tone := Color("#e6d6ee") if moon else Color("#f6d78a")
		for ring in 8:
			var t := float(ring) / 8.0
			var alpha := (0.022 + 0.03 * breath) * (1.0 - t) * (0.6 if moon else 1.0)
			glow_layer.draw_circle(center, radius * (1.0 - t * 0.8), Color(tone.r, tone.g, tone.b, alpha))
	for index in stars.size():
		var star: Array = stars[index]
		var phase := sin(clock * 1.4 + float(index) * 2.17)
		if phase > 0.55:
			var at: Vector2 = origin + Vector2(star[0], star[1]) * s
			glow_layer.draw_rect(Rect2(at, Vector2(s, s)), Color("#ffffff", 0.9 * (phase - 0.55) / 0.45))

func _process(delta: float) -> void:
	clock += delta
	var s := _scale()
	var drift := sin(clock * 0.21)
	var base := ((size - (CANVAS * s).ceil()) * Vector2(0.62, 0.5)).round()
	sky_rect.position = base + Vector2(round(drift * 1.0 * s), 0)
	far_rect.position = base + Vector2(round(drift * 2.0 * s), 0)
	near_rect.position = base + Vector2(round(-drift * 3.0 * s), 0)
	glow_layer.queue_redraw()
	if state == &"card" and card_ready:
		card_prompt.modulate.a = 0.55 + 0.45 * sin(clock * 2.6)

## 标题卡：只有远景，压一层深蓝，居中大字，字下一行提示，最下面是耳机提示。近景和门都先不出现。
func play_card() -> void:
	state = &"card"
	card_ready = false
	door.hide()
	near_rect.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(veil, "color:a", 0.5, 1.4)
	tween.parallel().tween_property(card_mark, "modulate:a", 1.0, 1.4).set_delay(0.5)
	tween.tween_interval(0.3)
	tween.tween_property(card_prompt, "modulate:a", 1.0, 0.6)
	tween.parallel().tween_property(phones_icon, "modulate:a", 0.85, 0.8)
	tween.parallel().tween_property(phones_text, "modulate:a", 0.8, 0.8)
	tween.tween_callback(func(): card_ready = true)

## 按键后：字和提示退场，门从两边合拢，停一拍，再推开。
func accept_card_key() -> void:
	if state != &"card" or not card_ready:
		return
	card_ready = false
	state = &"closing"
	var out := create_tween().set_parallel(true)
	for node: CanvasItem in [card_mark, card_prompt, phones_icon, phones_text]:
		out.tween_property(node, "modulate:a", 0.0, 0.35)
	_closing = 0.0
	_opened = 0.0
	_apply_door()
	door.show()
	door_tween = create_tween()
	door_tween.tween_method(_close_to, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	door_tween.tween_callback(_swap_behind_door)
	door_tween.tween_interval(0.5)
	door_tween.tween_callback(func(): state = &"opening")
	door_tween.tween_method(_open_to, 0.0, 1.0, 3.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	door_tween.tween_callback(_finish_open)

# 门合拢后，在门后把压暗去掉、近景放回来，门推开时露出的就是完整的活景
func _swap_behind_door() -> void:
	veil.color.a = 0.0
	near_rect.modulate.a = 1.0
	for node: CanvasItem in [card_mark, card_prompt, phones_icon, phones_text]:
		node.modulate.a = 0.0

func _finish_open() -> void:
	state = &"open"
	door_opened.emit()

## 门正在动时再按键：直接推到位
func skip_door() -> void:
	if state != &"closing" and state != &"opening":
		return
	if door_tween:
		door_tween.kill()
	_swap_behind_door()
	_closing = 1.0
	_opened = 1.0
	_apply_door()
	_finish_open()

## 同一次启动里回到标题：直接是门开着的景，不再重放开场
func show_open() -> void:
	state = &"open"
	veil.color.a = 0.0
	near_rect.modulate.a = 1.0
	_closing = 1.0
	_opened = 1.0
	door.show()
	_apply_door()
