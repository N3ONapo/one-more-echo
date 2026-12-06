extends Node
signal achievement_unlocked(id: StringName)
const AchievementBook := preload("res://scenes/campaign/troupe_achievements.gd")
var _achievements := PackedStringArray()
## A run lasts until defeat or the curtain call. Only witnessed events enter the ferry save.

const SAVE := "user://ferry-v1.cfg"
const Slots := preload("res://scenes/campaign/save_slots.gd")
var _slots := Slots.new(SAVE)
var active_slot: int:
	get: return _slots.active_id
var last_slot_error: String:
	get: return _slots.error
const JOURNEY := "res://scenes/campaign/journey.tscn"
const TEA := "res://main.tscn"
const TOUR := "res://scenes/opera/opera_tour.tscn"
const Bill := preload("res://scenes/opera/opera_bill.gd")
const RiverDirector := preload("res://scenes/campaign/river_director.gd")
const ROOM_NAMES := {&"market":"灯市长街", &"wardrobe":"服装间", &"riverside":"河边看棚",
	&"tea_stop":"歇脚茶摊", &"backstage":"戏班后台", &"drum":"鼓楼吊桥", &"stage":"河心戏台", &"ferry":"河口渡口"}
const PRIZES := {&"wardrobe":"回声扣", &"riverside":"走水鞋"}

# One entry per story beat keeps the save bounded. Each entry identifies who
# actually witnessed the event or heard the player report it in person
const STORY := {
	"met_girl": ["在茶棚和玩家说过话", ["ribbon_girl"]],
	"met_drummer": ["在渡口和玩家说过话", ["old_drummer"]],
	"overload": ["在河心戏台看见玩家开着匣子、已有至少三颗石子时受伤", ["old_drummer"]],
	"pair": ["在河心戏台看见玩家用剩下的两颗石子先敲锣、再打绳结", ["old_drummer"]],
	"later_pair": ["在较早的一局目击玩家贪装受伤，又在后来通关的一局目击两颗石子先敲锣、再打绳结", ["old_drummer"]],
	"reunion": ["看见小姑娘在第三排认出了爹", ["ribbon_girl", "old_drummer"]],
	"lesson": ["玩家在渡口跟着练了两拍，数到二就侧身让开", ["old_drummer"]],
	"duet": ["玩家在渡口接下鼓师的第二拍，和他一起敲完一小段", ["old_drummer"]],
	"tassel_taken": ["玩家在渡口从鼓师手里接过红穗，答应替他捎回去", ["old_drummer"]],
	"tassel_returned": ["玩家在茶棚亲手还了兔子灯的红穗", ["ribbon_girl"]],
	"tassel_reported": ["玩家在渡口亲口告诉鼓师，红穗已经还给小姑娘", ["old_drummer"]],
}
var story_events := {}
var visits := 0
var wins := 0
var unlocked := false
var met_girl := false
var reunited := false
var routes := PackedStringArray()
var remembered_overload := false
var remembered_pair := false
var two_run_story := false
var last_room := ""
var title_seen := false
var in_run := false
var bill: Bill
var full_performances := 0
const TRAINING_COST := [1,3]
var applause := 0
var coin_training := 0
var stone_training := 0
var next_difficulty := 1
var run_difficulty := 1
var town_training_applied := false
var credited_achievements := PackedStringArray()
const CurtainNotes := preload("res://scenes/opera/curtain_notes.gd")
signal review_changed
const Review := preload("res://scenes/opera/run_review.gd")
var review_job: HTTPRequest
var review_status := ""
var latest_review := ""
var share_bill := ""
var last_settlement := ""
var ship_memories := {}
var actor_memories := {}
var patron_uses := {}
var patron_visits := {}
const ACTORS := ["liang","zhu","bai","xu","qing","mulan","hua_father"]
var latest_report: StringName
var last_conductor: StringName
var pending_ledger := false
var destination: StringName = &"ferry"
var layout_seed := 0
var itinerary: Array[StringName] = []
var charm: StringName
var blessing: StringName = &""
var branch: StringName = &""
var health := 4
var stones: Array[bool] = [false, false]
var witnessed_overload := false
var witnessed_pair := false
var greeted_father := false
var town_checkpoint := {}
var river_score := {}

func _ready() -> void:
	if _slots.initialize():
		var config := _slots.select(active_slot,ROOM_NAMES,false)
		if config != null: _load_profile(config)

func slots_summary() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in range(1,Slots.COUNT+1):
		result.append(_slots.inspect(id,ROOM_NAMES))
	return result

func select_slot(id: int) -> bool:
	var config := _slots.select(id,ROOM_NAMES)
	if config == null: return false
	_load_profile(config)
	return true

func new_game_in_slot(id: int, allow_overwrite := false, grade: int = 1) -> bool:
	var config := _slots.create(id,allow_overwrite,grade)
	if config == null: return false
	_load_profile(config)
	return true

func _load_profile(config: ConfigFile) -> void:
	_cancel_review()
	latest_review = str(config.get_value("ferry","latest_review",""))
	# Release the previous profile's collections and transient room before restoring.
	story_events = {}
	ship_memories = {}
	actor_memories = {}
	patron_uses = {}
	patron_visits = {}
	routes = PackedStringArray()
	title_seen = false
	in_run = false
	bill = null
	destination = &"ferry"
	layout_seed = 0
	itinerary = []
	charm = &""
	blessing = &""
	branch = &""
	health = 4
	stones = [false,false]
	witnessed_overload = false
	witnessed_pair = false
	greeted_father = false
	town_checkpoint = {}
	river_score = {}
	run_difficulty = 1
	town_training_applied = false
	_achievements = AchievementBook.restore(config.get_value("ferry","achievements",PackedStringArray()))
	credited_achievements = AchievementBook.restore(config.get_value("ferry","credited_achievements",PackedStringArray()))
	visits = maxi(0, int(config.get_value("ferry", "visits", 0)))
	wins = maxi(0, int(config.get_value("ferry", "wins", 0)))
	unlocked = bool(config.get_value("ferry", "unlocked", wins > 0))
	met_girl = bool(config.get_value("ferry", "met_girl", false))
	reunited = bool(config.get_value("ferry", "reunited", false))
	var saved_routes: Variant = config.get_value("ferry", "routes", PackedStringArray())
	if saved_routes is PackedStringArray:
		routes = saved_routes
	remembered_overload = bool(config.get_value("ferry", "overload", false))
	two_run_story = bool(config.get_value("ferry", "two_run_story", false))
	remembered_pair = bool(config.get_value("ferry", "pair", false))
	last_room = str(config.get_value("ferry", "last_room", ""))
	full_performances = maxi(0, int(config.get_value("ferry", "full_performances", 0)))
	applause = maxi(0,int(config.get_value("ferry","applause",0)))
	coin_training = clampi(int(config.get_value("ferry","coin_training",0)),0,TRAINING_COST.size())
	stone_training = clampi(int(config.get_value("ferry","stone_training",0)),0,TRAINING_COST.size())
	next_difficulty = clampi(int(config.get_value("ferry","next_difficulty",1)),0,2)
	share_bill = str(config.get_value("ferry","share_bill",""))
	last_settlement = str(config.get_value("ferry","last_settlement",""))
	var past: Variant = config.get_value("ferry","ship_memories",{})
	if past is Dictionary:
		for id in Bill.PLAYS:
			var heard: Variant = past.get(String(id))
			if heard is String and heard.length() <= 96: ship_memories[String(id)] = heard
	latest_report = StringName(str(config.get_value("ferry","latest_report","")))
	if not ship_memories.has(String(latest_report)): latest_report = &""
	last_conductor = StringName(str(config.get_value("ferry","last_conductor","")))
	if last_conductor not in [&"old_drummer",&"ribbon_girl"]: last_conductor = &""
	var remembered: Variant = config.get_value("ferry","actor_memories",{})
	if remembered is Dictionary:
		for who in ACTORS:
			var line: Variant = remembered.get(who)
			if line is String and line.length() <= 96: actor_memories[who] = line
	for key: String in ["patron_visits","patron_uses"]:
		var counts: Variant = config.get_value("ferry",key,{})
		if counts is Dictionary:
			for id in Bill.Divine.IDS:
				if counts.get(String(id)) is int:
					get(key)[String(id)] = clampi(counts[String(id)],0,9999)
	pending_ledger = bool(config.get_value("ferry","pending_ledger",false))
	var saved_bill := Bill.new()
	if saved_bill.restore(config.get_value("ferry", "bill", {})):
		bill = saved_bill
	else:
		_restore_town(config.get_value("ferry","town_checkpoint",{}))
	var stored: Variant = config.get_value("ferry", "story_events", {})
	if stored is Dictionary:
		for key in STORY:
			var record: Variant = stored.get(key)
			if record is Dictionary and typeof(record.get("run_id")) == TYPE_INT and typeof(record.get("sequence")) == TYPE_INT:
				story_events[key] = {"run_id": record.run_id, "sequence": record.sequence}

func _save() -> bool:
	var data := ConfigFile.new()
	var values := {"version": 1, "visits": visits, "wins": wins, "unlocked": unlocked, "met_girl": met_girl,
		"reunited": reunited, "routes": routes, "overload": remembered_overload,
		"pair": remembered_pair, "two_run_story": two_run_story, "last_room": last_room,
		"story_events": story_events, "full_performances": full_performances,
		"ship_memories":ship_memories, "latest_report":String(latest_report), "last_conductor":String(last_conductor),
		"actor_memories":actor_memories, "patron_visits":patron_visits, "patron_uses":patron_uses,
		"applause":applause, "coin_training":coin_training, "stone_training":stone_training,
		"next_difficulty":next_difficulty, "share_bill":share_bill, "latest_review":latest_review, "last_settlement":last_settlement, "pending_ledger":pending_ledger,
		"bill": bill.to_record() if bill else {}, "town_checkpoint":town_checkpoint}
	values["achievements"] = _achievements
	values["credited_achievements"] = credited_achievements
	for key in values:
		data.set_value("ferry", key, values[key])
	if not _slots.save(data):
		push_warning(_slots.error)
		return false
	return true

func achievement_ids() -> PackedStringArray:
	return _achievements.duplicate()

func has_achievement(id: StringName) -> bool:
	return _achievements.has(String(id))

func earn_achievement(id: StringName) -> bool:
	if not AchievementBook.TITLES.has(id) or has_achievement(id):
		return false
	_achievements.append(String(id))
	if not _save():
		_achievements.remove_at(_achievements.size()-1)
		return false
	achievement_unlocked.emit(id)
	return true

func begin_run(first_room: StringName = &"market") -> void:
	visits += 1
	# Alternating parity guarantees a different side on successive visits
	layout_seed = randi_range(0, 8191) * 2 + (visits - 1) % 2
	river_score = {}
	itinerary.clear()
	charm = &""
	blessing = &""
	branch = &""
	health = 4
	stones = [false, false]
	for i in stone_training: stones.append(true)
	town_training_applied = true
	run_difficulty = next_difficulty
	witnessed_overload = false
	witnessed_pair = false
	greeted_father = false
	in_run = true
	enter_room(first_room)

func _restore_town(record: Variant) -> void:
	if not record is Dictionary or record.is_empty(): return
	var place := StringName(str(record.get("place","")))
	if place != &"teahouse" and (not ROOM_NAMES.has(place) or place == &"ferry"): return
	var ammo: Variant = record.get("rounds")
	if not ammo is Array or ammo.size() > 4 or not ammo.all(func(v): return v is bool): return
	health = clampi(int(record.get("hp",4)),1,4)
	stones.assign(ammo)
	run_difficulty = clampi(int(record.get("difficulty",next_difficulty)),0,2)
	town_training_applied = bool(record.get("training_applied",false))
	layout_seed = int(record.get("seed",0))
	branch = StringName(str(record.get("branch","")))
	if not PRIZES.has(branch): branch = &""
	charm = StringName(str(record.get("charm","")))
	if charm not in [&"silk",&"chime",&"ribbon"]: charm = &""
	blessing = StringName(str(record.get("blessing","")))
	if blessing not in Bill.Divine.IDS: blessing = &""
	var path: Variant = record.get("path",PackedStringArray())
	itinerary.clear()
	if path is PackedStringArray:
		for room in path:
			if ROOM_NAMES.has(StringName(room)) or room == "teahouse": itinerary.append(StringName(room))
	witnessed_overload = bool(record.get("overload",false))
	witnessed_pair = bool(record.get("pair",false))
	greeted_father = bool(record.get("family",false))
	river_score = RiverDirector.restored(record.get("river_score"))
	in_run = true
	destination = place
	town_checkpoint = record.duplicate(true)

func return_to_title() -> void:
	# A replay begins with the same resources as loading the saved room from disk.
	if in_run:
		_restore_town(town_checkpoint)
	title_seen = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(TEA)

func guardian_for(route: StringName) -> StringName:
	var puppet_guards_wardrobe := layout_seed % 2 == 0
	return &"backstage" if (route == &"wardrobe") == puppet_guards_wardrobe else &"drum"

func board_tour(carry: bool = false) -> void:
	title_seen = true
	in_run = false
	destination = &"ferry"
	town_checkpoint.clear()
	if not bill:
		bill = Bill.new()
		bill.begin(layout_seed if carry else randi())
		if carry:
			bill.played_market = true
			bill.hp = clampi(health, 1, 4)
			bill.rounds.assign(stones)
			bill.charm = charm
			bill.relic = branch
		bill.coins += coin_training
		if not carry or not town_training_applied:
			bill.add_bright_stones(stone_training)
		bill.difficulty = run_difficulty if carry else next_difficulty
	save_bill()

func save_bill() -> void:
	_save()

func recount_act() -> void:
	if not bill or bill.reported >= bill.done: return
	var id: StringName = bill.order[bill.done-1]
	var line: String = bill.decisions.get(String(id),"")
	if not line.is_empty():
		ship_memories[String(id)] = line
		latest_report = id
	bill.reported = bill.done
	save_bill()

func remembered_play() -> String:
	return str(ship_memories.get(String(latest_report),""))

func remember_meeting(speaker: StringName, intent: String) -> void:
	var witnessed := ""
	if speaker == &"bai" and intent == "beneath_the_umbrella":
		witnessed = "你在西湖雨里，把许官人的油纸伞送到我手里"
	elif speaker == &"hua_father" and intent == "hear_steps":
		witnessed = "你陪木兰回到织机旁，我听见她走进家门的脚步"
	if not witnessed.is_empty() and actor_memories.get(String(speaker),"") != witnessed:
		actor_memories[String(speaker)] = witnessed
		_save()

func record_witnesses(id: StringName, line: String, witnesses: PackedStringArray) -> void:
	if not bill or line.is_empty(): return
	var actual := PackedStringArray()
	for who in witnesses:
		if who in Bill.WITNESSES.get(id,[]) and who not in actual:
			actor_memories[who] = line.left(96)
			actual.append(who)
	if actual.is_empty(): return
	bill.decisions[String(id)] = line.left(96)
	bill.witness_ids[String(id)] = actual

func prologue_offers() -> Array[StringName]:
	return Bill.Divine.draw_offers(layout_seed,-1,[])

func claim_prologue_blessing(id: StringName) -> bool:
	if not in_run or blessing != &"" or id not in prologue_offers():
		return false
	blessing = id
	town_checkpoint["blessing"] = String(id)
	patron_visits[String(id)] = mini(9999,int(patron_visits.get(String(id),0))+1)
	_save()
	return true

func patron_used(id: StringName) -> void:
	if (bill and id in bill.blessings) or (in_run and id == blessing):
		patron_uses[String(id)] = mini(9999,int(patron_uses.get(String(id),0))+1)
		_save()

func finish_tour(complete: bool) -> void:
	if not bill:
		return
	if complete:
		if bill.done != Bill.PLAYS.size():
			return
		full_performances += 1
	var bonus := 2 if complete else 0
	var encore := int(complete and bill.difficulty == 2)
	var achievement_bonus := _credit_achievements()
	var gain := 1 + bill.done + bonus + encore + achievement_bonus
	last_settlement = "登台 1　收折 %d" % bill.done
	if complete: last_settlement += "　全本 2"
	if encore: last_settlement += "　加演 1"
	if achievement_bonus: last_settlement += "　新成就 +%d" % achievement_bonus
	last_settlement += "　共得 %d 喝彩" % gain
	share_bill = CurtainNotes.tour(bill,complete,gain)
	var focus: StringName = &"town"
	var moments := bill.decisions.keys()
	if not moments.is_empty():
		focus = StringName(moments.pick_random())
	elif bill.done > 0:
		focus = bill.order[bill.done-1]
	elif bill.engaged:
		focus = bill.order[0]
	_start_review(focus, bill.decisions.get(String(focus),""), complete)
	applause += gain
	pending_ledger = true
	bill = null
	destination = &"ferry"
	_save()

func _credit_achievements() -> int:
	var count := 0
	for id in achievement_ids():
		if not credited_achievements.has(id):
			credited_achievements.append(id)
			count += 1
	return count

func read_ledger_receipt() -> bool:
	if not pending_ledger: return true
	pending_ledger = false
	if _save(): return true
	pending_ledger = true
	return false

func can_train_any() -> bool:
	for rank in [coin_training,stone_training]:
		if rank < TRAINING_COST.size() and applause >= TRAINING_COST[rank]: return true
	return false

func choose_difficulty(value: int) -> bool:
	if in_run or bill != null or pending_ledger: return false
	if value < 0 or value >= Bill.DIFFICULTIES.size(): return false
	var previous := next_difficulty
	next_difficulty = value
	if _save(): return true
	next_difficulty = previous
	return false

func train(id: StringName) -> bool:
	if in_run or bill != null: return false
	if id not in [&"coins",&"stones"]: return false
	var level := coin_training if id == &"coins" else stone_training
	if level >= TRAINING_COST.size() or applause < TRAINING_COST[level]: return false
	var pending_before := pending_ledger
	pending_ledger = false
	applause -= TRAINING_COST[level]
	if id == &"coins": coin_training += 1
	else: stone_training += 1
	if _save(): return true
	pending_ledger = pending_before
	applause += TRAINING_COST[level]
	if id == &"coins": coin_training -= 1
	else: stone_training -= 1
	return false

func paths_from(place: StringName) -> Array[StringName]:
	match place:
		&"market": return [&"wardrobe", &"riverside"]
		&"wardrobe", &"riverside": return [&"tea_stop", guardian_for(place)]
		&"tea_stop", &"backstage", &"drum": return [&"stage"]
	return []

func enter_room(place: StringName) -> void:
	destination = place
	if not itinerary.has(place):
		itinerary.append(place)
	town_checkpoint = {"place":String(place), "seed":layout_seed, "hp":health, "rounds":stones.duplicate(),
		"branch":String(branch), "charm":String(charm), "blessing":String(blessing), "path":PackedStringArray(itinerary),
		"difficulty":run_difficulty, "training_applied":town_training_applied,
		"overload":witnessed_overload, "pair":witnessed_pair, "family":greeted_father}
	if not river_score.is_empty():
		town_checkpoint.river_score = river_score.duplicate(true)
	_save()

func set_tea_lesson_pending(pending: bool) -> void:
	if destination != &"teahouse" or bool(town_checkpoint.get("lesson_invitation",false)) == pending: return
	if pending: town_checkpoint["lesson_invitation"] = true
	else: town_checkpoint.erase("lesson_invitation")
	_save()

func meet_girl() -> void:
	if not met_girl:
		met_girl = true
		remember("met_girl")

func remember(event: String) -> void:
	if _record_once(event):
		_save()

func _record_once(event: String) -> bool:
	if not STORY.has(event) or story_events.has(event):
		return false
	story_events[event] = {"run_id": visits, "sequence": story_events.size() + 1}
	return true

func memories_for(speaker: String, events: Array) -> Array[Dictionary]:
	var memories: Array[Dictionary] = []
	for key: String in events:
		if not STORY.has(key) or not STORY[key][1].has(speaker):
			continue
		if story_events.has(key):
			var item: Dictionary = story_events[key].duplicate()
			item.merge({"event": key, "fact": STORY[key][0], "witnesses": STORY[key][1]})
			memories.append(item)
		# Original v1 saves only retained completion flags. Keep their facts
		# without inventing a run number or a sequence position
		elif (key == "overload" and remembered_overload) or (key == "pair" and remembered_pair) or (key == "later_pair" and two_run_story) or (key == "reunion" and reunited):
			memories.append({"event": key, "fact": STORY[key][0], "witnesses": STORY[key][1]})
	memories.sort_custom(func(a: Dictionary, b: Dictionary): return a.get("sequence", 0) < b.get("sequence", 0))
	return memories

func take_reward(route: StringName) -> void:
	branch = route
	if not routes.has(String(route)):
		routes.append(String(route))
		_save()

func unlock_clasp() -> void:
	if not unlocked:
		unlocked = true
		_save()

func finish(won: bool, place: String) -> void:
	if not in_run:
		return
	in_run = false
	town_checkpoint.clear()
	last_room = place
	if won:
		two_run_story = two_run_story or (remembered_overload and witnessed_pair)
		wins += 1
		if remembered_overload and witnessed_pair:
			_record_once("later_pair")
	else:
		var achievement_bonus := _credit_achievements()
		applause += 1 + achievement_bonus
		last_settlement = "%s　初登台 +1" % place
		if achievement_bonus: last_settlement += "　新成就 +%d" % achievement_bonus
		var trail := PackedStringArray()
		for room in itinerary: trail.append(ROOM_NAMES.get(room,"镇口茶棚"))
		share_bill = "《又一声》我的戏单 · 止步%s\n%s场｜序场未完｜喝彩 +%d\n足迹　%s\n看戏小记　%s" % [place,Bill.DIFFICULTIES[run_difficulty],1+achievement_bonus," → ".join(trail),CurtainNotes.NOTES[&"town"]]
		_start_review(&"town", "我在%s停下了脚步" % place, false)
		pending_ledger = true
	reunited = reunited or greeted_father
	remembered_overload = remembered_overload or witnessed_overload
	remembered_pair = remembered_pair or witnessed_pair
	destination = &"ferry"
	if won: board_tour(true)
	else: _save()

func drummer_line() -> String:
	if two_run_story:
		return "还记得你装到第三颗时挨的那一下吗？\n后来两颗就够了，一颗敲锣，一颗打结"
	if reunited:
		return "那小丫头举着灯领她爹走了\n过桥的时候，还回头朝我挥了下手"
	if wins > 0:
		return "收场那一锣，我在这儿都听见了\n来，末锣扣给你，系在匣子上"
	if remembered_overload:
		return "台上那回，你匣里都三颗了，还在装呢\n下次听见槌响，先往旁边躲一下"
	if last_room != "":
		return "回来啦？茶还温着\n歇口气，想走了就上船"
	return "听，那头又开戏了\n坐稳，我送你过河"

func _cancel_review() -> void:
	if is_instance_valid(review_job):
		review_job.cancel_request()
		review_job.queue_free()
	review_job = null
	review_status = ""

func _start_review(focus: StringName, moment: String, complete: bool) -> void:
	_cancel_review()
	var report := share_bill
	var lesson: String = CurtainNotes.LESSONS[focus]
	share_bill = report + "\n\n散场手记　" + (moment + "。\n" if not moment.is_empty() else "") + lesson
	var job := Review.new()
	review_job = job
	add_child(job)
	review_status = "AI 正在写散场手记…"
	var words := await job.generate(CurtainNotes.NOTES[focus],moment,complete,latest_review)
	if not is_instance_valid(job) or review_job != job: return
	review_job = null
	job.queue_free()
	review_status = ""
	if not words.is_empty():
		latest_review = words + "\n" + lesson
		share_bill = report + "\n\nAI 散场手记　" + latest_review
		_save()
	review_changed.emit()
