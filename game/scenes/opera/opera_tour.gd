extends Node3D
const ReadingPerformance := preload("res://scenes/teahouse/opening_performance.gd")
const CastName := preload("res://scenes/teahouse/cast_name.gd")
## One troupe, one bill. Only the landing between plays commits purchases and cleared acts.
const Bill := preload("res://scenes/opera/opera_bill.gd")
const Divine := preload("res://scenes/opera/divine_blessings.gd")
const Tale := preload("res://scenes/opera/troupe_story.gd")
const Hub := preload("res://scenes/campaign/room_world.gd")
const Curtain := preload("res://scenes/opera/stage_curtain.gd")
const PLAYS := {&"liang_zhu":"res://scenes/opera/liang_zhu.gd", &"white_snake":"res://scenes/opera/white_snake.gd", &"mulan":"res://scenes/opera/mulan.gd"}
const END_AT := Vector3(0,0,-2.8)
@onready var state = get_node("/root/RunState")
@onready var player = $Player
@onready var hud = $Interface/Hud
@onready var choice_panel = $Interface/PlayChoice
@onready var illustrated_bill = $Interface/IllustratedBill
@onready var clock = $BeatClock
@onready var sound = $TeaSound
@onready var dialogue = $DialoguePort
var bill: Bill
var world: Node3D
var drummer: Node3D
var supply: Sprite3D
var chapter: StringName
var mode := "travel"
var cleared := true
var objective := ""
var menu: StringName
var options := PackedStringArray()
var choices: Array[StringName] = []
var hurt_in_act := false
var prior_witnesses := {}
var greeted := {}
var active_patron: StringName
const BEAT_WINDOWS := [0.18, 0.145, 0.115]
const OPENING_ART := {
	&"liang_zhu": [&"pavilion", &"classmates"],
	&"white_snake": [&"lake_cast", &"white_snake"],
	&"mulan": [&"loom", &"warrior"],
}
var story_speaker: StringName
var saved_dialogue_view := Vector2.ZERO
var framing_speaker := false
var speaking_plate: Label3D
var last_intent := ""
var latest_choice := ""
var spoken_line := ""
var stamp_index := -1
var offered_stamp := ""
var stamp_return := {}
const FAREWELLS := {&"zhu":"梁兄送我十八里，我数的却是回头看他的次数",
	&"bai":"借伞是他的好意，还伞是我的心意，两件都替我记着",
	&"mulan":"烦你捎句话，我爹听见木梭声，就知道我惦记着家"}
var receipt := ""
var receipt_time := 0.0
var ending_beat := -1
var echo_lamps: Array[Sprite3D] = []
var curtain

func _ready() -> void:
	if not state.bill:
		state.board_tour()
	bill = state.bill
	player.beat_clock = clock
	player.health_changed.connect(_sync_hud)
	player.weapon_changed.connect(_sync_hud)
	player.feedback.connect(_feedback)
	player.died.connect(_died)
	clock.beat.connect(_beat)
	hud.advance_requested.connect(advance)
	hud.reply_chosen.connect(choose_reply)
	choice_panel.chosen.connect(choose_reply)
	illustrated_bill.close_requested.connect(func(): _set_mode("playing"))
	dialogue.line_ready.connect(_received_line)
	dialogue.source_changed.connect(hud.bubble.set_source)
	mode = "loading"
	player.set_active(false)
	if bill.engaged:
		_change_stage.call_deferred(bill.order[bill.done])
	elif bill.done == Bill.PLAYS.size():
		_change_stage.call_deferred(&"homecoming")
	else:
		_change_stage.call_deferred(&"shop")

func _change_stage(id: StringName) -> void:
	mode = "loading"
	player.set_active(false)
	clock.running = false
	if is_instance_valid(world) and world.has_method("set_active"):
		world.set_active(false)
	choice_panel.hide()
	illustrated_bill.hide()
	curtain = Curtain.cover(get_tree(),id,bill)
	curtain.continue_requested.connect(advance)
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_inside_tree(): return
	_reset_stage(id)
	curtain.checkpoint(1)
	await tree.process_frame
	if not is_inside_tree(): return
	if id == &"shop":
		_build_shop()
	elif id == &"homecoming":
		_build_finale()
	else:
		_build_play()
		world.set_active(false)
	curtain.checkpoint(2)
	await tree.process_frame
	if not is_inside_tree(): return
	hud.get_node("Minimap").setup(world,player,chapter)
	if id == &"shop":
		_present_shop()
	elif id == &"homecoming":
		_set_mode("curtain_ready")
	else:
		_present_play()
	var action := str(hud.mode_action)
	if action.is_empty():
		action = "上岸收锣" if id == &"homecoming" else "到船头去"
	var ship_story := str(hud.mode_body) if id == &"shop" else ""
	curtain.finish(action,ship_story)

func _exit_tree() -> void:
	if is_instance_valid(curtain):
		curtain.dismiss()

func _reset_stage(id: StringName) -> void:
	dialogue.cancel()
	mode = "loading"
	menu = &""
	stamp_return.clear()
	chapter = id
	hud.set_letter_in_box(-1)
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	drummer = null
	receipt = ""
	receipt_time = 0.0
	objective = ""
	clock.running = false
	clock.elapsed = 0.0
	clock.index = 0
	sound.begin_room()
	sound.score({&"liang_zhu":&"duet",&"white_snake":&"lake",&"mulan":&"loom"}.get(id,&"river"))
	player.reset_loadout()
	player.hp = bill.hp
	player.rounds.assign(bill.rounds)
	player.relic = bill.relic
	player.keepsake = bill.charm
	player.last_gong = state.unlocked
	player.charm_ready = true
	player.global_position = Vector3(0,0.02,5)
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.reset_beat_sequence()
	player.in_combat = PLAYS.has(chapter)
	cleared = not player.in_combat
	hud.set_adversary("",0,0)
	hud.set_exploring(false)
	_sync_hud()

func _build_shop() -> void:
	world = load("res://scenes/opera/troupe_shop.gd").new()
	add_child(world)
	world.counter.connect(_counter)
	world.setup(bill)

func _present_shop() -> void:
	if bill.done == 0 and bill.sold.is_empty():
		var line := "“我刚才缩了脚。可明天光念个‘浪’字，小满会怕吗？”\n鼓师递来三张票：“跟戏里的人走一趟。听听他们什么时候急，什么时候舍不得走。”"
		if not bill.played_market:
			line = "阿禾问：“老师让我把戏读给同桌听。我能跟你们学吗？”\n鼓师递来三张票：“挑一折吧。听听他们什么时候急，什么时候舍不得走。”"
		if not state.remembered_play().is_empty():
			line = "鼓师认出了来人：“阿禾，上回你讲的，我还记得”\n" + state.remembered_play()
		_set_mode("bill_intro","河口夜市 · 戏船离岸",line,"去船头排戏")
		hud.set_card_details("盘缠　%d 枚戏钱" % bill.coins, "行头铺 · Q 翻戏簿", [&"boat", &"liang_zhu", &"white_snake", &"mulan"])
	elif bill.reported < bill.done:
		var id := bill.order[bill.done-1]
		var heard: String = bill.decisions.get(String(id),Bill.TOKENS[id])
		var line := "鼓师给信物腾出一格：“要是小满也在船上，你会把刚才哪一句读给她听？”" if bill.done == 1 else "姑娘给最后一件信物留了空：“再听一折。回来你领锣，我们听你的。”"
		_set_mode("interlude","归船 · "+("第一盏灯" if bill.done==1 else "第二盏灯"),line,"把这一折讲给他们听")
		hud.set_card_details(heard,"船头排下一折",[id,&"boat"])
	else:
		_set_mode("curtain_ready")

func _build_play() -> void:
	player.begin_blessings(bill.blessings)
	world = load(PLAYS[chapter]).new()
	add_child(world)
	world.cue.connect(_cue)
	world.vitality_changed.connect(hud.set_adversary)
	world.story.connect(_story)
	world.cleared.connect(_play_cleared)
	hurt_in_act = false
	prior_witnesses = state.actor_memories.duplicate()
	greeted.clear()
	clock.timing_window = bill.beat_window(BEAT_WINDOWS[bill.done])
	world.set_difficulty(bill.stage_grade())
	world.start(player, bill.seed_value + 191 * Bill.PLAYS.find(chapter))
	if chapter == &"liang_zhu": world.letters.letter_stowed.connect(hud.set_letter_in_box)

func _present_play() -> void:
	var action := "揭幕" if bill.blessing_offers().is_empty() else "请诸神赐福"
	_set_mode("bill_intro","%s · 候场" % Bill.TITLES[chapter], "", action)
	var opening := {&"liang_zhu":"万松书院 · 找英台辞行", &"white_snake":"雨中船埠 · 找许仙借伞", &"mulan":"花家门前 · 找木兰接军帖"}
	hud.set_card_details("%s　·　%s" % [Bill.GENRES[chapter], Bill.DIFFICULTIES[bill.difficulty]], opening[chapter], OPENING_ART[chapter])

func _build_finale() -> void:
	world = Hub.new()
	add_child(world)
	world.configure(&"ferry", bill.seed_value)
	world.set_exits_open(true)
	drummer = preload("res://scenes/campaign/drummer.tscn").instantiate()
	world.add_child(drummer)
	drummer.position = END_AT + Vector3(-0.95,0,0)
	drummer.get_node("Question").hide()
	var girl = preload("res://scenes/teahouse/ribbon_girl.tscn").instantiate()
	world.add_child(girl)
	girl.position = END_AT + Vector3(1.22,0,0.32)
	girl.set_marker_state(false,false)
	world._sprite("res://art/campaign/finale/gong_rack.png", END_AT + Vector3(0,1.32,-0.82),0.04)
	world._obstacle(END_AT+Vector3(0,0.90,-0.82),Vector3(2.38,1.80,0.32))
	var gong: Sprite3D = world._sprite("res://art/campaign/road/side_gong.png", END_AT + Vector3(0,1.55,-0.77),0.036)
	gong.hframes = 2
	echo_lamps.clear()
	for i in Bill.PLAYS.size():
		var light := world._sprite("res://art/river_pavilion/paper_lantern_small.png",END_AT+Vector3((i-1)*1.65,3.05,-1.0),0.032) as Sprite3D
		light.modulate = Color("#747289")
		echo_lamps.append(light)
	ending_beat = 0 if bill.conductor != &"" else -1
	objective = "再听三声，等末拍" if ending_beat == 0 else "找鼓师与提灯姑娘　·　E 讲完最后一折"

func _set_mode(value: String, title := "", body := "", action := "") -> void:
	illustrated_bill.hide()
	choice_panel.hide()
	if value!="dialogue" and framing_speaker:
		player.rotation.y=saved_dialogue_view.x
		player.camera.rotation.x=saved_dialogue_view.y
		framing_speaker=false
		speaking_plate=null
	mode = value
	var playing := mode == "playing"
	var fighting := PLAYS.has(chapter)
	var singing := chapter == &"homecoming" and ending_beat >= 0
	player.set_active(playing and not singing)
	if fighting:
		world.set_active(playing)
	clock.running = playing and (fighting or (singing and ending_beat < 3))
	var quiet := value == "tour_map" or value == "paused"
	sound.set_context("paused" if quiet else value, fighting)
	hud.set_mode("route_map" if value == "tour_map" else value,title,body,action)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE
	if playing:
		_cue(objective)

func _sync_hud() -> void:
	hud.set_equipment(bill.relic,bill.charm)
	hud.set_player_state(player.hp,player.rounds,player.box_open)
	var place := "戏船行头铺" if chapter == &"shop" else "河口收锣"
	if PLAYS.has(chapter):
		place = "第%s折 · %s" % [["一","二","三"][bill.done],Bill.TITLES[chapter]]
	var kit := PackedStringArray(["戏钱 %d" % bill.coins])
	for id: StringName in [bill.relic,bill.charm]:
		if Bill.CLASPS.has(id):
			kit.append(Bill.CLASPS[id])
	hud.set_place(place," / ".join(kit))

func is_exploring() -> bool:
	return false

func move_intent(dir: Vector2) -> void:
	if mode == "playing":
		player.set_move(dir)

func look_intent(delta: Vector2) -> void:
	if mode == "playing":
		player.look_by(delta)

func perform_action(action: StringName) -> void:
	if action == &"route_map" and mode in ["playing","tour_map"]:
		if mode == "tour_map":
			_set_mode("playing")
		else:
			_show_bill()
		return
	if action == &"pause_game":
		match mode:
			"playing": _set_mode("paused","歇一会儿","","继续")
			"paused","tour_map": _set_mode("playing")
			"dialogue": _leave_menu()
		return
	if mode != "playing":
		if action == &"ui_accept" or (action == &"interact" and mode == "dialogue"):
			advance()
		return
	match action:
		&"interact":
			if chapter == &"homecoming":
				if ending_beat < 0 and player.position.distance_to(END_AT) < 2.5:
					state.recount_act()
					_offer_finale()
				elif ending_beat >= 3: _finish_song()
			else:
				world.interact(player.global_position)
		&"primary":
			if chapter == &"homecoming" and ending_beat >= 3: _finish_song()
			elif PLAYS.has(chapter): player.primary()
		&"toggle_box":
			if PLAYS.has(chapter): player.toggle_box()
		&"dodge": player.dodge()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and mode == "playing":
		perform_action(&"pause_game")

func _show_bill() -> void:
	_set_mode("tour_map")
	illustrated_bill.present(bill)

func _counter(id: StringName) -> void:
	if chapter != &"shop" or mode != "playing":
		return
	if id == &"listeners":
		var line: String = state.remembered_play()
		_story(&"old_drummer","heard_on_boat","你上回亲口讲给我的，我还记得\n"+line if not line.is_empty() else "你这木匣正好四格。前三格装书签、纸伞、木梭，一折留个记号\n最后一格空着，等大家过了桥，你来接末锣")
	elif id == &"sticks" and not bill.blessings.is_empty():
		active_patron = bill.blessings.back()
		_story(active_patron,"patron_chat",Tale.patron_line(active_patron,state.patron_uses.get(String(active_patron),0),state.patron_visits.get(String(active_patron),0)))
	elif id == &"board":
		choices.assign(bill.offers())
		options.clear()
		for play in choices:
			options.append(str(Bill.GENRES[play]) + " · " + str(Bill.TITLES[play]))
		menu = &"book"
		var invitation := "两张戏票翻开了，你想先听哪一出？" if choices.size()==2 else "最后一出已候场，准备好了就揭幕"
		_menu(invitation)
	elif id == &"chest" and not bill.sold.has(id) and bill.coins >= Bill.PRICES[id]:
		choices.assign(bill.prizes())
		options.clear()
		for item in choices:
			options.append(Bill.CLASPS[item])
		menu = id
		_menu("三枚戏钱，可从箱里挑走一件行头")
	else:
		_purchase(id)

func _purchase(id: StringName, prize: StringName = &"") -> void:
	var before := bill.coins
	receipt = bill.buy(id,prize)
	receipt_time = 2.8
	if bill.coins != before:
		state.save_bill()
		sound.play_feedback("bright")
		world.refresh(bill)
		player.hp = bill.hp
		player.rounds.assign(bill.rounds)
		_sync_hud()
	_set_mode("playing")
	_cue(receipt)

func _menu(line: String) -> void:
	_set_mode("dialogue","",line)
	if menu != &"story":
		hud.bubble.dismiss()
		var title: String = {&"book":"船头排戏", &"chest":"行头宝箱", &"blessing":"诸神赐福"}[menu]
		var note: String = {&"book":"", &"chest":"3 枚戏钱 · 取一件", &"blessing":"每折触发一次"}[menu]
		choice_panel.present(title,note,options,choices,menu != &"blessing")
		return
	_place_story_bubble()
	hud.set_npc_choices(options)

func _story(speaker: StringName, intent: String, line: String, shown_stamp := "") -> void:
	var recall := str(prior_witnesses.get(String(speaker),""))
	if PLAYS.has(chapter): state.remember_meeting(speaker,intent)
	var remembers := PLAYS.has(chapter) and not greeted.has(speaker) and not recall.is_empty()
	if remembers:
		line = Tale.greeting_from_memory(speaker,recall) + "\n" + line.get_slice("\n",0)
	greeted[speaker] = true
	menu = &"story"
	story_speaker = speaker
	last_intent = intent
	spoken_line = line
	options = PackedStringArray(["听下一拍"])
	if intent == "show_stamp": options = PackedStringArray(["回到刚才的话"])
	if intent == "leave_academy": options.append("你说的鸳鸯，是指谁？")
	if intent == "final_gong": options = PackedStringArray(["听三声，准备收锣","他们还记着什么？"])
	elif intent == "patron_chat": options = PackedStringArray(["我把这句记下了","这招怎么用？"])
	if not bill.messages.has(String(chapter)) and intent in ["pavilion_farewell","stone_reflection","broken_bridge","leave_loom"]:
		options.append("要我给河口捎句话吗？")
	stamp_index = -1
	offered_stamp = ""
	if PLAYS.has(chapter) and intent != "send_word_home":
		offered_stamp = Tale.stamp_for(speaker, state.achievement_ids(), shown_stamp)
		if not offered_stamp.is_empty():
			stamp_index = options.size()
			options.append("出示「%s」" % Tale.Stamps.TITLES[offered_stamp])
	_frame_speaker(speaker)
	_menu(line)
	var memories: Array = []
	if remembers: memories.append({"fact":recall,"witnesses":[String(speaker)]})
	if intent == "final_gong":
		for id in bill.order:
			if bill.decisions.has(String(id)):
				memories.append({"fact":"玩家归船时转述：" + str(bill.decisions[String(id)]),"witnesses":["old_drummer","ribbon_girl"]})
	var facts := {"act":mini(bill.done+1,3), "play":Bill.TITLES.get(chapter,"河口归船"),
		"story_intent":intent, "player_line":latest_choice, "choices":options, "memories":memories,
		"reunion":remembers}
	if remembers or intent in ["heard_on_boat","patron_chat"]:
		var hints := PackedStringArray(["上回"]) if remembers else PackedStringArray()
		for word: String in ["九妹","鸳鸯诗","船灯","妖铃","传令兵","平安信","号旗","伤兵","四响匣","云锦","亮石","风火轮","末石"]:
			if line.contains(word): hints.append(word)
		facts.required_clues = hints
	if intent == "jinshan_water_tide":
		var lesson_clues := PackedStringArray(facts.get("required_clues", []))
		lesson_clues.append_array(PackedStringArray(["水旗","波涛"]))
		facts.required_clues = lesson_clues
	if intent == "explain_ducks":
		facts.required_clues = ["鸳鸯","梁兄"]
	if not shown_stamp.is_empty():
		hud.show_stamp(shown_stamp)
		sound.play_feedback("loaded")
		if is_instance_valid(speaking_plate) and speaking_plate.get_parent() is Sprite3D:
			var actor := speaking_plate.get_parent() as Sprite3D
			var nod := actor.create_tween()
			nod.tween_property(actor,"offset:y",-3.0,0.15)
			nod.tween_property(actor,"offset:y",0.0,0.25)
		facts.story_intent = "玩家出示了戏簿上的" + str(Tale.Stamps.TITLES[shown_stamp]) + "印记，角色现在看见并回应"
		facts.shown_stamp = str(Tale.Stamps.CONDITIONS[shown_stamp])
		facts.required_clues = Tale.STAMP_CLUES[shown_stamp]
	dialogue.request_line(speaker,facts,line)

func _frame_speaker(id: StringName) -> void:
	speaking_plate = CastName.find_actor(get_tree(),id)
	if not is_instance_valid(speaking_plate): return
	var point := speaking_plate.global_position
	if point.distance_to(player.camera.global_position) > 16.0: return
	if not framing_speaker:
		saved_dialogue_view = Vector2(player.rotation.y,player.camera.rotation.x)
		framing_speaker = true
	# Keep the name above the face and leave room beside it for the replies.
	var to_face: Vector3 = point - Vector3.UP*0.44 - player.camera.global_position
	if Vector2(to_face.x,to_face.z).length()>0.02:
		player.rotation.y = atan2(-to_face.x,-to_face.z)
		if hud.size.x < 650.0:
			# On a narrow display the speech and answers fit beside the actor.
			player.rotation.y -= 0.31
		player.camera.rotation.x = clampf(atan2(to_face.y,Vector2(to_face.x,to_face.z).length()),-1.15,1.15)
		player.force_update_transform()
		player.camera.force_update_transform()

func _place_story_bubble() -> void:
	var at: Vector2 = hud.size * Vector2(0.46,0.52)
	if is_instance_valid(speaking_plate) and speaking_plate.is_visible_in_tree() and player.camera.is_position_in_frustum(speaking_plate.global_position):
		at = hud.get_global_transform_with_canvas().affine_inverse() * player.camera.unproject_position(speaking_plate.global_position)
	hud.set_npc_anchor(at,true)


func _received_line(text: String) -> void:
	if mode == "dialogue" and menu == &"story" and text != "…":
		spoken_line = text
		hud.set_mode("dialogue","",text,"")
		hud.set_npc_choices(options)

func choose_reply(index: int) -> void:
	if mode != "dialogue" or index < 0 or index >= options.size():
		return
	if menu == &"book":
		if bill.book(index):
			latest_choice = options[index]
			state.save_bill()
			_change_stage(bill.order[bill.done])
	elif menu == &"chest":
		_purchase(&"chest",choices[index])
	elif menu == &"blessing":
		var id := choices[index]
		if bill.claim_blessing(id):
			state.patron_visits[String(id)] = mini(9999,int(state.patron_visits.get(String(id),0))+1)
			state.save_bill()
			player.begin_blessings(bill.blessings)
			menu = &""
			_set_mode("playing")
			var used := int(state.patron_uses.get(String(id),0)) > 0
			var glyphs := {&"flute":&"flute",&"fire_wheels":&"wheel",&"brocade":&"guard",&"thunder":&"drum"}
			var guest := preload("res://scenes/opera/patron_figure.gd").new()
			world.add_child(guest)
			guest.global_position = player.global_transform * Vector3(-0.72,1.27,-3.1)
			guest.enter_stage(id,player.global_position)
			hud.say_patron(Tale.AGAIN[id] if used else Tale.HELLO[id],glyphs[id])
	elif menu == &"story" and index == stamp_index and not offered_stamp.is_empty():
		var stamp := offered_stamp
		if stamp_return.is_empty():
			stamp_return = {"line":spoken_line, "intent":last_intent, "choice":latest_choice,
				"options":options.slice(0,stamp_index), "source":hud.bubble.source_text}
		latest_choice = options[index]
		_story(story_speaker,"show_stamp",Tale.STAMP_LINES[stamp][story_speaker],stamp)
	elif menu == &"story" and last_intent == "final_gong":
		if index == 1:
			var id := bill.order.back() as StringName
			_story(&"old_drummer","testimony",str(bill.decisions.get(String(id),"三件信物都带回了河口")))
		else:
			bill.conductor = bill.closing_voice()
			state.save_bill()
			ending_beat = 0
			objective = "等三件信物响过，亲手接末拍"
			_leave_menu()
	elif menu == &"story" and last_intent == "testimony":
		_offer_finale()
	elif menu == &"story" and last_intent == "patron_chat" and index == 1:
		_story(active_patron,"patron_lesson",Divine.EFFECTS[active_patron])
	elif menu == &"story" and last_intent == "leave_academy" and index == 1:
		latest_choice = options[index]
		_story(&"zhu","explain_ducks","我唱鸳鸯成双，是想问梁兄，愿不愿同我成一对。")
	elif menu == &"story" and index == 1 and FAREWELLS.has(story_speaker):
		latest_choice = options[index]
		_story(story_speaker,"send_word_home",FAREWELLS[story_speaker])
	else:
		_leave_menu()

func _leave_menu() -> void:
	if menu == &"blessing":
		return
	dialogue.cancel()
	if last_intent == "show_stamp" and menu == &"story" and not stamp_return.is_empty():
		spoken_line = stamp_return.line
		last_intent = stamp_return.intent
		latest_choice = stamp_return.choice
		options = stamp_return.options
		stamp_index = -1
		offered_stamp = ""
		_menu(spoken_line)
		hud.bubble.set_source(stamp_return.source)
		stamp_return.clear()
		return
	if menu == &"story" and last_intent == "send_word_home":
		bill.messages[String(chapter)] = spoken_line.replace("\n","，")
		state.save_bill()
	latest_choice = ""
	menu = &""
	_set_mode("playing")

func _cue(text: String) -> void:
	objective = text
	if is_instance_valid(world):
		if chapter == &"white_snake":
			sound.score(&"tide" if world.scene in [world.Scene.WATER,world.Scene.SLUICE,world.Scene.FOG_RUN] else &"lake")
		elif chapter == &"mulan":
			sound.score(&"march" if world.phase in [world.Phase.RELAY,world.Phase.REARGUARD,world.Phase.CROSSING] else &"loom")
	if mode == "playing": hud.set_objective(text,_cue_icon())

func _cue_icon() -> StringName:
	match chapter:
		&"liang_zhu", &"mulan", &"white_snake": return world.latest_icon
		&"shop":
			var stall: StringName = world._counter_at(player.position)
			match stall:
				&"tea", &"chest": return stall
				&"stones": return &"regular_stone"
				&"listeners": return &"letter"
				&"sticks": return &"flute"
			return &"boat"
	return &"drum"

func _beat(index: int) -> void:
	player.set_beat(index)
	if chapter == &"homecoming":
		if ending_beat < 3:
			var id := bill.order[ending_beat]
			echo_lamps[ending_beat].modulate = Color.WHITE
			_cue("%s　·　%s" % [Bill.TITLES[id],Bill.SOUNDS[id]])
			sound.play_feedback({&"liang_zhu":"bright",&"white_snake":"loaded",&"mulan":"box_closed"}[id])
			drummer.get_node("Stickwork").play("one_tap")
			ending_beat += 1
			if ending_beat == 3:
				clock.running = false
				_cue("人齐了　·　E 或左键接末锣")

	else:
		sound.play_beat(index)
		world.on_beat(index)

func _offer_finale() -> void:
	var voice := bill.closing_voice()
	var line := "书签、纸伞、木梭都回船了。阿禾，听完它们三声，第四声你来"
	if voice == &"ribbon_girl":
		line = "你一路陪着人走，我就照你教的做。阿禾，我数最后一排，你听我起板"
	elif voice == &"old_drummer":
		line = "他们说，一到险处你总先开路。阿禾，这把锣槌你来拿，我给你起板"
	_story(voice if voice != &"" else &"old_drummer","final_gong",line)

func _finish_song() -> void:
	if mode != "playing" or ending_beat < 3: return
	ending_beat = -1
	var voice := bill.conductor
	var title := "全本落幕"
	var line := "三件信物在河口合成一声，最后一个看客过了桥"
	if voice == &"ribbon_girl":
		title = "众人接板"
		line = "姑娘举起兔子灯，等末排的人上了船才开口数拍。你把第四声交给她，满船一齐应了"
	elif voice == &"old_drummer":
		title = "阿禾领锣"
		line = "老鼓师让出锣位。你把第四格留到跳板收稳，才打响自己领的第一场末锣"
	sound.play_feedback("curtain")
	state.last_conductor = voice
	state.finish_tour(true)
	_set_mode("credits",title,line,"看人物尾声")
	hud.set_card_details(title + "　·　" + line,"",bill.order)
	hud.curtain_finale(bill.order)

func _epilogue() -> void:
	var words := Tale.epilogue(bill)
	for id in bill.order:
		if bill.messages.has(String(id)):
			var who: String = {&"liang_zhu":"英台",&"white_snake":"白娘子",&"mulan":"木兰"}[id]
			words += "\n" + who + "的口信　“" + str(bill.messages[String(id)]) + "”"
			break
	_set_mode("epilogue","散场以后",words,"回教室读课文")
	var last_sound: String = Bill.SOUNDS[bill.order.back()]
	hud.set_card_details("耳边仿佛还有%s。阿禾睁开眼，铅笔尖停在昨天的逗号旁。" % last_sound,"",bill.order)

func _return_to_class() -> void:
	_set_mode("classroom")
	hud.hide()
	var reading := ReadingPerformance.new()
	reading.returning = true
	reading.knows_flags = state.has_achievement(&"water_flag")
	reading.finished.connect(_return_to_ferry, CONNECT_ONE_SHOT)
	$Interface.add_child(reading)

func _return_to_ferry() -> void:
	mode = "travel"
	get_tree().change_scene_to_file(state.JOURNEY)

func _feedback(kind: String) -> void:
	if PLAYS.has(chapter):
		if kind == "hurt": hurt_in_act = true
		if Tale.FEEDBACK.has(kind): state.patron_used(Tale.FEEDBACK[kind])
	hud.notify(kind)
	sound.play_feedback(kind)

func _play_cleared() -> void:
	if not bill.engaged or player.hp <= 0:
		return
	cleared = true
	bill.hp = player.hp
	bill.rounds.assign(player.rounds)
	if world.has_method("stage_memory") and world.has_method("stage_witnesses") and world.has_method("stage_cadence"):
		state.record_witnesses(chapter,world.stage_memory(),world.stage_witnesses())
		bill.cadences[String(chapter)] = String(world.stage_cadence())
	bill.close_play(not hurt_in_act)
	state.save_bill()
	sound.play_feedback("curtain")
	var last := bill.done == Bill.PLAYS.size()
	var lesson := ""
	match chapter:
		&"liang_zhu":
			lesson = "阿禾夹好蝶纹书签：“英台忍了一路，到了长亭，终于能一口气说出心里话。”" if world.letters.direct else "阿禾夹好蝶纹书签：“山伯看见鸳鸯才懂了。念到这两个字，我想慢一点。”"
		&"white_snake":
			lesson = "阿禾收起伞：“两座水台我都认出了抖水旗的人。念到浪追来的时候，得快一点！”" if world.recognized_water_flags else "阿禾收起伞：“旗一翻，我先躲了！课文里那个『追』字，我也想念快一点。”"
		&"mulan":
			lesson = "阿禾接过木梭：“军帖来的时候，心里咚咚地响。听见家里的梭子声，我才松了口气。”"
	_set_mode("act_end", str(Bill.TITLES[chapter]) + " · 收场", lesson, "回河口" if last else "回戏船")
	hud.set_card_details("%s　·　戏钱 +%d%s" % [Bill.TOKENS[chapter], bill.last_pay, "（无伤）" if bill.last_pay == 3 else ""],
		"河口渡口 · 找老鼓师收锣" if last else "戏船行头铺 · 补给排戏", [chapter])
	hud.curtain_lesson(chapter)

func _died() -> void:
	state.finish_tour(false)
	_set_mode("failed","锣声断了","观众还记得你登过台\n"+state.last_settlement,"回渡口翻戏簿")
	hud.curtain_finale([chapter] if PLAYS.has(chapter) else [&"town"])

func advance() -> void:
	if hud.finish_finale(): return
	if is_instance_valid(curtain):
		if not curtain.ready_to_continue:
			return
		curtain.dismiss()
		curtain = null
	match mode:
		"bill_intro":
			choices.assign(bill.blessing_offers())
			if choices.is_empty():
				_set_mode("playing")
			else:
				menu = &"blessing"
				options.clear()
				for id in choices:
					options.append(Divine.NAMES[id])
				_menu("台前有两支签。请一位神仙护场，陪你唱完这趟戏")
		"tour_map","paused","curtain_ready": _set_mode("playing")
		"dialogue": choose_reply(0)
		"act_end":
			_change_stage(&"homecoming" if bill.done == 3 else &"shop")
		"interlude":
			state.recount_act()
			world.refresh(bill)
			_set_mode("playing")
		"credits": _epilogue()
		"epilogue": _return_to_class()
		"failed": _return_to_ferry()

func _process(delta: float) -> void:
	if mode=="dialogue" and menu==&"story": _place_story_bubble()
	if mode != "playing": return
	if chapter == &"shop":
		receipt_time = maxf(0.0,receipt_time-delta)
		_cue(receipt if receipt_time > 0 else world.hint(player.position))
	hud.set_motion(Vector2(player.velocity.x,player.velocity.z).length())
	hud.set_beat(clock.phase() if clock.running else 0.5,clock.index, clock.running and clock.is_on_beat())

func _physics_process(_delta: float) -> void:
	if mode == "playing":
		hud.weapon_visible = PLAYS.has(chapter)
		hud.sight_target(player.aimed_target() if hud.weapon_visible else null)
