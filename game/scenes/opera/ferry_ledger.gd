extends Control
## The same ledger is on the landing and on the troupe boat before the first play.
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const FRAME := preload("res://art/teahouse/hud/lacquer_panel.png")
const BADGES := preload("res://art/teahouse/hud/ledger_badges.png")
const STONES := preload("res://art/teahouse/hud/status_icons.png")
const GOLD := Color("#f4cf91")
const PAPER := Color("#ffebca")
const JADE := Color("#b6d8c9")
const DARK := Color("#394351")
const TRAINING_NOTE := "新成就每项 +1 喝彩　·　亮石开局入匣，盘缠登船到账"
const TALENTS := [&"coins", &"stones"]
const JOURNAL := preload("res://scenes/opera/ferry_journal.gd")
const Achievements := preload("res://scenes/campaign/troupe_achievements.gd")

@onready var host = get_parent().get_parent()
@onready var state = get_node("/root/RunState")
var panel := PanelContainer.new()
var scroll := ScrollContainer.new()
var lines := VBoxContainer.new()
var balance := Label.new()
var receipt := Label.new()
var training_note := Label.new()
var upgrades: Array[Button] = []
var ranks: Array[Label] = []
var leave: Button
var return_title: Button
var settling := false
var journal
var journal_tab: Button
var achievement_tab: Button
var achievement_entries := VBoxContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#182332d9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(panel)
	var frame := StyleBoxTexture.new()
	frame.texture = FRAME
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		frame.set_texture_margin(side,23)
		frame.set_content_margin(side,20)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	panel.add_theme_stylebox_override("panel",frame)
	panel.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(lines)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation",7)
	var header := Control.new()
	header.custom_minimum_size.y = 38
	lines.add_child(header)
	var nameplate := _label("渡口戏簿",GOLD,32)
	header.add_child(nameplate)
	nameplate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal_tab = _button("见闻 [J]")
	header.add_child(journal_tab)
	journal_tab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	journal_tab.offset_right = 86
	journal_tab.offset_top = -15
	journal_tab.offset_bottom = 15
	journal_tab.pressed.connect(_show_journal)
	_style_label(balance,GOLD)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(balance)
	balance.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	balance.offset_left = -104
	_style_label(receipt,PAPER)
	lines.add_child(receipt)
	achievement_tab = _button("")
	achievement_tab.toggle_mode = true
	achievement_tab.toggled.connect(func(open: bool): achievement_entries.visible = open)
	lines.add_child(achievement_tab)
	lines.add_child(achievement_entries)
	achievement_entries.hide()
	for id in Achievements.TITLES:
		var entry := _label("",PAPER)
		entry.name = String(id)
		entry.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		achievement_entries.add_child(entry)
	lines.add_child(HSeparator.new())
	lines.add_child(_label("常备行头",GOLD))
	for i in TALENTS.size():
		var row := HBoxContainer.new()
		lines.add_child(row)
		var badge := _icon(BADGES, Rect2(0, 0, 24, 16)) if i == 0 else _icon(STONES, Rect2(96, 0, 16, 16))
		row.add_child(badge)
		var label := _label("",PAPER)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		ranks.append(label)
		var button := _button("")
		upgrades.append(button)
		button.pressed.connect(_buy.bind(TALENTS[i]))
		row.add_child(button)
	_style_label(training_note,JADE)
	training_note.text = TRAINING_NOTE
	lines.add_child(training_note)
	lines.add_child(HSeparator.new())
	leave = _button("合上戏簿　[Q / Esc]")
	leave.pressed.connect(close_book)
	lines.add_child(leave)
	return_title = _button("返回标题")
	return_title.pressed.connect(state.return_to_title)
	lines.add_child(return_title)
	journal=JOURNAL.new()
	add_child(journal)
	journal.setup(self,_show_provisions)
	resized.connect(_fit)
	_fit()
	hide()

func _style_label(label: Label, color: Color, pixels := 16) -> void:
	label.add_theme_font_override("font", FACE)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(words: String, color: Color, pixels := 16) -> Label:
	var label := Label.new()
	_style_label(label,color,pixels)
	label.text = words
	return label

func _icon(sheet: Texture2D, region: Rect2) -> TextureRect:
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = region
	var icon := TextureRect.new()
	icon.texture = tile
	icon.custom_minimum_size = Vector2(24, 16)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_override("font",FACE)
	button.add_theme_font_size_override("font_size",16)
	button.custom_minimum_size = Vector2(0,34)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for item in ["normal","hover","focus","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = DARK if item in ["normal","disabled"] else Color("#506c70")
		style.set_border_width_all(1)
		style.border_color = Color("#607879") if item in ["normal","disabled"] else GOLD
		style.content_margin_left = 8
		style.content_margin_right = 8
		if item == "focus": style.draw_center=false
		button.add_theme_stylebox_override(item,style)
	button.add_theme_color_override("font_color",PAPER)
	button.add_theme_color_override("font_disabled_color",Color("#a5b7b3"))
	return button

func _fit() -> void:
	var unit := maxf(1.0,floorf(size.y/700.0))
	var canvas := size/unit
	var short := canvas.y < 440
	lines.add_theme_constant_override("separation",3 if short else 7)
	for btn in upgrades + [leave,return_title]:
		if is_instance_valid(btn): btn.custom_minimum_size.y = 28 if short else 34
	panel.scale = Vector2.ONE * unit
	panel.size = Vector2(minf(594,canvas.x-16),minf(388,canvas.y-16))
	panel.position = ((canvas-panel.size)*0.5).round()*unit

func _on_boat() -> bool:
	return "chapter" in host

func _available() -> bool:
	return host.mode == "playing" and (host.chapter == &"shop" if _on_boat() else host.room == &"ferry")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if visible and (key==KEY_J or (key==KEY_ESCAPE and journal.visible)):
			get_viewport().set_input_as_handled()
			if journal.visible:_show_provisions()
			else:_show_journal()
		elif visible and key in [KEY_ESCAPE,KEY_Q]:
			get_viewport().set_input_as_handled()
			close_book()
		elif not visible and key == KEY_Q and _available():
			get_viewport().set_input_as_handled()
			open_book()

func open_book() -> void:
	if visible or not _available(): return
	host._set_mode("ledger")
	host.hud.hide()
	settling = state.pending_ledger
	return_title.visible = settling
	training_note.text = TRAINING_NOTE
	_refresh()
	journal.hide()
	panel.show()
	show()
	_fit()
	scroll.scroll_vertical = 0
	if leave.disabled:
		for button in upgrades:
			if not button.disabled:
				button.grab_focus()
				break
	else: leave.grab_focus()

func close_book() -> void:
	if not visible or leave.disabled: return
	if settling and not state.read_ledger_receipt():
		training_note.text = "加点暂未保存，请重试"
		return
	hide()
	host.hud.show()
	host._set_mode("playing")

func _show_journal() -> void:
	panel.hide()
	journal.present()

func _show_provisions() -> void:
	journal.hide()
	panel.show()
	journal_tab.grab_focus()

func _refresh() -> void:
	achievement_tab.text = "补台成就　%d / %d" % [state.achievement_ids().size(),Achievements.TITLES.size()]
	for id in Achievements.TITLES:
		var earned: bool = state.has_achievement(id)
		var entry: Label = achievement_entries.get_node(String(id))
		entry.text = "%s · %s　%s" % ["已获" if earned else "未获",Achievements.TITLES[id],Achievements.CONDITIONS[id]]
		entry.add_theme_color_override("font_color",GOLD if earned else JADE)
	balance.text = "喝彩  %d" % state.applause
	balance.custom_minimum_size.x = FACE.get_string_size(balance.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 2
	receipt.text = "上趟　"+state.last_settlement if not state.last_settlement.is_empty() else "喝彩　登台 +1　·　每折 +1　·　全本 +2"
	for i in TALENTS.size():
		var rank: int = state.coin_training if i == 0 else state.stone_training
		var full: bool = rank >= state.TRAINING_COST.size()
		var amount := 3+rank if i == 0 else rank
		var unit := " 枚" if i == 0 else " 颗"
		var step_text := str(amount)+unit if full else "%d → %d%s" % [amount,amount+1,unit]
		var title := "盘缠　戏钱 " if i == 0 else "磨石　亮纹石 +"
		var price: int = 0 if full else state.TRAINING_COST[rank]
		if settling:
			ranks[i].text = title+step_text
		else:
			var cost := "已满" if full else "下阶 %d 喝彩" % price
			ranks[i].text = "%s%d%s　·　%d/2　·　%s" % [title, amount, unit, rank, cost]
		upgrades[i].visible = settling
		upgrades[i].text = "已满　2/2" if full else "%d 喝彩　升至 %d/2" % [price,rank+1]
		upgrades[i].disabled = full or state.applause < price
	leave.disabled = settling and state.pending_ledger and state.can_train_any()
	leave.text = "回渡口" if settling else "合上戏簿　[Q / Esc]"
	if settling and state.pending_ledger:
		if leave.disabled:
			training_note.text = "选一项加点，余下喝彩可留用"
		elif state.coin_training == 2 and state.stone_training == 2:
			training_note.text = "常备行头已满，喝彩已记下"
		else:
			training_note.text = "喝彩已攒下，本次还不够加点"

func _buy(id: StringName) -> void:
	if not visible or not settling: return
	var ok: bool = state.train(id)
	_refresh()
	training_note.text = "已记入下趟行头" if ok else "暂未记下，请再试一次"
	if settling and ok: leave.grab_focus()

func put_sign(world: Node3D, at: Vector3) -> void:
	world._box(at+Vector3.UP*0.53,Vector3(0.15,1.06,0.15),"#907875","timber")
	world._box(at+Vector3.UP*1.22,Vector3(1.78,0.72,0.18),"#c8aa7e")
	world._box(at+Vector3(0,1.22,0.10),Vector3(1.65,0.58,0.06),"#536f73")
	var letters := Label3D.new()
	letters.font = FACE
	letters.font_size = 16
	letters.pixel_size = 0.020
	letters.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	letters.outline_size = 0
	letters.modulate = GOLD
	letters.text = "渡口戏簿"
	letters.position = at+Vector3(0,1.22,0.15)
	world.add_child(letters)
