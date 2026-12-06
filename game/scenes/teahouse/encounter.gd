extends Node3D
const OpeningPerformance := preload("res://scenes/teahouse/opening_performance.gd")
const TourCurtain := preload("res://scenes/opera/stage_curtain.gd")

enum Stage { ARRIVAL, FIRST, PAIR, EXIT, PRACTICE }

const WALKER := preload("res://scenes/teahouse/paper_walker.tscn")
const REHEARSAL := preload("res://scenes/teahouse/tea_rehearsal.tscn")
const GIRL_LINES := [
	"听见棚外的锣了吗？我举灯，你跟一拍。到了台下，替我叫声爹吧。",
	"第三排，靠边那个\n我把兔子灯举得这么高，他都没看见我",
	"我爹给我扎的，你看，这只耳朵还是歪的呢\n他就在第三排，你跟他说我还在这儿等他",
]
const PRACTICE_REPLY := "能带我试一遍吗？"
const FIRST_REPLIES := ["你爹坐哪儿？", "这盏兔子灯是他做的？"]
const LAST_REPLIES := ["好，我去叫他", "等我一下"]
const NPC_REACH := 2.6
const PRACTICE_REACH := 4.8
enum LessonTalk { NONE, INVITE, HELP }
var lesson_talk := LessonTalk.NONE
var lesson_invitation: bool:
	get: return bool(run_state.town_checkpoint.get("lesson_invitation",false))

const EXIT_REACH := 2.2
const MARKET_LANE := Vector3(-6.45, 0, 1.25)

const RunData := preload("res://scenes/campaign/run_state.gd")

@onready var run_state: RunData = get_node("/root/RunState")
@onready var world = $World
@onready var player = $Player
@onready var npc = $RibbonGirl
@onready var hud = $Interface/Hud
@onready var beat_clock = $BeatClock
@onready var standard_timing: float = beat_clock.timing_window
@onready var dialogue = $DialoguePort
@onready var sound = $TeaSound
@onready var exit_marker: Node3D = $World/MarketGate/ExitMarker

var stage := Stage.ARRIVAL
var mode := "intro"
var enemies: Array[Node3D] = []
var _next_spawn_beat := -1
var _objective := ""
var _dialogue_turn := 0
var _girl_met_before := false
var _girl_choices := PackedStringArray()
var _cursor_on_girl := false
var rehearsal
var _return_position: Vector3
var _return_heading: float
var _return_pitch: float
var _return_rounds: Array[bool] = []
var _return_timing_window: float

func _ready() -> void:
	player.beat_clock = beat_clock
	player.last_gong = run_state.unlocked
	hud.set_place("镇口茶棚", "末锣扣" if player.last_gong else "")
	player.health_changed.connect(_sync_player)
	player.weapon_changed.connect(_sync_player)
	player.feedback.connect(_on_feedback)
	player.died.connect(_on_died)
	beat_clock.beat.connect(_on_beat)
	hud.advance_requested.connect(advance)
	hud.slot_chosen.connect(_enter_slot)
	hud.reply_chosen.connect(choose_reply)
	dialogue.line_ready.connect(_on_line_ready)
	dialogue.source_changed.connect(hud.bubble.set_source)
	world.set_exit_open(false)
	var ticket := Sprite3D.new()
	ticket.texture = preload("res://art/teahouse/world/market_lane_sign.png")
	ticket.pixel_size = 0.028
	ticket.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ticket.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ticket.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ticket.position = MARKET_LANE + Vector3(0.49,0.79,0.27)
	world.add_child(ticket)
	_sync_player()
	if run_state.title_seen:
		_resume_teahouse()
	else:
		_set_mode("intro","又一声","河口戏班","新游戏")
	hud.get_node("Minimap").setup(world, player, &"teahouse")

func is_exploring() -> bool:
	return stage == Stage.ARRIVAL

func _can_return_to_ferry() -> bool:
	return run_state.visits > 0 or run_state.full_performances > 0 or run_state.pending_ledger or not run_state.last_settlement.is_empty()

func _sync_player() -> void:
	hud.set_player_state(player.hp, player.rounds, player.box_open)

func _set_mode(value: String, title := "", body := "", action := "") -> void:
	mode = value
	var playing := value == "playing"
	beat_clock.running = playing and not is_exploring()
	var reading_lesson := value == "dialogue" and lesson_talk == LessonTalk.HELP
	sound.set_context("paused" if reading_lesson else value, not is_exploring())
	player.set_active(playing, reading_lesson)
	for enemy in enemies:
		enemy.set_active(playing)
	var exploring := stage == Stage.ARRIVAL
	hud.set_exploring(exploring)
	var can_talk := exploring or stage == Stage.PRACTICE
	npc.set_marker_state(playing and can_talk, playing and can_talk and _near(npc,_talk_reach()))
	if stage == Stage.PRACTICE and not playing:
		npc.teach(false,false)
	_set_hand_cursor(false)
	hud.set_mode(value, title, body, action)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing and not exploring else Input.MOUSE_MODE_VISIBLE
	if playing:
		_refresh_objective()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and mode == "playing":
		_pause_game()

func _pause_game() -> void:
	_set_mode("paused", "歇一会儿", "纸人和鼓点都停在了这一拍", "继续")

func advance() -> void:
	match mode:
		"intro":
			if is_instance_valid(hud.title_screen) and not is_instance_valid(hud.difficulty_picker):
				var title = hud.title_screen
				if not is_instance_valid(title.slots_panel) or not title.slots_panel.visible:
					title.open_slots(&"continue" if run_state.bill or run_state.in_run or _can_return_to_ferry() else &"new")
		"practice_done":
			_leave_practice()
		"paused":
			_set_mode("playing")
		"dialogue":
			choose_reply(0)
		"failed":
			_enter_journey()

func _enter_slot(kind: StringName, slot: int, overwrite: bool) -> void:
	if mode != "intro": return
	var title = hud.title_screen
	if kind == &"new":
		title.close_slots()
		var commit := func(grade: int) -> bool:
			return run_state.new_game_in_slot(slot,overwrite,grade)
		hud.pick_difficulty(_start_slot_performance,title.open_slots.bind(kind),commit,true)
		return
	if not run_state.select_slot(slot):
		title.slots_panel.show_error(run_state.last_slot_error)
		return
	title.close_slots()
	_sync_slot_equipment()
	if run_state.in_run or run_state.bill or _can_return_to_ferry():
		_enter_story()
	else:
		hud.pick_difficulty(_start_slot_performance,title.open_slots.bind(kind),Callable(),true)

func _sync_slot_equipment() -> void:
	player.last_gong = run_state.unlocked
	hud.set_place("镇口茶棚","末锣扣" if player.last_gong else "")

func _start_slot_performance(skip: bool) -> void:
	_sync_slot_equipment()
	# Write the first room before the overture so an interrupted new game can resume.
	run_state.begin_run(&"teahouse")
	run_state.set_tea_lesson_pending(not skip)
	run_state.title_seen = true
	_restore_teahouse_loadout()
	_set_mode("opening")
	_play_opening(_resume_teahouse)

func _play_opening(enter: Callable) -> void:
	mode = "opening"
	hud.hide()
	var performance := OpeningPerformance.new()
	$Interface.add_child(performance)
	performance.flag_raised.connect(sound.play_feedback.bind("curtain"))
	performance.echo.connect(sound.play_beat.bind(1))
	performance.finished.connect(func():
		hud.show()
		enter.call()
	, CONNECT_ONE_SHOT)

func _enter_story() -> void:
	run_state.title_seen = true
	if run_state.bill:
		mode = "travel"
		TourCurtain.board(get_tree(),run_state)
	elif run_state.in_run:
		if run_state.destination == &"teahouse": _resume_teahouse()
		else: _enter_journey()
	elif _can_return_to_ferry():
		_enter_journey()
	else:
		run_state.begin_run(&"teahouse")
		_resume_teahouse()

func _resume_teahouse() -> void:
	_restore_teahouse_loadout()
	_set_mode("playing")

func _restore_teahouse_loadout() -> void:
	if run_state.in_run:
		player.hp = run_state.health
		player.rounds.assign(run_state.stones)
		beat_clock.timing_window = RunData.Bill.timing_for_grade(run_state.run_difficulty,standard_timing)
		_sync_player()

func _start_practice() -> void:
	if stage != Stage.ARRIVAL:
		return
	_return_position = player.position
	_return_heading = player.rotation.y
	_return_pitch = player.camera.rotation.x
	_return_rounds.assign(player.rounds)
	_return_timing_window = beat_clock.timing_window
	player.position = Vector3(0, 0.02, 5)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	player.box_open = false
	player.rounds.assign([false])
	player.reset_beat_sequence()
	beat_clock.elapsed = 0.0
	beat_clock.index = 0
	beat_clock.timing_window = 0.18
	stage = Stage.PRACTICE
	rehearsal = REHEARSAL.instantiate()
	rehearsal.player = player
	add_child(rehearsal)
	rehearsal.completed.connect(_practice_complete)
	hud.set_place("茶棚试拍", "看问号 · E 问姑娘")
	_sync_player()
	_set_mode("playing")

func _practice_complete() -> void:
	sound.play_feedback("complete")
	var next := "续上戏单" if run_state.bill else ("回渡口" if not run_state.in_run and _can_return_to_ferry() else "去灯市开路")
	_set_mode("practice_done", "这一拍接住了", "姑娘举起兔子灯：“听，船头也回了一声！”\n阿禾合上木匣：“我去清开船路，三折戏我都想听！”", next)
	var destination := "河口夜市 → 河心戏台 → 戏船三折"
	if run_state.bill:
		destination = "戏单上的候场处"
	elif _can_return_to_ferry() and not run_state.in_run:
		destination = "河口渡口"
	hud.set_card_details("", destination, [&"box", &"stone", &"gong"])
	hud.curtain_lesson(&"practice")

func _leave_practice(go_to_market := false) -> void:
	npc.teach(false,false)
	remove_child(rehearsal)
	rehearsal.queue_free()
	rehearsal = null
	stage = Stage.ARRIVAL
	player.position = _return_position
	player.rotation.y = _return_heading
	player.camera.rotation.x = _return_pitch
	player.box_open = false
	player.rounds.assign(_return_rounds)
	player.reset_beat_sequence()
	player.velocity = Vector3.ZERO
	beat_clock.elapsed = 0.0
	beat_clock.index = 0
	beat_clock.timing_window = _return_timing_window
	hud.set_place("镇口茶棚", "末锣扣" if player.last_gong else "")
	_sync_player()
	if go_to_market or (run_state.in_run and not run_state.bill and run_state.destination == &"teahouse"):
		_enter_market()
	else:
		run_state.set_tea_lesson_pending(false)
		_enter_story()

func _enter_journey() -> void:
	mode = "travel"
	get_tree().change_scene_to_file(run_state.JOURNEY)

func _enter_market() -> void:
	run_state.health = player.hp
	run_state.stones.assign(player.rounds)
	run_state.enter_room(&"market")
	_enter_journey()

## Device-neutral commands. A future hardware adapter can use the same entry
## points as KeyboardInput, including mode gates and interruptible reloading.
func move_intent(direction: Vector2) -> void:
	if mode == "playing":
		player.set_move(direction)

func look_intent(relative_pixels: Vector2) -> void:
	if mode == "playing":
		player.look_by(relative_pixels)

func perform_action(action: StringName) -> void:
	if action == &"pause_game":
		if mode == "playing":
			_pause_game()
		elif mode == "paused":
			advance()
		elif mode == "dialogue":
			if lesson_talk != LessonTalk.NONE: _close_lesson_talk()
			else: _leave_conversation(false)
		return
	if mode != "playing":
		if action == &"ui_accept" or (mode == "dialogue" and action == &"interact"):
			advance()
		return
	match action:
		&"interact":
			if stage == Stage.PRACTICE:
				if _near(npc,PRACTICE_REACH) and _can_see_girl(): _open_lesson_talk(LessonTalk.HELP)
			elif stage in [Stage.ARRIVAL, Stage.EXIT] and player.position.distance_to(MARKET_LANE) < 2.1:
				if not lesson_invitation: _enter_market()
			elif stage == Stage.ARRIVAL and _near(npc, NPC_REACH) and _can_see_girl():
				_greet_girl()
			elif stage == Stage.EXIT and _near(exit_marker, EXIT_REACH):
				sound.play_feedback("complete")
				_enter_market()
		&"toggle_box":
			if stage == Stage.ARRIVAL:
				if not lesson_invitation and _near(npc,NPC_REACH) and _can_see_girl(): _open_lesson_talk(LessonTalk.INVITE)
			else:
				player.toggle_box()
		&"primary":
			if stage == Stage.ARRIVAL:
				click_at(get_viewport().get_visible_rect().get_center())
			elif stage == Stage.PRACTICE and _near(npc,PRACTICE_REACH) and _picks_girl(get_viewport().get_visible_rect().get_center(),true):
				_open_lesson_talk(LessonTalk.HELP)
			else:
				player.primary()
		&"dodge":
			player.dodge()

func choose_reply(index: int) -> void:
	if mode != "dialogue" or index < 0 or index >= _girl_choices.size():
		return
	if lesson_talk != LessonTalk.NONE:
		var page := lesson_talk
		lesson_talk = LessonTalk.NONE
		if index == 1:
			if page == LessonTalk.HELP: _leave_practice(true)
			else: _enter_market()
		elif page == LessonTalk.INVITE: _start_practice()
		else: _set_mode("playing")
		return
	var player_line := _girl_choices[index]
	if _dialogue_turn == 0 and player_line == PRACTICE_REPLY:
		dialogue.cancel()
		_start_practice()
		return
	if _dialogue_turn == 0:
		if index == 2:
			_talk(5,player_line)
			return
		var can_show_tassel := run_state.story_events.has("tassel_taken") and not run_state.story_events.has("tassel_returned")
		_talk(3 if can_show_tassel and index == 1 else index + 1, player_line)
	elif _dialogue_turn == 5:
		_talk(0, "", true)
	elif _dialogue_turn == 3:
		if index == 0:
			run_state.remember("tassel_returned")
			_talk(4, player_line)
		else:
			_leave_conversation(false)
	else:
		_leave_conversation(index == 0)

func _greet_girl() -> void:
	if lesson_invitation: _open_lesson_talk(LessonTalk.INVITE)
	else: _talk(0)

func _talk_reach() -> float:
	return PRACTICE_REACH if stage == Stage.PRACTICE else NPC_REACH

func _open_lesson_talk(page: LessonTalk) -> void:
	dialogue.cancel()
	lesson_talk = page
	var line := "听见棚外的锣了吗？我举兔子灯，你跟我试一拍。\n练到哪儿忘了，就来问我。"
	_girl_choices = PackedStringArray(["跟你试一遍","我先去灯市"])
	if page == LessonTalk.HELP:
		_girl_choices = PackedStringArray(["接着试","跳过试拍，去灯市"])
		match rehearsal.step:
			rehearsal.Step.HIT:
				line = "我一举灯，你就朝铜锣点左键。匣里这颗打完，下一拍就补满。"
			rehearsal.Step.DODGE:
				line = "锣声会震到脚下。等裂纹亮起，按住 A 或 D 加空格，躲到纹路旁边。"
	_set_mode("dialogue","",line)
	_update_anchor()
	hud.set_npc_choices(_girl_choices)

func _close_lesson_talk() -> void:
	lesson_talk = LessonTalk.NONE
	_set_mode("playing")

func _leave_conversation(accept_request: bool) -> void:
	dialogue.cancel()
	npc.pointing = false
	if accept_request:
		stage = Stage.FIRST
	_set_mode("playing")
	if accept_request:
		_spawn(Vector3(0, 0.02, -2))

func _talk(turn: int, player_line := "", returning_to_greeting := false) -> void:
	dialogue.cancel()
	if turn == 0 and not returning_to_greeting:
		_girl_met_before = run_state.met_girl
		run_state.meet_girl()
	_dialogue_turn = turn
	npc.pointing = turn == 1
	var local_line := ""
	var intent := ""
	var records := run_state.story_events
	const Tale := preload("res://scenes/opera/troupe_story.gd")
	var stamp := Tale.stamp_for(&"ribbon_girl",run_state.achievement_ids())
	var stamp_clues: Array = []
	var memories: Array = ["met_girl", "reunion", "tassel_returned"]
	_girl_choices = PackedStringArray(LAST_REPLIES)
	match turn:
		0:
			intent = "greet_again" if _girl_met_before else "ask_for_father"
			local_line = "是你呀，我还在这儿呢\n你也去戏台吗？" if _girl_met_before else GIRL_LINES[0]
			_girl_choices = PackedStringArray(FIRST_REPLIES)
			if records.has("tassel_returned"):
				intent = "show_mended_lantern"
				local_line = "你看，我把穗子系了个死结\n这回它可跑不掉啦"
			elif run_state.reunited:
				intent = "greet_after_reunion"
				local_line = "哎，是你！我爹又去听戏了\n有时候我真想给他也系根绳"
			if records.has("tassel_taken") and not records.has("tassel_returned"):
				_girl_choices[1] = "这根红穗是你的？"
			if not stamp.is_empty():
				_girl_choices.append("出示「%s」" % Tale.Stamps.TITLES[stamp])
			_girl_choices.append(PRACTICE_REPLY)
		1, 2:
			intent = "point_out_seat" if turn == 1 else "talk_about_rabbit_lantern"
			local_line = GIRL_LINES[turn]
			if run_state.reunited:
				local_line = "还是第三排呀，他就爱坐那儿\n碰见他你招招手，他记得你" if turn == 1 else "嗯，他给我扎的\n这只歪耳朵我可舍不得让他改"
				_girl_choices[0] = "那我去戏台啦"
		3:
			intent = "recognize_tassel_player_is_showing"
			local_line = "啊！你从哪儿捡的？\n就是它，你瞧，我灯底下还缺着一截呢"
			_girl_choices = PackedStringArray(["鼓师伯伯捡的，给你", "我一会儿再拿给你"])
		4:
			intent = "tie_tassel_back_on"
			local_line = "等等，我系紧点……好啦！\n你回去碰见鼓师伯伯，替我谢谢他呀"
			_girl_choices = PackedStringArray(["好，我进镇啦", "我一会儿再走"])
		5:
			intent = "看见了玩家刚出示的戏簿成就印记"
			local_line = Tale.STAMP_LINES[stamp][&"ribbon_girl"]
			stamp_clues = Tale.STAMP_CLUES[stamp]
			_girl_choices = PackedStringArray(["收好戏簿，接着聊"])
	_set_mode("dialogue", "", "…", "")
	_update_anchor()
	hud.set_npc_choices(_girl_choices)
	var facts := {"place": "镇口茶棚", "father_row": 3, "turn": turn,
		"player_line": player_line, "met_before": _girl_met_before, "story_intent": intent,
		"choices": _girl_choices.duplicate(), "required_clues": stamp_clues, "memories": run_state.memories_for("ribbon_girl", memories)}
	if turn == 5:
		hud.show_stamp(stamp)
		sound.play_feedback("loaded")
	dialogue.request_line(&"ribbon_girl", facts, local_line)

func _on_line_ready(text: String) -> void:
	if mode == "dialogue" and lesson_talk == LessonTalk.NONE:
		var line := text.replace("。", "\n").replace(".", "\n").strip_edges()
		hud.set_mode("dialogue", "", line, "")
		hud.set_npc_choices(_girl_choices)

func _update_anchor() -> void:
	var at: Vector3 = npc.get_bubble_anchor()
	var camera: Camera3D = player.camera
	var visible_anchor := not camera.is_position_behind(at)
	var projected := camera.unproject_position(at) if visible_anchor else Vector2.ZERO
	hud.set_npc_anchor(hud.get_global_transform_with_canvas().affine_inverse() * projected, visible_anchor)

func _hits_girl(origin: Vector3, end: Vector3, marker_only := false) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1 | 8)
	ray.collide_with_areas = true
	var contact: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	var target: Node = contact.get("collider")
	return target == npc.pick_area or (not marker_only and target == npc)

func _can_see_girl() -> bool:
	var camera: Camera3D = player.camera
	var face: Vector3 = npc.global_position + Vector3.UP
	return camera.is_position_in_frustum(face) and _hits_girl(camera.global_position, face)

func _picks_girl(at: Vector2, marker_only := false) -> bool:
	var camera: Camera3D = player.camera
	var origin := camera.project_ray_origin(at)
	return _hits_girl(origin, origin + camera.project_ray_normal(at) * 30.0,marker_only)

func click_at(at: Vector2) -> void:
	if mode != "playing" or stage not in [Stage.ARRIVAL,Stage.PRACTICE]: return
	if not _near(npc,_talk_reach()) or not _picks_girl(at,stage == Stage.PRACTICE): return
	if stage == Stage.PRACTICE: _open_lesson_talk(LessonTalk.HELP)
	else: _greet_girl()

func _set_hand_cursor(value: bool) -> void:
	if value != _cursor_on_girl:
		_cursor_on_girl = value
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if value else Input.CURSOR_ARROW)

func _physics_process(_delta: float) -> void:
	if mode == "playing":
		hud.weapon_visible = not is_exploring()
		hud.sight_target(player.aimed_target() if hud.weapon_visible else null)
	if mode == "playing" and stage == Stage.PRACTICE:
		_update_lantern_lesson()
	if mode == "playing" and stage in [Stage.ARRIVAL,Stage.PRACTICE]:
		var nearby := _near(npc,_talk_reach())
		npc.set_marker_state(true, nearby)
		_set_hand_cursor(nearby and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _picks_girl(get_viewport().get_mouse_position()))

func _update_lantern_lesson() -> void:
	var raise_lamp: bool = rehearsal.step == rehearsal.Step.HIT and beat_clock.is_on_beat()
	var point: bool = rehearsal.step == rehearsal.Step.DODGE and rehearsal.get_node("StrikeLane").visible
	npc.teach(raise_lamp,point)

func _near(target: Node3D, radius: float) -> bool:
	var offset: Vector3 = player.global_position - target.global_position
	return Vector2(offset.x, offset.z).length_squared() <= radius * radius

func _spawn(at: Vector3) -> void:
	var walker = WALKER.instantiate()
	walker.position = at
	$PaperWalkers.add_child(walker)
	enemies.append(walker)
	walker.defeated.connect(_on_walker_defeated.bind(walker))
	walker.action.connect(_on_walker_action)
	walker.setup(player)

func _on_walker_defeated(walker: Node3D) -> void:
	enemies.erase(walker)
	if mode != "playing":
		return
	if stage == Stage.FIRST:
		stage = Stage.PAIR
		_next_spawn_beat = beat_clock.index + 3
		_spawn(Vector3(-2.6, 0.02, -4.9))
	elif stage == Stage.PAIR and enemies.is_empty() and _next_spawn_beat < 0:
		stage = Stage.EXIT
		world.set_exit_open(true)
	_refresh_objective()

func _on_beat(index: int) -> void:
	player.set_beat(index)
	sound.play_beat(index)
	if stage == Stage.PRACTICE:
		rehearsal.on_beat(index)
		_refresh_objective()
		return
	if _next_spawn_beat >= 0 and index >= _next_spawn_beat:
		_next_spawn_beat = -1
		_spawn(Vector3(2.65, 0.02, -5.5))
	for enemy in enemies:
		enemy.on_beat(index)

func _on_died() -> void:
	run_state.finish(false, "镇口茶棚")
	_set_mode("failed", "又听见了那声梆子", "纸人压肩了就往旁边闪\n等它撞上茶桌，趁机给木匣补几颗石子", "回渡口")

func _on_feedback(kind: String) -> void:
	if stage == Stage.PRACTICE:
		rehearsal.on_feedback(kind)
		_refresh_objective()
	hud.notify(kind)
	sound.play_feedback(kind)

func _on_walker_action(kind: String) -> void:
	if kind == "crash":
		sound.play_feedback("hit")
		hud.notify("crash")

func _refresh_objective() -> void:
	var message := ""
	var icon: StringName
	match stage:
		Stage.ARRIVAL:
			message = "沿岸进灯市 · 给戏船开路"
			if run_state.visits == 1 and not run_state.met_girl:
				message = "进灯市开路，或找姑娘听锣"
			icon = &"gate"
			if _near(npc,NPC_REACH) and _can_see_girl():
				message = "E 找姑娘 · 听锣试拍或问路"
			if lesson_invitation:
				message = "按 E 和姑娘说话" if _near(npc,NPC_REACH) and _can_see_girl() else "走到提兔灯的姑娘身边，按 E 问路"
			if player.position.distance_to(MARKET_LANE) < 2.1:
				message = "先问提灯姑娘 · 可选直接进灯市" if lesson_invitation else "E 进灯市 · 清开船路"
		Stage.PRACTICE:
			message = rehearsal.instruction()
			icon = rehearsal.action_icon
		Stage.FIRST:
			message = "纸人压肩要扑了，侧闪后对准它点左键"
			icon = &"dodge"
		Stage.PAIR:
			if player.box_open:
				message = "听见回填的高音就能再打"
				icon = &"stone"
			elif player.rounds.is_empty():
				message = "左键补石，下一拍装满"
				icon = &"box"
			else:
				message = "准星变黄时，跟着鼓点打纸人"
				icon = &"gong"
		Stage.EXIT:
			message = "按 E 穿过灯市门" if _near(exit_marker, EXIT_REACH) else "门开了，沿路走向两盏灯之间"
			icon = &"gate"
	if message != _objective:
		_objective = message
		hud.set_objective(message,icon)

func _process(_delta: float) -> void:
	if mode == "dialogue":
		_update_anchor()
	if mode == "playing":
		_refresh_objective()
		hud.set_motion(Vector2(player.velocity.x, player.velocity.z).length())
		hud.set_beat(beat_clock.phase() if beat_clock.running else 0.5, beat_clock.index, beat_clock.running and beat_clock.is_on_beat())
