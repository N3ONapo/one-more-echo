extends RefCounted
const Divine := preload("res://scenes/opera/divine_blessings.gd")
## The saved bill is a checkpoint at the start of a play or at the landing between plays.
const PLAYS: Array[StringName] = [&"liang_zhu", &"white_snake", &"mulan"]
const WITNESSES := {&"liang_zhu":["liang","zhu"],&"white_snake":["qing","xu"],&"mulan":["mulan"]}
const TITLES := {&"liang_zhu":"梁山伯与祝英台", &"white_snake":"白蛇传", &"mulan":"花木兰"}
const GENRES := {&"liang_zhu":"越剧", &"white_snake":"京剧", &"mulan":"豫剧"}
const TOKENS := {&"liang_zhu":"蝶纹书签", &"white_snake":"油纸伞", &"mulan":"织布梭"}
const SOUNDS := {&"liang_zhu":"书页响", &"white_snake":"伞上雨", &"mulan":"木梭声"}
const DIFFICULTIES := ["听戏","正板","加演"]
const CLASPS := {&"wardrobe":"回声扣", &"riverside":"走水鞋", &"silk":"护心绸", &"chime":"匣底铃", &"ribbon":"燕尾带"}
const EFFECTS := {&"wardrobe":"连续两拍出手，第二颗命中再响", &"riverside":"踩拍闪避添一颗石",
	&"silk":"每出戏挡一击", &"chime":"每出戏首次补石带一颗亮石", &"ribbon":"亮石命中刷新闪避"}
var order: Array[StringName] = []
var done := 0
var engaged := false
var seed_value := 0
var played_market := false
var blessings: Array[StringName] = []
var blessed_act := -1
var difficulty := 1
var hp := 4
var rounds: Array[bool] = [false,false]
var relic: StringName
var charm: StringName
const PRICES := {&"tea":2, &"stones":1, &"chest":3}
var coins := 3
var sold: Array[StringName] = []
var last_pay := 0
var messages := {}
var decisions := {}
var witness_ids := {}
var cadences := {}
var reported := 0
var conductor: StringName

func stage_grade() -> int:
	return clampi(done + difficulty - 1, 0, 2)

func beat_window(standard: float) -> float:
	return timing_for_grade(difficulty,standard)

static func timing_for_grade(grade: int, standard: float) -> float:
	return standard + [0.035,0.0,-0.018][grade]

func add_bright_stones(amount: int) -> void:
	for i in amount:
		if rounds.size() < 4:
			rounds.append(true)
		elif rounds.has(false):
			rounds[rounds.find(false)] = true

func begin(seed_for_run: int) -> void:
	seed_value = seed_for_run
	blessings.clear()
	blessed_act = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for_run
	order.assign(PLAYS)
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp

func offers() -> Array[StringName]:
	return order.slice(done, mini(done + 2, order.size()))

func blessing_offers() -> Array[StringName]:
	if not engaged or done >= PLAYS.size() or blessed_act == done:
		return []
	return Divine.draw_offers(seed_value,done,blessings)

func claim_blessing(id: StringName) -> bool:
	if id not in blessing_offers():
		return false
	blessings.append(id)
	blessed_act = done
	return true

func book(index: int) -> bool:
	if engaged or index < 0 or index >= offers().size():
		return false
	var selected := order[done + index]
	order[done + index] = order[done]
	order[done] = selected
	engaged = true
	return true

func prizes() -> Array[StringName]:
	if relic == &"":
		return [&"wardrobe", &"riverside"]
	var pool: Array[StringName] = [&"silk", &"chime", &"ribbon"]
	pool.erase(charm)
	var offset := posmod(seed_value + done, pool.size())
	return [pool[offset],pool[(offset + 1) % pool.size()]]

func buy(item: StringName, prize: StringName = &"") -> String:
	if engaged or done == PLAYS.size() or not PRICES.has(item):
		return "此刻没有开市"
	if sold.has(item):
		return "这件货本趟已经卖完了"
	if item == &"tea" and hp >= 4:
		return "气血已满，留着戏钱吧"
	if item == &"stones" and rounds.count(true) == 4:
		return "四格都是亮纹石了"
	if coins < PRICES[item]:
		return "戏钱不够，唱完一出再来"
	if item == &"chest" and prize not in prizes():
		return "先挑一件行头"
	coins -= PRICES[item]
	sold.append(item)
	match item:
		&"tea":
			var gained := mini(2, 4 - hp)
			hp += gained
			return "热茶下肚，补了%d格气血" % gained
		&"stones":
			add_bright_stones(2)
			return "亮纹石已经装进匣子"
		&"chest":
			if prize in [&"wardrobe", &"riverside"]:
				relic = prize
			else:
				charm = prize
			return "已系上" + str(CLASPS[prize])
	return ""

func close_play(unhurt: bool) -> void:
	if not engaged:
		return
	done += 1
	engaged = false
	last_pay = 3 if unhurt else 2
	coins += last_pay
	sold.clear()

func to_record() -> Dictionary:
	return {"order": PackedStringArray(order), "seed": seed_value, "done": done, "engaged": engaged,
		"blessings": PackedStringArray(blessings), "blessed_act": blessed_act,
		"hp": hp, "rounds": rounds.duplicate(), "relic": String(relic), "charm": String(charm), "played_market":played_market,
		"coins": coins, "sold": PackedStringArray(sold), "last_pay": last_pay, "messages":messages.duplicate(), "difficulty":difficulty,
		"decisions":decisions.duplicate(), "witness_ids":witness_ids.duplicate(), "cadences":cadences.duplicate(),
		"reported":reported, "conductor":String(conductor)}

func closing_voice() -> StringName:
	var shared := 0
	var led := 0
	for id in order:
		var key := String(id)
		if not decisions.has(key) or witness_ids.get(key,PackedStringArray()).is_empty(): continue
		match str(cadences.get(key,"")):
			"together": shared += 1
			"lead": led += 1
	if shared >= 2: return &"ribbon_girl"
	if led >= 2: return &"old_drummer"
	return &""

func restore(record: Variant) -> bool:
	if not record is Dictionary:
		return false
	var saved: Variant = record.get("order")
	if not saved is PackedStringArray or saved.size() != PLAYS.size():
		return false
	for id in PLAYS:
		if not saved.has(String(id)):
			return false
	var ammo: Variant = record.get("rounds")
	if not ammo is Array or ammo.size() > 4 or not ammo.all(func(v): return typeof(v) == TYPE_BOOL):
		return false
	order.assign(saved)
	done = clampi(int(record.get("done",0)), 0, order.size())
	engaged = bool(record.get("engaged",false)) and done < order.size()
	blessings.clear()
	var awarded: Variant = record.get("blessings",PackedStringArray())
	if awarded is PackedStringArray:
		for entry in awarded:
			var id := StringName(entry)
			if id in Divine.IDS and id not in blessings and blessings.size() < done + int(engaged):
				blessings.append(id)
	var last_eligible := done if engaged else done-1
	blessed_act = -1 if blessings.is_empty() else clampi(int(record.get("blessed_act",blessings.size()-1)), -1, last_eligible)
	seed_value = int(record.get("seed",0))
	played_market = bool(record.get("played_market",false))
	difficulty = clampi(int(record.get("difficulty",1)),0,2)
	hp = clampi(int(record.get("hp",4)),1,4)
	rounds.assign(ammo)
	relic = StringName(str(record.get("relic","")))
	charm = StringName(str(record.get("charm","")))
	if relic not in [&"riverside", &"wardrobe"]: relic = &""
	if charm not in [&"silk",&"chime",&"ribbon"]: charm = &""
	coins = clampi(int(record.get("coins",3)),0,14)
	last_pay = clampi(int(record.get("last_pay",0)),0,3)
	var sales: Variant = record.get("sold",PackedStringArray())
	if sales is PackedStringArray:
		for item in PRICES:
			if sales.has(String(item)):
				sold.append(item)
	var notes: Variant = record.get("messages",{})
	messages.clear()
	if notes is Dictionary:
		for id in PLAYS:
			var quote: Variant = notes.get(String(id))
			if quote is String and quote.length() <= 96:
				messages[String(id)] = quote
	decisions.clear()
	witness_ids.clear()
	cadences.clear()
	var endings: Variant = record.get("decisions",{})
	var witnesses: Variant = record.get("witness_ids",{})
	var playing_style: Variant = record.get("cadences",{})
	if endings is Dictionary:
		for id in order.slice(0,done):
			var line: Variant = endings.get(String(id))
			if line is String and not line.is_empty() and line.length() <= 96:
				decisions[String(id)] = line
				if witnesses is Dictionary and witnesses.get(String(id)) is PackedStringArray:
					var seen := PackedStringArray()
					for who: String in witnesses[String(id)]:
						if who in WITNESSES[id] and who not in seen: seen.append(who)
					witness_ids[String(id)] = seen
				if playing_style is Dictionary and str(playing_style.get(String(id),"")) in ["lead","together"]:
					cadences[String(id)] = str(playing_style[String(id)])
	reported = clampi(int(record.get("reported",done)),0,done)
	conductor = StringName(str(record.get("conductor","")))
	if done != PLAYS.size() or conductor not in [&"old_drummer",&"ribbon_girl"]: conductor = &""
	return true
