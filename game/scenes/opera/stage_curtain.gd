extends CanvasLayer
## This layer survives the trip from the market scene to the touring scene.
## Progress counts completed preparation tasks, including procedural scene construction.
signal continue_requested

const Bill := preload("res://scenes/opera/opera_bill.gd")
const FontFace := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Frame := preload("res://art/teahouse/hud/lacquer_panel.png")
const Ticket := preload("res://scenes/title/ticket_style.gd")
const SKY := preload("res://art/river_pavilion/twilight_sky.png")
const HILLS := preload("res://art/river_pavilion/distant_hills.png")
const RIVER := preload("res://art/river_pavilion/river.png")
const SETS := {
	&"shop":preload("res://art/river_pavilion/awning_boat.png"),
	&"homecoming":preload("res://art/campaign/sets/canal_bridge.png"),
	&"liang_zhu":preload("res://art/opera/liang_zhu/farewell_pavilion.png"),
	&"white_snake":preload("res://art/opera/white_snake/monastery_bluff.png"),
	&"mulan":preload("res://art/opera/mulan/home_gate.png"),
}
const HEADINGS := {&"shop":"河口戏船", &"homecoming":"河口收锣"}
const NOTES := {
	&"shop":["阿禾把课文里的问号带上了船。鼓师递来三张戏票，让他挑一折先听。","河边看棚的灯谱与过河路线，可由 AI 根据你在灯市的表现编排。","船头按 E 选戏，按 Q 翻戏簿。听到哪儿，你的心也跟着动了？"],
	&"liang_zhu":["英台问：「你再送我一程，好么？」听听这句「再送」，她舍得分开吗？","重逢时，AI 可照角色亲眼见过的送信经历接话。","《十八相送》里，英台借景说心事。走到双灯下，跟她一问一答。"],
	&"white_snake":["金山的水旗翻起来了！哪一下让你揪心？等浪退了，再松一口气。","小青和许仙走不同的雾路。AI 可照各自的见闻接话。","京剧里，水旗一翻就是浪。先看哪边起浪，再让开。"],
	&"mulan":["军报催得急，木兰脚下也急。回到家，喊一声「爹」，声音会怎么变？","护送传令兵或打落号旗，角色各记各的见闻。重逢时 AI 可据此接话。","纸骑冲来先让开。记住赶路的鼓点，再听家里的木梭。"],
	&"homecoming":["书签、油纸伞、木梭都回来了。等回教室，你最想把哪一声读给同学听？","人物只讲目击或听过的事。AI 可用这些记忆组织对白。","先听三件信物，再按 E 或左键接第四声。"],
}
const TASKS := ["正在核对戏单", "戏单已核对", "场景已搭好", "舞台已就绪"]
var completed_steps := 0
var ready_to_continue := false
var destination: StringName
var paper := PanelContainer.new()
var rows := VBoxContainer.new()
var artwork := Control.new()
var title := Label.new()
var story := Label.new()
var ai := Label.new()
var tip := Label.new()
var progress := ProgressBar.new()
var status := Label.new()
var button := Button.new()

static func cover(tree: SceneTree, id: StringName, bill) -> CanvasLayer:
	var curtain = tree.root.get_node_or_null("OperaStageCurtain")
	if curtain == null:
		curtain = new()
		curtain.name = "OperaStageCurtain"
		tree.root.add_child(curtain)
	curtain.call_deferred("_move_to_front")
	curtain.present(id,bill)
	return curtain

func _move_to_front() -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		get_parent().move_child(self,-1)

static func board(tree: SceneTree, state) -> void:
	var bill = state.bill
	var dest: StringName = &"shop"
	if bill and bill.engaged:
		dest = bill.order[bill.done]
	elif bill and bill.done == Bill.PLAYS.size():
		dest = &"homecoming"
	var curtain = cover(tree,dest,bill)
	await tree.process_frame
	await tree.process_frame
	if tree.change_scene_to_file(state.TOUR) != OK:
		curtain.dismiss()
		push_error("戏船场景载入失败")

func _ready() -> void:
	layer = 30
	var shade := ColorRect.new()
	shade.color = Color("#172b38")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	shade.add_child(paper)
	var edge := StyleBoxTexture.new()
	edge.texture = Frame
	for side in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		edge.set_texture_margin(side,22)
		edge.set_content_margin(side,17 if side in [SIDE_LEFT,SIDE_RIGHT] else 12)
	paper.add_theme_stylebox_override("panel",edge)
	paper.add_child(rows)
	_label(title,Color("#f4d399"),32)
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	artwork.draw.connect(_paint_set)
	rows.add_child(artwork)
	_label(story,Color("#ffedcf"))
	_label(ai,Color("#a7d8c6"))
	_label(tip,Color("#edd49b"))
	progress.max_value = TASKS.size()-1
	progress.show_percentage = false
	progress.custom_minimum_size.y = 8
	for pair in [["background","#375563"],["fill","#e6bd79"]]:
		var bar_style := StyleBoxFlat.new()
		bar_style.bg_color = Color(pair[1])
		progress.add_theme_stylebox_override(pair[0],bar_style)
	rows.add_child(progress)
	_label(status,Color("#a9c6c2"))
	Ticket.apply(button)
	button.add_theme_font_override("font",FontFace)
	button.add_theme_font_size_override("font_size",16)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_continue)
	rows.add_child(button)
	shade.resized.connect(_fit)
	paper.minimum_size_changed.connect(_fit.call_deferred)

func _label(label: Label, tint: Color, px := 16) -> void:
	label.add_theme_font_override("font",FontFace)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(label)

func present(id: StringName,bill) -> void:
	destination = id
	artwork.queue_redraw()
	title.text = "%s · %s" % [Bill.GENRES[id],Bill.TITLES[id]] if Bill.PLAYS.has(id) else str(HEADINGS[id])
	if Bill.PLAYS.has(id) and bill:
		title.text = "第%s折 · " % ["一","二","三"][bill.done] + title.text
	story.text = NOTES[id][0]
	ai.text = NOTES[id][1]
	tip.text = NOTES[id][2]
	ready_to_continue = false
	button.disabled = true
	button.hide()
	checkpoint(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_fit()

func _paint_set() -> void:
	if not SETS.has(destination): return
	var extent := artwork.size
	var horizon := roundf(extent.y*0.70)
	artwork.draw_texture_rect_region(SKY,Rect2(0,0,extent.x,horizon),Rect2(0,9,384,108))
	artwork.draw_texture_rect(HILLS,Rect2(0,horizon-extent.y*0.29,extent.x,extent.y*0.29),false)
	var foreground := Rect2(0,horizon,extent.x,extent.y-horizon)
	if destination in [&"liang_zhu",&"mulan"]:
		artwork.draw_rect(foreground,Color("#a8bb91"))
		artwork.draw_colored_polygon(PackedVector2Array([Vector2(extent.x*0.54,horizon),Vector2(extent.x*0.56,horizon),Vector2(extent.x*0.67,extent.y),Vector2(extent.x*0.48,extent.y)]),Color("#dcc6a4"))
	else:
		artwork.draw_texture_rect(RIVER,foreground,false)
	var prop: Texture2D = SETS[destination]
	var height := roundf(extent.y*(0.52 if destination==&"shop" else 0.83))
	var painted := (prop.get_size()*height/prop.get_height()).round()
	var bank := Vector2(extent.x*0.58,horizon+extent.y*0.11)
	artwork.draw_texture_rect(prop,Rect2((bank-Vector2(painted.x*0.5,painted.y)).round(),painted),false)

func checkpoint(finished: int) -> void:
	completed_steps = finished
	progress.value = finished
	status.text = "%s　%d / %d" % [TASKS[finished],finished,TASKS.size()-1]

func finish(action: String, ship_story := "") -> void:
	checkpoint(TASKS.size()-1)
	if not ship_story.is_empty():
		story.text = ship_story.replace("\n","　")
	ready_to_continue = true
	button.text = action + "　[Enter]"
	button.disabled = false
	button.show()
	button.grab_focus()
	_fit()

func _fit() -> void:
	if not is_node_ready(): return
	var view := get_viewport().get_visible_rect().size
	var width := clampf(view.x-22,380,610)
	rows.add_theme_constant_override("separation",4 if view.y<430 else 7)
	artwork.custom_minimum_size.y = 58 if view.y<430 else 108
	paper.size = Vector2(width,0)
	paper.size.y = paper.get_combined_minimum_size().y
	var fit := minf(2.0,floorf(view.y / 530.0))
	if fit < 1: fit = 1.0
	fit = minf(fit,minf((view.x-12)/paper.size.x,(view.y-12)/paper.size.y))
	paper.scale = Vector2.ONE * fit
	paper.position = ((view-paper.size*fit)*0.5).round()

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton): return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		_continue()

func _continue() -> void:
	if ready_to_continue: continue_requested.emit()

func dismiss() -> void:
	ready_to_continue = false
	hide()
	name = "RetiredStageCurtain"
	queue_free()
