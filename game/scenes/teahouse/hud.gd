extends Control

signal advance_requested
signal slot_chosen(kind: StringName, slot: int, overwrite: bool)
signal reply_chosen(index: int)

const TITLE_SCREEN := preload("res://scenes/title/title_screen.tscn")
const TicketStyle := preload("res://scenes/title/ticket_style.gd")
const BOX_READY = preload("res://art/teahouse/hud/four_echo_ready.png")
const BOX_OPEN = preload("res://art/teahouse/hud/four_echo_open.png")
const STONE_ANCHORS := [Vector2(25, 35), Vector2(39, 35), Vector2(53, 34), Vector2(67, 34)]
const WRIST_TURN_SECONDS := 0.16
const UI_FONT: Font = preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const FONT_PX := 16
const FRAME = preload("res://art/teahouse/hud/lacquer_panel.png")
const PLAQUE = preload("res://art/teahouse/hud/lacquer_tag.png")
const ICONS = preload("res://art/teahouse/hud/status_icons.png")
const CRESTS = preload("res://art/teahouse/hud/embroidered_crests.png")
const BUTTON_READY = preload("res://art/teahouse/hud/action.png")
const BUTTON_HOVER = preload("res://art/teahouse/hud/action_hover.png")
const BUTTON_DOWN = preload("res://art/teahouse/hud/action_pressed.png")
const BUTTON_FOCUS = preload("res://art/teahouse/hud/action_focus.png")
const CARD_ART := preload("res://scenes/teahouse/card_illustration.gd")
const TICKETS := preload("res://art/teahouse/hud/ticket_icons.png")
const EYE := preload("res://art/opera/white_snake/wave_open.png")
const TILES := {&"letter":0, &"umbrella":1, &"shuttle":2, &"boat":3, &"gate":4, &"lantern":5,
	&"tea":6, &"chest":7, &"dodge":8, &"silk":9, &"chime":10, &"ribbon":11, &"flute":12,
	&"wheel":13, &"guard":14, &"drum":15}
const PAPER := Color("#fff1d8")
const HONEY := Color("#f1ca80")
const AQUA := Color("#a8dbd4")
const DEEP := Color("#263348")
const PALE := Color("#dce8e1")
const BRASS := Color("#997b59")
const JADE_INK := Color("#527475")

const HINTS := {
	"flute_bonus": "箫引　多装一颗亮纹石",
	"wind_step": "风火步　闪避提前回转",
	"brocade_guard": "云锦　挡下这一击",
	"thunder_hit": "雷鼓　末石应拍",
	"guard": "护心绸挡下了一击",
	"charm": "铜铃送来一颗亮纹石",
	"water_step": "走水鞋　＋一颗石子",
	"echo": "回声扣　再响一声",
	"charged": "得到亮纹石",
	"beat_hit": "合拍",
	"crash": "纸人撞桌了，趁现在装石",
}
const FEEDBACK_ART := {"flute_bonus":&"flute","wind_step":&"wheel","brocade_guard":&"guard",
	"thunder_hit":&"drum","guard":&"silk","charm":&"chime","water_step":&"dodge","echo":&"chime",
	"empty":&"box","full":&"close","wait":&"drum","load_wait":&"drum","charged":&"stone",
	"beat_loaded":&"stone","beat_hit":&"gong","charged_hit":&"stone","box_open":&"box",
	"open":&"box","loaded":&"regular_stone","crash":&"dodge"}

@onready var card: PanelContainer = $Card
@onready var content: VBoxContainer = $Card/Content
@onready var heading: Label = $Card/Content/Header/Title
@onready var body_copy: Label = $Card/Content/Body
@onready var card_illustration = $Card/Content/Illustration
@onready var result_copy: Label = $Card/Content/Result
@onready var next_stop: Label = $Card/Content/NextStop
@onready var interval = $Interval
@onready var action_button: Button = $Card/Content/Action
@onready var bubble = $NpcBubble
@onready var minimap = $Minimap
@onready var leave_shade: Control = $LeaveShade
@onready var leave_panel: PanelContainer = $LeaveShade/Center/Panel
@onready var leave_prompt: Label = $LeaveShade/Center/Panel/Content/Prompt
@onready var checkpoint_note: Label = $LeaveShade/Center/Panel/Content/Checkpoint
@onready var cancel_leave: Button = $LeaveShade/Center/Panel/Content/Choices/Cancel
@onready var confirm_leave: Button = $LeaveShade/Center/Panel/Content/Choices/Leave
var return_to_title := false
var quitting_to_desktop := false
var leave_caller: Control

var title_screen: Control
var difficulty_picker: Control
var tag_skin: StyleBoxTexture
var mode := "playing"
var objective := ""
var objective_icon: StringName
var objective_picture: Texture2D
var notice_icon: StringName
var objective_bounds := Rect2()
var place := "镇口茶棚"
var relic_name := ""
var arrangement_note := ""
var adversary := ""
var remaining_health := 0
var health_segments := 0
var exploring := false
var health := 4
var equipment: Array[StringName] = []
var letter_in_box := -1
var stones: Array[bool] = []
var open_box := false
var weapon_visible := true
var on_target := false
var aiming_at_lamp := false
var on_pulse := false
var previous_pose_open := false
var turn_left := 0.0
var beat_phase := 0.0
var beat_index := 0
var recoil := 0.0
var hit_mark := 0.0
var hurt_flash := 0.0
var sway := 0.0
var walk_speed := 0.0
var walk_phase := 0.0
var notice := ""
var notice_time := 0.0
var mode_title := ""
var mode_body := ""
var mode_action := ""
const Notes := preload("res://scenes/opera/curtain_notes.gd")
var encore: Tween
const PocketStage := preload("res://scenes/opera/pocket_stage.gd")
var pocket: PocketStage
var showing_finale := false
var report_props: Array = []
var copy_bill := Button.new()
var unit := 1.0

func _ready() -> void:
	var achievement_toast := preload("res://scenes/teahouse/achievement_toast.gd").new()
	achievement_toast.name = "AchievementToast"
	add_child(achievement_toast)
	heading.add_theme_font_override("font", UI_FONT)
	heading.add_theme_color_override("font_color", PAPER)
	body_copy.add_theme_font_override("font", UI_FONT)
	body_copy.add_theme_constant_override("line_spacing", 3)
	body_copy.add_theme_color_override("font_color", PALE)
	for line: Label in [result_copy, next_stop]:
		line.add_theme_font_override("font", UI_FONT)
		line.add_theme_font_size_override("font_size", FONT_PX)
	result_copy.add_theme_color_override("font_color", HONEY)
	next_stop.add_theme_color_override("font_color", AQUA)
	interval.advance_requested.connect(func(): advance_requested.emit())
	interval.leave_requested.connect(_open_leave)
	leave_panel.add_theme_stylebox_override("panel", _frame(FRAME, 23, 22, 18))
	for label: Label in [leave_prompt, checkpoint_note]:
		label.add_theme_font_override("font", UI_FONT)
		label.add_theme_font_size_override("font_size", FONT_PX)
	leave_prompt.add_theme_color_override("font_color", HONEY)
	checkpoint_note.add_theme_color_override("font_color", PAPER)
	for button: Button in [cancel_leave, confirm_leave]:
		TicketStyle.apply(button)
	cancel_leave.pressed.connect(_cancel_leave)
	confirm_leave.pressed.connect(_leave)
	action_button.add_theme_font_override("font", UI_FONT)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		action_button.add_theme_color_override(state, DEEP)
	card.add_theme_stylebox_override("panel", _frame(FRAME, 23, 28, 22))
	tag_skin = _frame(PLAQUE, 15)
	action_button.add_theme_stylebox_override("normal", _frame(BUTTON_READY, 9, 18, 9))
	action_button.add_theme_stylebox_override("hover", _frame(BUTTON_HOVER, 9, 18, 9))
	action_button.add_theme_stylebox_override("pressed", _frame(BUTTON_DOWN, 9, 18, 9))
	action_button.add_theme_stylebox_override("focus", _frame(BUTTON_FOCUS, 8))
	action_button.pressed.connect(func(): advance_requested.emit())
	get_node("/root/RunState").review_changed.connect(_refresh_review)
	content.add_child(copy_bill)
	content.move_child(copy_bill,action_button.get_index())
	TicketStyle.apply(copy_bill)
	copy_bill.text = "复制本局戏单"
	copy_bill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	copy_bill.pressed.connect(func():
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(get_node("/root/RunState").share_bill)
			copy_bill.text = "已复制 · 可粘贴分享"
		else: copy_bill.text = "请截图保存戏单")
	bubble.reply_chosen.connect(func(index: int): reply_chosen.emit(index))
	resized.connect(_layout)
	card.resized.connect(func(): call_deferred("_place_card"))
	_apply_mode()

func _frame(texture: Texture2D, border: int, inset_x := 0, inset_y := 0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, border)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = inset_x
	style.content_margin_right = inset_x
	style.content_margin_top = inset_y
	style.content_margin_bottom = inset_y
	return style

func _ui_copy(value: String) -> String:
	return value.strip_edges().replace("。", "，").replace(".", "，").replace("，\n", "\n").trim_suffix("，")

func set_mode(new_mode: String, title: String, body: String, action: String) -> void:
	mode = new_mode
	mode_title = _ui_copy(title)
	mode_body = _ui_copy(body)
	mode_action = _ui_copy(action)
	notice_time = 0.0
	if is_node_ready():
		_apply_mode()

func _apply_mode() -> void:
	_clear_stage()
	showing_finale = false
	if encore: encore.kill()
	var report := mode in ["failed","credits"] and not str(get_node("/root/RunState").share_bill).is_empty()
	copy_bill.visible = report
	copy_bill.text = "复制本局戏单"
	if mode != "dialogue":
		var booklet := get_node_or_null("ShownBooklet")
		if booklet: booklet.hide()
	minimap.visible = mode == "playing" and is_instance_valid(minimap.world)
	card.visible = mode not in ["intro", "playing", "dialogue", "paused", "failed", "route_map"]
	if report: card.show()
	if mode in ["paused", "failed"] and not report:
		var detail := mode_body
		if mode == "paused":
			detail = objective
			if not relic_name.is_empty():
				detail += "\n" + relic_name
		interval.present(mode, mode_title, detail, mode_action, place)
	else:
		interval.dismiss()
	if mode == "intro":
		if not is_instance_valid(title_screen):
			title_screen = TITLE_SCREEN.instantiate()
			add_child(title_screen)
			title_screen.slot_chosen.connect(func(kind: StringName, slot: int, overwrite: bool): slot_chosen.emit(kind,slot,overwrite))
			title_screen.quit_requested.connect(_open_leave.bind(false))
		title_screen.present(mode_body)
	elif is_instance_valid(title_screen):
		title_screen.hide()
		title_screen.queue_free()
		title_screen = null
	if mode == "dialogue":
		bubble.present(mode_body)
	else:
		bubble.dismiss()
	mouse_filter = Control.MOUSE_FILTER_STOP if card.visible or interval.visible else Control.MOUSE_FILTER_IGNORE
	heading.text = mode_title
	body_copy.text = mode_body
	body_copy.visible = not mode_body.is_empty()
	if report:
		var text: String = get_node("/root/RunState").share_bill
		heading.text = text.get_slice("\n",0).trim_prefix("《又一声》")
		_refresh_review()
		body_copy.show()
	result_copy.hide()
	next_stop.hide()
	card_illustration.present([], false)
	action_button.visible = not mode_action.is_empty()
	action_button.text = mode_action + "　[Enter]"
	if card.visible and action_button.visible:
		action_button.grab_focus()
	_layout()
	queue_redraw()

func pick_difficulty(start_run: Callable, cancel := Callable(), commit := Callable(), offer_practice := false) -> void:
	if is_instance_valid(difficulty_picker): return
	var previous_focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(title_screen): title_screen.set_process_input(false)
	difficulty_picker = preload("res://scenes/title/run_difficulty.tscn").instantiate()
	difficulty_picker.commit = commit
	difficulty_picker.offer_practice = offer_practice
	add_child(difficulty_picker)
	difficulty_picker.closed.connect(func(accepted: bool, skip: bool):
		difficulty_picker.hide()
		difficulty_picker.queue_free()
		difficulty_picker = null
		if is_instance_valid(title_screen): title_screen.set_process_input(true)
		if accepted:
			if offer_practice: start_run.call(skip)
			else: start_run.call()
		else:
			if cancel.is_valid(): cancel.call()
			elif is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree(): previous_focus.grab_focus()
	, CONNECT_ONE_SHOT)

func _open_leave(to_title: bool) -> void:
	if leave_shade.visible:
		return
	return_to_title = to_title
	leave_caller = get_viewport().gui_get_focus_owner()
	var destination := "返回标题" if to_title else "退出到桌面"
	leave_prompt.text = destination + "？"
	confirm_leave.text = destination
	var state = get_node("/root/RunState")
	checkpoint_note.text = ""
	if state.bill:
		checkpoint_note.text = "戏单已保存，续玩从本折候场或戏船开始"
	elif state.in_run:
		var room_name := "镇口茶棚" if state.destination == &"teahouse" else str(state.ROOM_NAMES.get(state.destination, "渡口"))
		checkpoint_note.text = "续玩从%s入口开始" % room_name
	checkpoint_note.visible = not checkpoint_note.text.is_empty()
	interval.set_process_input(false)
	if is_instance_valid(title_screen):
		title_screen.set_process_input(false)
	move_child(leave_shade, -1)
	leave_shade.show()
	cancel_leave.grab_focus()

func _cancel_leave() -> void:
	if quitting_to_desktop:
		return
	leave_shade.hide()
	interval.set_process_input(true)
	if is_instance_valid(title_screen):
		title_screen.set_process_input(true)
	if is_instance_valid(leave_caller) and leave_caller.is_visible_in_tree():
		leave_caller.grab_focus()

func _leave() -> void:
	if quitting_to_desktop:
		return
	if return_to_title:
		get_node("/root/RunState").return_to_title()
	else:
		quitting_to_desktop = true
		var tree := get_tree()
		var music := tree.current_scene.get_node_or_null("TeaSound")
		if music and music.has_method("finish_for_desktop"):
			await music.finish_for_desktop()
		tree.quit()

func _input(event: InputEvent) -> void:
	if is_instance_valid(pocket) and event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo(): advance_requested.emit()
		return
	if is_instance_valid(action_button) and action_button.is_visible_in_tree() and action_button.has_focus() and not leave_shade.visible and event.is_action(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo(): advance_requested.emit()
		return
	if not is_instance_valid(leave_shade) or not leave_shade.is_visible_in_tree():
		return
	if not (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel"):
		_cancel_leave()
	elif event.is_action_pressed(&"ui_accept"):
		if confirm_leave.has_focus():
			_leave()
		else:
			_cancel_leave()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev"):
		(cancel_leave if confirm_leave.has_focus() else confirm_leave).grab_focus()

func set_card_details(result: String, destination: String, subjects: Array = []) -> void:
	result_copy.text = _ui_copy(result)
	result_copy.visible = not result.is_empty()
	next_stop.text = "下一站　" + _ui_copy(destination)
	next_stop.visible = not destination.is_empty()
	card_illustration.present(subjects, size.y / unit < 440)
	_layout()

func curtain_lesson(id: StringName) -> void:
	if PocketStage.TITLES.has(id):
		_open_stage([id])
	else:
		_play_beats(Notes.MOMENTS[id])

func _open_stage(order: Array) -> void:
	_clear_stage()
	card.hide()
	pocket = PocketStage.new()
	add_child(pocket)
	pocket.start(order,"看戏单" if showing_finale else mode_action)
	pocket.skip_requested.connect(func(): advance_requested.emit())
	pocket.ended.connect(func():
		if not finish_finale():
			_clear_stage()
			card.show()
			action_button.grab_focus()
			_layout()
	,CONNECT_ONE_SHOT)

func _clear_stage() -> void:
	if is_instance_valid(pocket):
		pocket.hide()
		pocket.queue_free()
		pocket = null


func curtain_finale(plays: Array) -> void:
	if mode not in ["credits","failed"] or not copy_bill.visible: return
	showing_finale = true
	report_props = card_illustration.subjects.duplicate() if mode == "credits" else [Notes.MOMENTS[plays.back()][1][0]]
	copy_bill.hide()
	result_copy.hide()
	heading.text = "散场小戏"
	action_button.text = "跳过 · 看本局戏单　[Enter]"
	if PocketStage.TITLES.has(plays.back()):
		_open_stage(plays)
	else:
		_play_beats(Notes.MOMENTS[plays.back()])

func finish_finale() -> bool:
	if not showing_finale: return false
	_clear_stage()
	card.show()
	action_button.grab_focus()
	showing_finale = false
	if encore: encore.kill()
	var report: String = get_node("/root/RunState").share_bill
	heading.text = report.get_slice("\n",0).trim_prefix("《又一声》")
	card_illustration.present(report_props,size.y/unit < 440)
	result_copy.visible = not result_copy.text.is_empty() and mode == "credits"
	action_button.text = mode_action + "　[Enter]"
	copy_bill.show()
	_refresh_review()
	return true

func _play_beats(beats: Array) -> void:
	if encore: encore.kill()
	var original := body_copy.text
	var props: Array = card_illustration.subjects.duplicate()
	body_copy.show()
	encore = create_tween()
	_show_lesson(beats[0],0)
	for i in beats.size():
		if i > 0: encore.tween_callback(_show_lesson.bind(beats[i], i))
		encore.tween_interval(4.0)
	encore.tween_callback(func():
		if finish_finale(): return
		body_copy.text = original
		body_copy.visible = not original.is_empty()
		card_illustration.present(props,size.y/unit < 440)
		_layout())

func _show_lesson(beat: Array, i: int) -> void:
	body_copy.text = ("第 %d 幕　/　3" if showing_finale else "台口小戏　%d / 3") % [i+1] + "\n" + beat[1]
	card_illustration.present([beat[0]],size.y/unit < 440)
	_layout()

func _layout() -> void:
	if not is_instance_valid(card) or size.x < 1.0 or size.y < 1.0:
		return
	unit = maxf(1.0, floorf(minf(size.x / 832.0, size.y / 468.0)))
	var canvas := size / unit
	bubble.scale = Vector2.ONE * unit
	bubble.size = canvas
	card.scale = Vector2.ONE * unit
	heading.add_theme_font_size_override("font_size", FONT_PX * 2)
	for label in [body_copy, action_button]:
		label.add_theme_font_size_override("font_size", FONT_PX)
	content.add_theme_constant_override("separation", 8 if canvas.y < 440 else 11)
	if card_illustration.visible:
		card_illustration.custom_minimum_size.y = 70 if canvas.y < 440 else 96
	var margin := _margin(canvas)
	var width := minf(552, canvas.x - 2.0 * margin)
	card.size = Vector2(width, 0)
	call_deferred("_place_card")
	queue_redraw()

func _margin(canvas: Vector2) -> float:
	return 12.0 if canvas.x < 800 else 22.0

func _place_card() -> void:
	if not card.visible:
		return
	card.size.y = card.get_combined_minimum_size().y
	var margin := _margin(size / unit) * unit
	var fit := minf(unit, minf((size.y - 2.0 * margin) / maxf(1.0, card.size.y), (size.x - 2.0 * margin) / maxf(1.0, card.size.x)))
	card.scale = Vector2.ONE * maxf(0.1, fit)
	card.position = ((size - card.size * card.scale) * 0.5).round()

func show_stamp(id: StringName) -> void:
	var old := get_node_or_null("ShownBooklet")
	if old:
		remove_child(old)
		old.queue_free()
	var booklet := preload("res://scenes/teahouse/stamp_booklet.gd").new()
	booklet.name = "ShownBooklet"
	booklet.stamp = id
	add_child(booklet)
	move_child(booklet,bubble.get_index())

func set_npc_anchor(at: Vector2, visible_on_screen: bool) -> void:
	bubble.track_head(at / unit - Vector2(0,14), visible_on_screen)

func set_npc_choices(choices: PackedStringArray) -> void:
	var clean := PackedStringArray()
	for choice in choices:
		clean.append(_ui_copy(choice))
	bubble.set_choices(clean)

func set_adversary(label: String, remaining: int, total: int) -> void:
	if adversary == label and remaining_health == remaining and health_segments == total:
		return
	adversary = label
	remaining_health = remaining
	health_segments = total
	queue_redraw()

func set_place(location: String, equipped := "", arrangement := "") -> void:
	arrangement_note = arrangement
	place = location
	relic_name = equipped
	queue_redraw()

func set_objective(text: String, icon: StringName = &"", picture: Texture2D = null) -> void:
	objective = _ui_copy(text)
	objective_icon = icon
	objective_picture = picture
	queue_redraw()

func set_exploring(value: bool) -> void:
	exploring = value
	queue_redraw()

func set_equipment(relic: StringName, charm: StringName) -> void:
	var slots: Array[StringName] = []
	var art := {&"wardrobe":&"chest", &"riverside":&"dodge", &"silk":&"silk", &"chime":&"chime", &"ribbon":&"ribbon"}
	for item in [relic,charm]:
		if art.has(item): slots.append(art[item])
	if slots!=equipment:
		equipment=slots
		queue_redraw()

func set_player_state(hp: int, rounds: Array[bool], is_open: bool) -> void:
	health = clampi(hp, 0, 4)
	stones = rounds.duplicate()
	if is_open != open_box:
		previous_pose_open = _show_open_pose()
		open_box = is_open
		turn_left = WRIST_TURN_SECONDS
	queue_redraw()

func sight_target(target: Node3D) -> void:
	var focused := is_instance_valid(target)
	var lamp := focused and target.is_in_group(&"shootable_lamps")
	if on_target != focused or aiming_at_lamp != lamp:
		on_target = focused
		aiming_at_lamp = lamp
		queue_redraw()

func set_beat(phase: float, index: int, timed := false) -> void:
	on_pulse = timed
	beat_phase = clampf(phase, 0.0, 1.0)
	beat_index = index
	queue_redraw()

func set_motion(horizontal_speed: float) -> void:
	walk_speed = clampf(horizontal_speed, 0.0, 6.0)

func notify(kind: String) -> void:
	if HINTS.has(kind):
		notice = HINTS[kind]
		notice_icon = FEEDBACK_ART.get(kind, &"")
		notice_time = 0.85
	match kind:
		"crash": notice_time = 1.5
		"shot": recoil = 1.0
		"hit", "beat_hit", "charged_hit": hit_mark = 0.18
		"hurt": hurt_flash = 0.36
		"dodge": sway = 1.0
		"box_closed", "close": notice_time = 0.0
	queue_redraw()

func say_patron(words: String, icon: StringName) -> void:
	notice = words
	notice_icon = icon
	notice_time = 3.6
	queue_redraw()

func _process(delta: float) -> void:
	if mode != "playing":
		return
	walk_phase = fmod(walk_phase + delta * walk_speed * 2.3, TAU)
	if turn_left <= 0.0 and walk_speed < 0.01 and maxf(maxf(recoil, hit_mark), maxf(hurt_flash, maxf(notice_time, sway))) <= 0.0:
		return
	turn_left = maxf(0.0, turn_left - delta)
	recoil = move_toward(recoil, 0.0, delta * 6.5)
	sway = move_toward(sway, 0.0, delta * 3.5)
	hit_mark = maxf(0.0, hit_mark - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	notice_time = maxf(0.0, notice_time - delta)
	queue_redraw()

func _text(at: Vector2, value: String, color: Color) -> void:
	draw_string(UI_FONT, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, color)

func _icon(index: int, at: Vector2, zoom := 1) -> void:
	var source := Rect2(index * 16, 0, 16, 16)
	draw_texture_rect_region(ICONS, Rect2(at.round(), Vector2(16,16) * zoom), source)

func _draw_action_icon(slot: Rect2, icon: StringName, picture: Texture2D = null) -> void:
	var sprite := picture
	var source := Rect2()
	if sprite == null:
		if TILES.has(icon):
			var index: int = TILES[icon]
			sprite = TICKETS
			source = Rect2((index % 4)*64, (index / 4)*36, 64, 36)
		elif CARD_ART.TEXTURES.has(icon):
			sprite = CARD_ART.TEXTURES[icon]
			source = CARD_ART.REGIONS.get(icon, Rect2())
		else:
			match icon:
				&"close":
					sprite = BOX_READY
					source = Rect2(6,4,78,48)
				&"regular_stone":
					sprite = ICONS
					source = Rect2(80,0,16,16)
				&"wave": sprite = EYE
				&"fork":
					var p := slot.get_center().round()
					for side in [-1,1]:
						draw_line(p+Vector2(0,6),p+Vector2(side*10,-5),AQUA,3)
						draw_rect(Rect2(p+Vector2(side*10-2,-6),Vector2(4,4)),HONEY)
					draw_rect(Rect2(p+Vector2(-1,5),Vector2(3,7)),AQUA)
					return
	if sprite == null: return
	if not source.has_area(): source = Rect2(Vector2.ZERO,sprite.get_size())
	var factor := minf(slot.size.x/source.size.x,slot.size.y/source.size.y)
	var extent := (source.size*factor).round()
	draw_texture_rect_region(sprite,Rect2((slot.get_center()-extent*0.5).round(),extent),source)

func _draw() -> void:
	if not is_node_ready():
		return
	if mode in ["intro", "dialogue", "paused", "failed", "route_map"]:
		return
	if mode != "playing":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.13, 0.20, 0.25))
		return
	var canvas := size / unit
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	if not exploring and weapon_visible:
		_draw_box(canvas)
	var objective_rect := _draw_objective(canvas)
	objective_bounds = objective_rect
	var progress := Rect2()
	if not exploring and health_segments > 0:
		progress = _draw_adversary(canvas, objective_rect)
	minimap.place_on_hud(canvas, unit, _margin(canvas), objective_rect, progress)
	if exploring:
		return
	_draw_status(canvas)
	if weapon_visible:
		_draw_reticle(canvas)
	if notice_time > 0.0:
		var text_width := UI_FONT.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x
		var width := text_width+56
		var x := roundf((canvas.x-width)/2)
		var status_end := _margin(canvas)+122+30*equipment.size()
		var y := canvas.y-62 if x >= status_end else canvas.y-_margin(canvas)-70
		var rect := Rect2(Vector2(x,y),Vector2(width,32))
		draw_style_box(tag_skin,rect)
		_draw_action_icon(Rect2(rect.position+Vector2(8,4),Vector2(28,24)),notice_icon)
		_text(rect.position + Vector2(41, 7 + UI_FONT.get_ascent(FONT_PX)), notice, PAPER)
	if hurt_flash > 0.0:
		var tint := Color(0.92, 0.45, 0.36, hurt_flash * 2.1)
		for x in [0.0, canvas.x - 25.0]:
			for y in [0.0, canvas.y - 3.0]:
				draw_rect(Rect2(x,y,25,3),tint)
		for x in [0.0, canvas.x - 3.0]:
			for y in [0.0, canvas.y - 25.0]:
				draw_rect(Rect2(x,y,3,25),tint)

func _draw_objective(canvas: Vector2) -> Rect2:
	if objective.is_empty():
		return Rect2()
	var margin := _margin(canvas)
	var left := 38.0
	var max_width := minf(456, canvas.x - 2 * margin)
	var line_width := UI_FONT.get_string_size(objective, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x
	var label_width := UI_FONT.get_string_size(arrangement_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var width := minf(maxf(line_width,label_width) + left + 12, max_width)
	var measure := width - left - 12
	var label_height := 17 if not arrangement_note.is_empty() else 0
	var body_height := UI_FONT.get_multiline_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,measure,FONT_PX).y
	var height := maxf(31, 10 + label_height + body_height)
	var rect := Rect2(margin, margin, width, height)
	draw_rect(rect, Color("#263446ed"))
	draw_rect(Rect2(rect.position, Vector2(3,height)), HONEY)
	draw_rect(Rect2(rect.position+Vector2(3,height-1),Vector2(width-3,1)), JADE_INK)
	var icon := Rect2(rect.position + Vector2(6,(rect.size.y-27)*0.5),Vector2(27,27))
	if objective_picture != null or objective_icon != &"":
		_draw_action_icon(icon,objective_icon,objective_picture)
	else:
		draw_texture_rect_region(CRESTS,icon,Rect2(0,0,42,55))
	var start := rect.position + Vector2(left,6)
	if label_height > 0:
		draw_string(UI_FONT,start + Vector2(0,UI_FONT.get_ascent(13)),arrangement_note,HORIZONTAL_ALIGNMENT_LEFT,measure,13,HONEY)
	var baseline := start + Vector2(0,label_height + UI_FONT.get_ascent(FONT_PX))
	draw_multiline_string(UI_FONT,baseline.round(),objective,HORIZONTAL_ALIGNMENT_LEFT,measure,FONT_PX,-1,PAPER)
	return rect

func _draw_status(canvas: Vector2) -> void:
	var margin := _margin(canvas)
	var pos := Vector2(margin, canvas.y - margin - 29).round()
	var plaque := Rect2(pos, Vector2(113,29))
	draw_rect(plaque, Color("#263446e8"))
	_text(pos + Vector2(6,5 + UI_FONT.get_ascent(FONT_PX)), "气血", PALE)
	for i in 4:
		_icon(2 if i < health else 3, pos + Vector2(42 + i*17,6))
	for i in equipment.size():
		_draw_action_icon(Rect2(pos + Vector2(118 + i*30,1),Vector2(28,27)),equipment[i])

func _draw_adversary(canvas: Vector2, objective_rect: Rect2) -> Rect2:
	var margin := _margin(canvas)
	var width := 198.0
	var origin := Vector2(canvas.x - margin - width, margin)
	if objective_rect.has_area() and origin.x < objective_rect.end.x + 8:
		origin.y = objective_rect.end.y + 7
	var rect := Rect2(origin, Vector2(width, 50))
	draw_style_box(tag_skin, rect)
	draw_texture_rect_region(CRESTS, Rect2(origin + Vector2(4,-3), Vector2(42,55)), Rect2(42,0,42,55))
	_text(origin + Vector2(50, 8 + UI_FONT.get_ascent(FONT_PX)), adversary, PAPER)
	var stride := floorf((width - 64.0) / health_segments)
	for i in health_segments:
		var tile := Rect2(origin + Vector2(50 + i * stride, 32), Vector2(maxf(1,stride-2), 5))
		draw_rect(tile, BRASS if i < remaining_health else JADE_INK)
		if i < remaining_health:
			draw_rect(Rect2(tile.position + Vector2(0,1), Vector2(tile.size.x,2)), HONEY)
	return rect

func _draw_reticle(canvas: Vector2) -> void:
	var center := (canvas * 0.5).round()
	var beat_distance := minf(beat_phase, 1.0 - beat_phase)
	var spread := roundf(9.0 + beat_distance * 32.0)
	var ink := Color("#283348")
	var gold := Color("#ffda58")
	draw_rect(Rect2(center-Vector2(2,2),Vector2(5,5)), ink)
	draw_rect(Rect2(center-Vector2.ONE,Vector2(3,3)), gold if on_target else PAPER)
	# Gold corner marks belong to the target. The moving clappers mark musical time.
	if on_target:
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := center + Vector2(x*6,y*6)
				draw_line(corner,corner-Vector2(x*3,0),ink,4)
				draw_line(corner,corner-Vector2(0,y*3),ink,4)
				draw_line(corner,corner-Vector2(x*3,0),gold,2)
				draw_line(corner,corner-Vector2(0,y*3),gold,2)
	for side in [-1,1]:
		var pos := center + Vector2(side*spread,0)
		draw_rect(Rect2(pos-Vector2(2,4),Vector2(5,9)),ink)
		draw_rect(Rect2(pos-Vector2(1,3),Vector2(3,7)),PAPER if on_pulse else AQUA)
	for i in 4:
		var pip := center + Vector2(i*7-13,13)
		draw_rect(Rect2(pip-Vector2.ONE,Vector2(7,5)),ink)
		var tint := JADE_INK
		if i < stones.size():
			tint = HONEY if stones[i] else PAPER
		draw_rect(Rect2(pip,Vector2(5,3)),tint)
	var caption := ""
	if open_box:
		caption = "补石中"
	elif aiming_at_lamp:
		caption = "左键 打灯"
	elif stones.is_empty():
		caption = "左键 补石"
	if not caption.is_empty():
		var width := UI_FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_PX).x
		var pos := center + Vector2(-roundf(width/2),23)
		draw_rect(Rect2(pos-Vector2(4,1),Vector2(width+8,19)),ink)
		_text(pos+Vector2(0,UI_FONT.get_ascent(FONT_PX)),caption,gold if aiming_at_lamp and not open_box else PAPER)
	if hit_mark > 0.0:
		for x in [-1,1]:
			for y in [-1,1]:
				draw_line(center+Vector2(x*6,y*6),center+Vector2(x*10,y*10),HONEY,2)

func set_letter_in_box(frame: int) -> void:
	letter_in_box = frame
	queue_redraw()

func _show_open_pose() -> bool:
	return previous_pose_open if turn_left > WRIST_TURN_SECONDS * 0.5 else open_box

func _draw_box(canvas: Vector2) -> void:
	var scale_px := 3.0 if canvas.x >= 900 else 2.0 if canvas.x >= 540 else 1.0
	var show_open := _show_open_pose()
	var texture: Texture2D = BOX_OPEN if show_open else BOX_READY
	var extent := texture.get_size() * scale_px
	var step_offset := Vector2(sin(walk_phase), absf(cos(walk_phase))) * minf(1.8, walk_speed * 0.45)
	var position_px := canvas - extent + step_offset + Vector2(2.0 + 6.0 * sway, recoil * 10.0 + sway * 5.0)
	position_px.y += roundf(sin(PI * turn_left / WRIST_TURN_SECONDS) * 6.0) * scale_px
	draw_set_transform((position_px * unit).round(), 0.0, Vector2.ONE * unit * scale_px)
	draw_texture(texture, Vector2.ZERO)
	if show_open:
		if letter_in_box >= 0:
			# The folded note rests under the inner lip, clear of all four stone cells.
			var note := Color("#e3be98") if letter_in_box == 1 else Color("#f5dfaf")
			draw_colored_polygon(PackedVector2Array([Vector2(28,40),Vector2(46,39),Vector2(46,44),Vector2(28,46)]),Color("#765752"))
			draw_colored_polygon(PackedVector2Array([Vector2(29,40),Vector2(45,39),Vector2(45,43),Vector2(29,45)]),note)
			draw_line(Vector2(31,41),Vector2(37,43),Color("#b78c73"),1)
			draw_line(Vector2(37,43),Vector2(43,40),Color("#b78c73"),1)
			if letter_in_box != 0:
				draw_rect(Rect2(36,41,3,2),Color("#a6524e") if letter_in_box == 1 else Color("#55847b"))
		for i in mini(4, stones.size()):
			var anchor: Vector2 = STONE_ANCHORS[i]
			draw_rect(Rect2(anchor+Vector2(0,1),Vector2(7,4)), Color("#828a95"))
			draw_rect(Rect2(anchor+Vector2(1,0),Vector2(5,3)), Color("#d5d9cf"))
			draw_rect(Rect2(anchor+Vector2(2,-1),Vector2(3,2)), PAPER)
			if stones[i]:
				draw_line(anchor+Vector2(1,3),anchor+Vector2(5,0),HONEY,1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)

func _refresh_review() -> void:
	# A pending model reply can arrive after a scene change, before the old HUD is freed.
	if not is_inside_tree() or showing_finale: return
	if mode not in ["failed","credits"]: return
	var state = get_node("/root/RunState")
	var text: String = state.share_bill
	body_copy.text = text.substr(text.find("\n")+1)
	if not state.review_status.is_empty(): body_copy.text += "\n" + state.review_status
	_layout()
