extends Node3D
const TourCurtain := preload("res://scenes/opera/stage_curtain.gd")

const WORLD := preload("res://scenes/campaign/room_world.gd")
const ROAD := preload("res://scenes/campaign/road_fight.gd")
const BOSS := preload("res://scenes/campaign/boss_fight.gd")
const DRUMMER := preload("res://scenes/campaign/drummer.tscn")
const TEA := preload("res://art/campaign/ferry/rest_tea.png")
const CASE := preload("res://art/campaign/ferry/troupe_chest.png")
const RunData := preload("res://scenes/campaign/run_state.gd")
const RiverDirector := preload("res://scenes/campaign/river_director.gd")
const Divine := preload("res://scenes/opera/divine_blessings.gd")
const Tale := preload("res://scenes/opera/troupe_story.gd")
const PatronFigure := preload("res://scenes/opera/patron_figure.gd")
const PATRON_GLYPH := {&"flute":&"flute",&"fire_wheels":&"wheel",&"brocade":&"guard",&"thunder":&"drum"}
const CHARMS := [&"silk", &"chime", &"ribbon"]
const CHARM_NAME := {&"silk":"护心绸", &"chime":"匣底铃", &"ribbon":"燕尾带"}
const NAMES := RunData.ROOM_NAMES
const PRIZE := RunData.PRIZES
const LEDGER_AT := Vector3(1.65,0,2.45)

@onready var run_state: RunData = get_node("/root/RunState")
@onready var player = $Player
@onready var hud = $Interface/Hud
@onready var choice_panel = $Interface/PlayChoice
@onready var clock = $BeatClock
@onready var sound = $TeaSound
@onready var dialogue = $DialoguePort
@onready var route_map = $Interface/RouteMap

var world
var fight
var drummer: StaticBody3D
var supply: Sprite3D
var room: StringName
var mode := "travel"
var cleared := false
var exits := {}
var combat_cue := ""
var _shown := ""
var _drummer_met_before := false
var _reply_actions := PackedStringArray()
var _reply_labels := PackedStringArray()
var _paired_gong := false
var _offered: Array[StringName] = []
var _choice_context: StringName
var _tea_gained := 0
var _door_in_use := false
var river_director: RiverDirector
var market_stats := {}

func _ready() -> void:
	player.beat_clock = clock
	if run_state.in_run:
		clock.timing_window = RunData.Bill.timing_for_grade(run_state.run_difficulty,clock.timing_window)
	player.hp = run_state.health if run_state.in_run else 4
	player.rounds.assign(run_state.stones if run_state.in_run else [false, false])
	player.health_changed.connect(_sync_player)
	player.weapon_changed.connect(_sync_player)
	player.feedback.connect(_feedback)
	player.struck.connect(_struck)
	player.died.connect(_died)
	clock.beat.connect(_beat)
	hud.advance_requested.connect(advance)
	hud.reply_chosen.connect(choose_reply)
	choice_panel.chosen.connect(choose_reply)
	route_map.close_requested.connect(func(): perform_action(&"route_map"))
	dialogue.line_ready.connect(_line_ready)
	dialogue.source_changed.connect(hud.bubble.set_source)
	_load_room(run_state.destination if run_state.in_run else &"ferry")

func _load_room(next: StringName) -> void:
	mode = "travel"
	_choice_context = &""
	dialogue.cancel()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if next == &"riverside" and run_state.river_score.is_empty():
		if not is_instance_valid(river_director):
			# Existing saves may begin at the riverside without a market performance.
			run_state.river_score = RiverDirector.rule_plan(RiverDirector.empty_stats())
		else:
			run_state.river_score = river_director.take_score()
	if is_instance_valid(river_director):
		river_director.discard()
		river_director.queue_free()
		river_director = null
	for old in [fight, world]:
		if is_instance_valid(old):
			remove_child(old)
			old.queue_free()
	fight = null
	drummer = null
	supply = null
	_tea_gained = 0
	room = next
	if room == &"market":
		market_stats = RiverDirector.empty_stats()
		river_director = RiverDirector.new()
		add_child(river_director)
	if run_state.in_run:
		run_state.enter_room(room)
	hud.set_adversary("", 0, 0)
	cleared = room in [&"ferry", &"tea_stop"]
	combat_cue = ""
	_shown = ""
	_door_in_use = false
	world = WORLD.new()
	add_child(world)
	var river_score_id := str(run_state.river_score.get("id", "alternate"))
	world.configure(room, run_state.layout_seed, run_state.guardian_for(room), river_score_id, str(run_state.river_score.get("route", "quay")))
	exits = world.get_exit_points()
	world.set_exits_open(cleared)
	player.global_position = Vector3(0, 0.02, 5)
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.box_open = false
	player.relic = run_state.branch if run_state.in_run else &""
	player.last_gong = run_state.unlocked
	player.in_combat = not cleared
	player.keepsake = run_state.charm if run_state.in_run else &""
	player.charm_ready = not cleared
	var granted: Array[StringName] = []
	if run_state.in_run and run_state.blessing != &"": granted.append(run_state.blessing)
	player.begin_blessings(granted)
	if room == &"ferry":
		drummer = DRUMMER.instantiate()
		world.add_child(drummer)
		drummer.position = Vector3(-1.3, 0, 1.8)
		$Interface/Ledger.put_sign(world, LEDGER_AT)
	elif room == &"tea_stop":
		_place_supply(true)
	else:
		fight = BOSS.new() if room == &"stage" else ROAD.new()
		add_child(fight)
		fight.cleared.connect(_cleared)
		fight.vitality_changed.connect(hud.set_adversary)
		fight.cue.connect(_cue)
		if fight.has_signal("sound_requested"):
			fight.connect("sound_requested", sound.play_feedback)
		if room == &"stage":
			fight.final_gong.connect(_curtain)
			fight.reunited.connect(_reunion)
		if room == &"riverside":
			fight.river_score_id = river_score_id
		fight.start(room, player, run_state.layout_seed)
	sound.begin_room()
	clock.elapsed = 0.0
	clock.index = 0
	player.reset_beat_sequence()
	hud.get_node("Minimap").setup(world, player, room)
	_place_label()
	_sync_player()
	_set_mode("playing")
	if room == &"ferry" and run_state.pending_ledger:
		$Interface/Ledger.open_book()
	if run_state.in_run and run_state.blessing == &"" and room not in [&"ferry", &"tea_stop"]:
		_offer_blessing()

func _place_label() -> void:
	hud.set_equipment(player.relic,player.keepsake)
	var items := PackedStringArray()
	var arrangement := ""
	if player.last_gong:
		items.append("末锣扣")
	if room != &"ferry" and PRIZE.has(run_state.branch):
		items.append(PRIZE[run_state.branch])
	if room != &"ferry" and CHARM_NAME.has(run_state.charm):
		items.append(CHARM_NAME[run_state.charm])
	if room != &"ferry" and run_state.in_run and run_state.blessing != &"":
		items.append(Divine.NAMES[run_state.blessing])
	if room == &"riverside":
		var source := "规则备谱"
		if run_state.river_score.source == "model":
			var prefix := "本地 AI" if run_state.river_score.get("local", false) else "API"
			source = prefix + (" 编排" if run_state.river_score.get("route_source") == "model" else " 排灯")
		var route_name: String = RiverDirector.PATH_NAMES[run_state.river_score.get("route", "quay")]
		arrangement = "%s · %s" % [source,route_name]
		items.insert(0, "%s · %s / %s" % [source, RiverDirector.TITLES[run_state.river_score.id], route_name])
		var observation := RiverDirector.market_note(run_state.river_score.stats)
		if not observation.is_empty() and not cleared:
			items.append(observation)
	hud.set_place(NAMES[room], " / ".join(items), arrangement)

func is_exploring() -> bool:
	return room == &"ferry"

func _set_mode(value: String, title := "", body := "", action := "") -> void:
	choice_panel.hide()
	mode = value
	var playing := mode == "playing"
	var quiet_stage := room == &"stage" and cleared
	var quiet_room := is_exploring() or room == &"tea_stop" or quiet_stage
	var audio_mode := "paused" if value == "route_map" else value
	sound.set_context("curtain_wait" if quiet_stage and playing else audio_mode, not quiet_room)
	player.set_active(playing)
	clock.running = playing and not quiet_room
	if is_instance_valid(fight):
		fight.set_active(playing)
	hud.set_exploring(is_exploring())
	hud.set_mode(mode, title, body, action)
	if mode == "route_map":
		route_map.present(run_state, room, cleared)
	else:
		route_map.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing and not is_exploring() else Input.MOUSE_MODE_VISIBLE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if is_instance_valid(drummer):
		drummer.get_node("Question").visible = playing
		drummer.get_node("Stickwork").play(&"RESET")
	if playing:
		_show_objective()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and mode == "playing":
		_pause()

func _pause() -> void:
	_set_mode("paused", "歇一会儿", str(NAMES[room]), "接着走")

func move_intent(direction: Vector2) -> void:
	if mode == "playing":
		player.set_move(direction)

func look_intent(delta: Vector2) -> void:
	if mode == "playing":
		player.look_by(delta)

func perform_action(action: StringName) -> void:
	if action == &"route_map" and run_state.in_run and mode in ["playing", "route_map"]:
		_set_mode("playing" if mode == "route_map" else "route_map")
		return
	if action == &"pause_game":
		match mode:
			"playing": _pause()
			"paused", "route_map": _set_mode("playing")
			"dialogue":
				if _choice_context != &"blessing": _close_talk()
		return
	if mode != "playing":
		if action == &"ui_accept" or (mode == "dialogue" and action == &"interact"):
			advance()
		return
	match action:
		&"interact": _interact()
		&"primary":
			if is_exploring():
				click_at(get_viewport().get_visible_rect().get_center())
			elif room != &"tea_stop":
				player.primary()
		&"toggle_box":
			if not is_exploring() and room != &"tea_stop":
				player.toggle_box()
		&"dodge": player.dodge()

func _interact() -> void:
	if _door_in_use:
		return
	if room == &"ferry" and _distance(LEDGER_AT) < 1.65:
		$Interface/Ledger.open_book()
		return
	if is_instance_valid(drummer) and _drummer_in_view():
		_begin_talk()
		return
	if room == &"stage":
		if fight.skip_gesture(): return
		if cleared:
			fight.interact(player.global_position)
		return
	if not cleared:
		return
	if is_instance_valid(supply) and supply.frame == 0 and _distance(supply.position) < 1.8:
		if room == &"tea_stop":
			_tea_gained = player.restore_health(2)
			if _tea_gained > 0:
				supply.frame = 1
				sound.play_feedback("bright")
				_show_objective()
		else:
			_open_wardrobe_case()
		return
	var door := _nearest_door()
	if door == &"":
		return
	if room == &"ferry":
		_door_in_use = true
		mode = "travel"
		if run_state.bill:
			TourCurtain.board(get_tree(),run_state)
		else:
			hud.pick_difficulty(_depart_ferry, func():
				_door_in_use = false
				_set_mode("playing")
			)
	else:
		var paths := run_state.paths_from(room)
		var next: StringName = paths[0] if door == &"main" else door
		if next in paths:
			_door_in_use = true
			_load_room(next)

func _depart_ferry() -> void:
	run_state.begin_run(&"teahouse")
	run_state.title_seen = true
	get_tree().change_scene_to_file(run_state.TEA)

func _nearest_door() -> StringName:
	var best := 2.0
	var nearest: StringName
	for door: StringName in exits:
		var distance := _distance(exits[door])
		if distance < best:
			best = distance
			nearest = door
	return nearest

func _distance(at: Vector3) -> float:
	var delta: Vector3 = at - player.global_position
	return Vector2(delta.x, delta.z).length()

func _sync_player() -> void:
	hud.set_player_state(player.hp, player.rounds, player.box_open)
	if run_state.in_run:
		run_state.health = player.hp
		run_state.stones.assign(player.rounds)

func _feedback(kind: String) -> void:
	if run_state.in_run and Tale.FEEDBACK.has(kind): run_state.patron_used(Tale.FEEDBACK[kind])
	if room == &"market" and not cleared:
		match kind:
			"shot":
				market_stats.shots += 1
				if clock.is_on_beat():
					market_stats.timed_shots += 1
			"miss": market_stats.misses += 1
			"hurt": market_stats.hurts += 1
			"dodge": market_stats.dodges += 1
			"beat_loaded": market_stats.bright_loads += 1
			"loaded": market_stats.plain_loads += 1
	if room == &"stage":
		if kind == "hurt" and player.box_open and player.rounds.size() >= 3:
			run_state.witnessed_overload = true
			run_state.remember("overload")
		if kind in ["loaded", "beat_loaded", "miss", "empty"]:
			_paired_gong = false
	hud.notify(kind)
	sound.play_feedback(kind)

func _struck(target: Node, remaining: int) -> void:
	if room != &"stage" or cleared:
		return
	if _paired_gong and remaining == 0 and target.is_in_group(&"stage_knots"):
		run_state.witnessed_pair = true
		run_state.remember("pair")
	_paired_gong = remaining == 1 and target.is_in_group(&"stage_gongs")

func _cue(line: String) -> void:
	combat_cue = line
	if mode == "playing":
		_show_objective()

func _cleared() -> void:
	if cleared or mode != "playing":
		return
	cleared = true
	player.in_combat = false
	if room != &"stage": sound.play_feedback("complete")
	if room == &"market":
		river_director.prepare(market_stats)
	elif room == &"stage":
		run_state.unlock_clasp()
		sound.set_context("curtain_wait", false)
	elif room in [&"backstage", &"drum"]:
		_place_supply(false)
	elif PRIZE.has(room):
		run_state.take_reward(room)
		player.relic = room
		_place_label()
	world.set_exits_open(true)
	_show_objective()

func _place_supply(is_tea: bool) -> void:
	supply = Sprite3D.new()
	supply.name = "RestTea" if is_tea else "TroupeChest"
	supply.texture = TEA if is_tea else CASE
	supply.hframes = 2
	supply.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	supply.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	supply.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	supply.pixel_size = 0.019 if is_tea else 0.032
	var base: Vector3 = world.SUPPLY_POINTS[room]
	supply.position = base + Vector3.UP * supply.texture.get_height() * supply.pixel_size * 0.5
	world.add_child(supply)

func _reunion() -> void:
	run_state.greeted_father = true
	run_state.remember("reunion")

func _curtain() -> void:
	if mode != "playing" or not cleared or not run_state.in_run:
		return
	var first := run_state.wins == 0
	run_state.finish(true, "河心戏台")
	sound.play_feedback("curtain")
	var family := "小姑娘举起兔子灯，牵着爹往岸上走" if run_state.greeted_father else "三排观众起身，沿着吊桥散场"
	_set_mode("complete", "河口夜市 · 序场收锣", family + "\n鼓师在船头招手：“路通啦，上船看三折！你听那锣鼓，谁脚步急，谁舍不得走？”", "随班登船")
	hud.set_card_details("获得末锣扣 · 下趟仍可用" if first else "", "戏船行头铺",[&"gong",&"boat"])
	hud.curtain_lesson(&"town")

func _died() -> void:
	run_state.finish(false, NAMES[room])
	_set_mode("failed", "梆子又响了", "渡口还有一班船", "回渡口")
	sound.play_feedback("curtain")
	hud.curtain_finale([&"town"])

func advance() -> void:
	if hud.finish_finale(): return
	match mode:
		"dialogue": choose_reply(0)
		"paused": _set_mode("playing")
		"complete":
			mode = "travel"
			TourCurtain.board(get_tree(),run_state)
		"failed":
			player.reset_loadout()
			_load_room(&"ferry")

func _beat(index: int) -> void:
	player.set_beat(index)
	if room == &"stage" and cleared:
		return
	sound.play_beat(index)
	if is_instance_valid(fight):
		fight.on_beat(index)

func _show_objective() -> void:
	var line := combat_cue
	if room == &"ferry":
		line = "沿码头进夜市 · Q 戏簿" if _nearest_door() == &"" else ("E 续上戏单" if run_state.bill else "E 进夜市，开下一趟戏")
		if is_instance_valid(drummer) and _drummer_in_view():
			line = "E 问鼓师 · 前行进夜市"
		if _distance(LEDGER_AT) < 1.65:
			line = "E 翻戏簿"
	elif cleared:
		match room:
			&"market":
				line = "左取回声扣 · 右取走水鞋"
				var door := _nearest_door()
				if door != &"":
					var effect := "连拍再响" if door == &"wardrobe" else "踩拍闪避补石"
					line = "E 取%s · %s" % [PRIZE[door], effect]
					if door == &"riverside" and is_instance_valid(river_director):
						if river_director.result.get("source") == "model":
							line = "编排已到 · E 进看棚"
						elif river_director.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
							line = "编排中 · E 先用规则进看棚"
			&"wardrobe", &"riverside":
				line = "%s入手 · 左喝茶，右夺箱" % PRIZE[room]
				if room == &"riverside" and player.position.z > -2.6:
					line = "走中桥 · 过岸选门" if run_state.river_score.get("route") == "bridge" else "沿右棚绕水 · 过岸选门"
				var door := _nearest_door()
				if door == &"tea_stop":
					line = "E 喝茶 · 气血 +2"
				elif door != &"":
					line = "E 进%s夺护符" % NAMES[door]
			&"tea_stop":
				line = "棚下喝茶 · 前门上台"
				if supply.frame == 1:
					line = "气血 +%d · 前门上台" % _tea_gained
				elif _distance(supply.position) < 1.8:
					line = "气血已满，茶先留着" if player.hp >= player.MAX_HEALTH else "按 E 喝热茶　·　回两格气血"
				if _nearest_door() != &"":
					line = "E 上河心戏台"
			&"backstage", &"drum":
				line = "找金扣行头箱"
				if supply.frame == 1:
					line = "已系上%s　·　前往河心戏台" % CHARM_NAME[run_state.charm]
				elif _distance(supply.position) < 1.8:
					line = "按 E 开行头箱　·　两件护符选一件"
				if _nearest_door() != &"":
					line = "E 上河心戏台" if supply.frame == 1 else "行头箱还没开　·　E 直接上戏台"
			&"stage":
				line = "第三排按 E 找父女，或到锣边按 E 收场"
				if run_state.greeted_father:
					line = "敲锣收场 · 靠近按 E"
	if line != _shown:
		_shown = line
		hud.set_objective(line)

func _picks_drummer(at: Vector2) -> bool:
	if not is_instance_valid(drummer) or _distance(drummer.global_position) > 2.7:
		return false
	var camera: Camera3D = player.camera
	var origin := camera.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(at) * 6.0, 1 | 8)
	return get_world_3d().direct_space_state.intersect_ray(q).get("collider") == drummer

func _drummer_in_view() -> bool:
	var camera: Camera3D = player.camera
	var head := drummer.global_position + Vector3.UP * 1.5
	return camera.is_position_in_frustum(head) and _picks_drummer(camera.unproject_position(head))

func click_at(at: Vector2) -> void:
	if mode == "playing" and is_exploring() and _picks_drummer(at):
		_begin_talk()

func _begin_talk() -> void:
	_drummer_met_before = run_state.story_events.has("met_drummer")
	run_state.remember("met_drummer")
	_talk("dock")

func _offer(label_text: String, action: String) -> void:
	_reply_labels.append(label_text)
	_reply_actions.append(action)

func _talk(page: String, player_line := "") -> void:
	dialogue.cancel()
	_reply_labels.clear()
	_reply_actions.clear()
	var line := ""
	var events: Array = []
	var records := run_state.story_events
	match page:
		"dock":
			line = run_state.drummer_line()
			events = ["overload", "pair", "later_pair", "reunion", "tassel_reported", "lesson", "duet"]
			if records.has("tassel_returned") and not records.has("tassel_reported"):
				_offer("红穗已经还给她啦", "report")
			elif run_state.reunited and not records.has("tassel_taken"):
				_offer("您手里那根红穗是？", "offer_tassel")
			if run_state.two_run_story and not records.has("duet"):
				_offer("我想跟您合一段", "offer_duet")
			elif run_state.remembered_overload and not records.has("lesson"):
				_offer("怎么找空当补石？", "offer_lesson")
			if _reply_actions.is_empty():
				_offer("我上船啦", "leave")
				if run_state.remembered_play().is_empty():
					_offer("您教我听听拍？", "tip")
				else:
					_offer("还记得上趟怎么收的吗？", "recall_tour")
				if records.has("tassel_reported"):
					line = "红穗系牢了就好\n喝口茶吧，船还没开呢"
				elif records.has("duet"):
					line = "嗒，嗒……听出来啦？\n咱俩合的那两下，我还留着呢"
				elif records.has("lesson"):
					line = "数到二，手就能松一松\n咱练过的，还记着吧？"
			elif _reply_actions.size() == 1:
				_offer("我先上船啦", "leave")
		"offer_lesson":
			events = ["overload"]
			line = "你听我敲啊，嗒、嗒\n两颗已经在手了，下一下你想干啥？"
			_offer("先让开半步", "lesson")
			_offer("我先自己试试", "leave")
		"lesson":
			run_state.remember("lesson")
			events = ["overload", "lesson"]
			line = "对喽，就停在这儿\n听，空出来这一拍，是留给你的"
			_offer("记住了", "leave")
		"offer_duet":
			events = ["later_pair"]
			line = "一颗给锣，一颗给结，这回你会留了\n我敲头一下，后一下你接？"
			_offer("嗒，我接上了", "duet")
			_offer("让我再听一回", "leave")
		"duet":
			run_state.remember("duet")
			events = ["later_pair", "duet"]
			line = "就是这个响儿！\n下回开船，我就敲你这两下"
			_offer("说定啦", "leave")
		"offer_tassel":
			events = ["reunion"]
			line = "是兔子灯上掉下来的，落我船边了\n你要再见着那丫头，替我捎给她？"
			_offer("我替您捎去", "take_tassel")
			_offer("先搁您这儿吧", "leave")
		"take_tassel":
			run_state.remember("tassel_taken")
			events = ["reunion", "tassel_taken"]
			line = "给，揣好喽\n她要问哪儿找的，就说在船头那块翘木板底下"
			_offer("我记得", "leave")
		"report":
			run_state.remember("tassel_reported")
			events = ["tassel_taken", "tassel_reported"]
			line = "还到她手里啦？那我就放心喽\n那盏灯少了红穗，我瞅着都别扭"
			_offer("她也惦记着呢", "leave")
		"tip":
			line = "听着梆子走就行\n匣里有一颗，也能先打出去"
			_offer("记住了", "leave")
		"recall_tour":
			line = "上回你站在灯案前，亲口讲给我听的\n" + run_state.remembered_play()
			if run_state.last_conductor == &"ribbon_girl":
				line = "上回是姑娘接板，她记住了你讲的这桩事\n" + run_state.remembered_play()
			elif run_state.last_conductor == &"old_drummer":
				line = "上回我起板、你领锣。你在灯案前讲过\n" + run_state.remembered_play()
			_offer("我还想听听拍", "tip")
			_offer("上船啦", "leave")
	var tale := preload("res://scenes/opera/troupe_story.gd")
	var stamp := tale.stamp_for(&"old_drummer",run_state.achievement_ids())
	var stamp_clues: Array = []
	if not stamp.is_empty():
		if page == "dock":
			_offer("出示「%s」" % tale.Stamps.TITLES[stamp], "show_stamp")
		elif page == "show_stamp":
			line = tale.STAMP_LINES[stamp][&"old_drummer"]
			stamp_clues = tale.STAMP_CLUES[stamp]
			_offer("再聊两句", "dock")
			_offer("我上船啦", "leave")
	_set_mode("dialogue", "", "…")
	if page == "offer_lesson" or page == "offer_duet":
		drummer.get_node("Stickwork").play(&"two_taps" if page == "offer_lesson" else &"one_tap")
	_anchor()
	hud.set_npc_choices(_reply_labels)
	if page == "show_stamp":
		hud.show_stamp(stamp)
		sound.play_feedback("loaded")
	dialogue.request_line(&"old_drummer", {"wins":run_state.wins, "saw_three_loaded_hit":run_state.remembered_overload,
		"saw_two_stone_finish":run_state.remembered_pair, "father_reunited":run_state.reunited,
		"two_run_story": run_state.two_run_story, "place": "河口渡口", "story_intent": page,
		"met_before": _drummer_met_before, "player_line": player_line,
		"required_clues":stamp_clues, "memories": run_state.memories_for("old_drummer", events), "choices": _reply_labels.duplicate()}, line)

func _open_wardrobe_case() -> void:
	var first := posmod(run_state.layout_seed, CHARMS.size())
	var step := 1 if posmod(run_state.layout_seed / 3, 2) == 0 else 2
	_offered.assign([CHARMS[first], CHARMS[(first + step) % CHARMS.size()]])
	_choice_context = &"chest"
	var options := PackedStringArray()
	for id in _offered:
		options.append(CHARM_NAME[id])
	_present_choice("行头宝箱",options,_offered,"挑一件带走")

func _offer_blessing() -> void:
	_offered.assign(run_state.prologue_offers())
	_choice_context = &"blessing"
	var options := PackedStringArray()
	for id in _offered:
		options.append(Divine.NAMES[id])
	_set_mode("dialogue")
	hud.bubble.dismiss()
	choice_panel.present("诸神赐福","台前有两支签。请一位神仙护场，陪你闯完这趟序场",options,_offered,false)

func _receive_blessing(id: StringName) -> void:
	_choice_context = &""
	dialogue.cancel()
	_set_mode("playing")
	var granted: Array[StringName] = [id]
	player.begin_blessings(granted)
	_place_label()
	var used := int(run_state.patron_uses.get(String(id),0)) > 0
	var guest := PatronFigure.new()
	world.add_child(guest)
	guest.global_position = player.global_transform * Vector3(-0.72,1.27,-3.1)
	guest.enter_stage(id,player.global_position)
	hud.say_patron(Tale.AGAIN[id] if used else Tale.HELLO[id],PATRON_GLYPH[id])

func _present_choice(title: String, options: PackedStringArray, ids: Array[StringName], note := "") -> void:
	_set_mode("dialogue")
	hud.bubble.dismiss()
	choice_panel.present(title,note,options,ids,true)

func _line_ready(line: String) -> void:
	if mode == "dialogue" and _choice_context == &"":
		hud.set_mode("dialogue", "", line, "")
		hud.set_npc_choices(_reply_labels)

func choose_reply(index: int) -> void:
	if mode != "dialogue":
		return
	if _choice_context == &"blessing":
		if index >= 0 and index < _offered.size() and run_state.claim_prologue_blessing(_offered[index]):
			_receive_blessing(_offered[index])
		return
	if _choice_context == &"chest":
		if index >= 0 and index < _offered.size():
			run_state.charm = _offered[index]
			player.keepsake = run_state.charm
			supply.frame = 1
			sound.play_feedback("bright")
			_place_label()
			_close_talk()
		return
	if index < 0 or index >= _reply_actions.size():
		return
	if _reply_actions[index] == "leave":
		_close_talk()
	else:
		_talk(_reply_actions[index], _reply_labels[index])

func _close_talk() -> void:
	_choice_context = &""
	dialogue.cancel()
	_set_mode("playing")

func _anchor() -> void:
	var head: Vector3 = drummer.get_node("CastName").global_position
	var camera: Camera3D = player.camera
	var visible_head := not camera.is_position_behind(head)
	var point := camera.unproject_position(head) if visible_head else Vector2.ZERO
	hud.set_npc_anchor(hud.get_global_transform_with_canvas().affine_inverse() * point, visible_head)

func _process(_delta: float) -> void:
	if mode == "dialogue" and _choice_context == &"":
		_anchor()
	elif mode == "playing":
		_show_objective()
		hud.set_motion(Vector2(player.velocity.x, player.velocity.z).length())
		hud.set_beat(clock.phase() if clock.running else 0.5, clock.index, clock.running and clock.is_on_beat())

func _physics_process(_delta: float) -> void:
	if mode == "playing":
		hud.weapon_visible = not is_exploring() and room != &"tea_stop"
		hud.sight_target(player.aimed_target() if hud.weapon_visible else null)
	if mode == "playing" and is_instance_valid(drummer):
		var near := _distance(drummer.global_position) <= 2.7
		drummer.get_node("Question").frame = 1 if near else 0
		var picking := near and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _picks_drummer(get_viewport().get_mouse_position())
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if picking else Input.CURSOR_ARROW)
