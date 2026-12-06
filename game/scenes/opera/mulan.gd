extends "res://scenes/opera/mulan_road.gd"
const CastName := preload("res://scenes/teahouse/cast_name.gd")
## The player carries the family letter across the ridge and past the camp patrol.
signal cue(text: String)
signal vitality_changed(title: String, current: int, total: int)
signal story(speaker: StringName, intent: String, line: String)
signal cleared

const HOME := Vector3(-3.0,0,4.25)
const MUSTER := Vector3(-0.4,0,2.1)
const SAFE_PASS := Vector3(-4.9,0,-2.6)
const FAST_PASS := Vector3(4.9,0,-2.6)
const POSTS := [Vector3(-5.45,0,-11.7),Vector3(5.3,0,-11.7),Vector3(0.1,0,-28.0),Vector3(-4.75,0,-20.5),Vector3(4.75,0,-20.5)]
const COMPANION_SIDE := Vector3(0.98,0,0)
const POST_NAMES := ["柳棚","风口","营门","西哨","东哨"]
const TARGET := preload("res://scenes/campaign/road_target.gd")
const SOLDIER := preload("res://scenes/teahouse/paper_walker.tscn")
const REARGUARD := preload("res://scenes/opera/mulan_rearguard.gd")
const NIGHT_WHARF := preload("res://scenes/opera/mulan_crossing.gd")

enum Phase { LETTER, RELAY, REARGUARD, CROSSING, HOMEWARD, DONE }
var phase := Phase.LETTER
var hero: CharacterBody3D
var running := false
var stops: Array[int] = []
var delivered := 0
var beat := 0
var gust_x := 0.0
var calm_until := -1
var wind := false
var flags: Array[Sprite3D] = []
var standards: Array[Label3D] = []
var stripe: MeshInstance3D
var gong: StaticBody3D
var gong_art: Sprite3D
var actor: Sprite3D
var shuttle: Sprite3D
var letter: Label3D
var forks: Array[Label3D] = []
var roadblocks: Array[CollisionShape3D] = []
var rails: Array[MeshInstance3D] = []
var tier := 0
var relay_beat := 0
var first_gust := true
var chosen_route: StringName
var escort_at := Vector3.ZERO
var camp_guard
var camp_awake := false
var patrol_time := 0.0
var camp_entry_side := 1
var latest_icon: StringName = &"letter"
var rearguard
var crossing
var greeted_father := false
var father: Sprite3D
var last_ground := Vector3(0,0.02,5)

func set_difficulty(slot: int) -> void:
	tier = clampi(slot,0,2)

func start(player: CharacterBody3D, variant: int) -> void:
	hero = player
	last_ground = hero.position
	camp_entry_side = -1 if posmod(variant,2)==0 else 1
	build_road()
	actor = _sprite(ART+"mulan.png",MUSTER+Vector3.UP*0.97,0.0194)
	CastName.mark_stage_actor(actor,&"mulan")
	actor.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	letter = _label("军帖",MUSTER+Vector3(1.08,1.28,0))
	shuttle = _sprite(ART+"shuttle.png",HOME+Vector3(0,1.05,0.12),0.025)
	shuttle.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	shuttle.hide()
	father = _sprite(ART+"hua_father.png",HOME+Vector3(-1.50,0.815,0.16),0.0163)
	CastName.mark_stage_actor(father,&"hua_father")
	father.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	father.hide()
	for side in [-1,1]:
		var pos := SAFE_PASS if side==-1 else FAST_PASS
		_post(pos.x,pos.z,1.62)
		forks.append(_label("柳棚 · 伴行" if side==-1 else "风口 · 急递",pos+Vector3.UP*2.08))
		var rail_at := Vector3(pos.x,0.85,pos.z-0.82)
		var rail := _box(rail_at,Vector3(5.3,0.46,0.28),WOOD,"timber")
		rail.hide()
		rails.append(rail)
		var block := _obstacle(rail_at,Vector3(5.3,2.4,0.32))
		block.disabled = true
		roadblocks.append(block)
	for i in POSTS.size():
		var post: Vector3 = POSTS[i]
		_post(post.x,post.z,2.1)
		var flag := _sprite(BANK+"opera_flags.png",post+Vector3(0,1.64,0.08),0.038)
		flag.modulate = Color("#917e83")
		flags.append(flag)
		standards.append(_label(POST_NAMES[i],post+Vector3.UP*2.6))
	stripe = _box(Vector3.ZERO,Vector3(2.3,0.04,11.3),"#e38d79","awning_cloth")
	stripe.hide()
	gong = TARGET.new()
	add_child(gong)
	gong.position = Vector3(4.55,1.9,-17.3)
	gong.fit(Vector3(1.55,1.55,0.34))
	gong.struck.connect(_still_wind)
	gong_art = _sprite("res://art/campaign/road/side_gong.png",gong.position,0.044)
	gong_art.hframes = 2
	_label("定风锣",gong.position+Vector3.UP*1.06)
	_exit_points = {&"letter": MUSTER}
	set_active(true)
	_hint("织机前按 E 接帖",&"letter")

func _hint(line: String, icon: StringName) -> void:
	latest_icon = icon
	cue.emit(line)

func set_active(value: bool) -> void:
	running = value and phase != Phase.DONE
	if is_instance_valid(rearguard): rearguard.set_active(running)
	if is_instance_valid(crossing): crossing.set_active(running)
	if is_instance_valid(camp_guard):
		camp_guard.set_active(running and camp_awake and beat > calm_until)

func _near(at: Vector3, dest: Vector3) -> bool:
	return Vector2(at.x-dest.x, at.z-dest.z).length() < 1.95

func _mark_next() -> void:
	for i in flags.size():
		var lit := phase == Phase.RELAY and not stops.is_empty() and stops[delivered] == i
		flags[i].modulate = Color.WHITE if lit else Color("#998993")
		standards[i].text = POST_NAMES[i] + (" · 接帖" if lit else "")
	if phase == Phase.RELAY and not stops.is_empty():
		var goal: int = stops[delivered]
		_exit_points = {&"relay": POSTS[goal]}
		var line := "到%s亮旗按 E 交帖" % POST_NAMES[goal]
		if chosen_route == &"escort" and delivered == 0:
			line = "伴木兰过柳棚，靠近她可避风；到亮旗按 E 交帖"
		_hint(line,&"letter")

func _choose_pass(escort: bool) -> void:
	chosen_route = &"escort" if escort else &"express"
	stops.assign([0,3,2] if escort else [1,4,2])
	if tier == 0: stops.remove_at(1)
	var other := 1 if escort else 0
	rails[other].show()
	roadblocks[other].set_deferred("disabled", false)
	for signpost in forks: signpost.hide()
	if escort:
		escort_at = SAFE_PASS + COMPANION_SIDE
		if Vector2(hero.position.x-escort_at.x,hero.position.z-escort_at.z).length()<0.8:
			escort_at = SAFE_PASS - COMPANION_SIDE
		actor.position = escort_at+Vector3.UP*0.97
		actor.add_to_group(&"relay_companion")
	else:
		actor.position = POSTS[2]+Vector3(1.42,0.97,0)
	vitality_changed.emit("军帖驿程",stops.size(),stops.size())
	_mark_next()
	if not escort: _hint("闪过朱带 · 敲锣停风四拍",&"gong")
	# The rear guard charges on the drummer's signal. Passing is always enough.
	camp_guard = SOLDIER.instantiate()
	add_child(camp_guard)
	camp_guard.position = Vector3(camp_entry_side*3.75,0.04,-24.2)
	camp_guard.setup(hero)
	camp_guard.set_active(false)
	camp_guard.action.connect(_guard_cue)

func _guard_cue(action: String) -> void:
	if phase == Phase.RELAY and action=="windup":
		_hint("纸军压肩，侧闪让开冲锋线",&"dodge")

func interact(at: Vector3) -> void:
	if not running: return
	match phase:
		Phase.LETTER:
			if _near(at,MUSTER):
				phase = Phase.RELAY
				letter.hide()
				_exit_points = {&"escort": SAFE_PASS, &"express": FAST_PASS}
				_hint("左走柳棚，右走风口　到路口按 E",&"fork")
				story.emit(&"mulan","leave_loom","军帖上写的是爹的名字，可他如今连织机都蹬不动了\n我替爹从军。走柳棚就同我作伴，走风口就劳你先递这封信")
		Phase.RELAY:
			if chosen_route == &"":
				if _near(at,SAFE_PASS): _choose_pass(true)
				elif _near(at,FAST_PASS): _choose_pass(false)
				return
			var post: Vector3 = POSTS[stops[delivered]]
			if not _near(at,post): return
			if _wind_reaches(at) and wind and not _sheltered(at):
				_hint("朱带在脚下，先侧闪或敲定风锣",&"dodge")
				return
			if chosen_route==&"escort" and not _near(actor.position,post):
				_hint("木兰正赶来，等她到旗边一同递帖",&"letter")
				return
			delivered += 1
			var remaining := stops.size()-delivered
			vitality_changed.emit("军帖驿程" if remaining>0 else "",remaining,stops.size() if remaining>0 else 0)
			if remaining > 0:
				_mark_next()
				return
			phase = Phase.REARGUARD
			wind = false
			stripe.hide()
			for rail in rails: rail.hide()
			for block in roadblocks: block.set_deferred("disabled", true)
			if is_instance_valid(camp_guard): camp_guard.queue_free()
			if actor.is_in_group(&"relay_companion"): actor.remove_from_group(&"relay_companion")
			_mark_next()
			open_valley_gate(0)
			rearguard=REARGUARD.new()
			add_child(rearguard)
			rearguard.objective.connect(_hint)
			rearguard.speak.connect(func(who, why, line):story.emit(who,why,line))
			rearguard.progress.connect(func(title, left, total):vitality_changed.emit(title,left,total))
			rearguard.resolved.connect(_night_wharf)
			rearguard.start(self,hero,tier,camp_entry_side)
			actor.position=rearguard.MESSENGER+Vector3(-1.7,0.97,0)
			_hint("出营门东口，到断车旁按 E 接人",&"letter")
			story.emit(&"mulan","letter_cut_off","报到是我一个人的差事，回去却不能少了同伴。听，东沟断车旁有人喊救命")
		Phase.REARGUARD:
			rearguard.interact(at)
		Phase.CROSSING:
			crossing.interact(at)
		Phase.HOMEWARD:
			if _near(at,HOME):
				if not greeted_father:
					greeted_father=true
					_hint("花父身旁按 E 接木梭",&"shuttle")
					var news := "木兰说你一路护着传令兵，他的家书也到啦" if rearguard.route==&"escort" else "木兰说东沟的旗被你打落了，伤兵的船也回来了"
					story.emit(&"hua_father","hear_steps",news+"\n好，把梭子拿来，听听家里的响声")
					return
				phase = Phase.DONE
				_exit_points.clear()
				set_active(false)
				cleared.emit()

func _night_wharf() -> void:
	night_falls()
	phase=Phase.CROSSING
	open_valley_gate(1)
	crossing=NIGHT_WHARF.new()
	add_child(crossing)
	crossing.objective.connect(_hint)
	crossing.progress.connect(func(title,left,total):vitality_changed.emit(title,left,total))
	crossing.completed.connect(_return_home)
	crossing.start(self,hero,tier,camp_entry_side,rearguard.route)

func _return_home() -> void:
	phase=Phase.HOMEWARD
	last_ground = hero.position
	actor.position=HOME+Vector3(1.25,0.97,0)
	father.show()
	shuttle.show()
	_exit_points={&"shuttle":HOME}
	_hint("沿桥头窄道回花家，按 E 找花父",&"shuttle")

func stage_memory() -> String:
	return rearguard.memory if is_instance_valid(rearguard) else ""

func stage_witnesses() -> PackedStringArray:
	return PackedStringArray(["mulan"]) if greeted_father and not stage_memory().is_empty() else PackedStringArray()

func stage_cadence() -> StringName:
	if stage_memory().is_empty(): return &""
	return &"together" if rearguard.route==&"escort" else &"lead"

func get_exit_points() -> Dictionary:
	if phase==Phase.REARGUARD and is_instance_valid(rearguard):return rearguard.points()
	if phase==Phase.CROSSING and is_instance_valid(crossing):return crossing.points()
	return super.get_exit_points()

func minimap_focus_rect() -> Rect2:
	if phase==Phase.CROSSING and is_instance_valid(crossing) and crossing.step==crossing.Step.ARENA and crossing.elite.entered:
		return Rect2(55.0,9.0,32.4,24.0)
	return Rect2()

func _sheltered(at: Vector3) -> bool:
	return chosen_route==&"escort" and (_near(at,actor.position) or (at.x<-3.3 and at.z<=-8.0 and at.z>=-13.4))

func _wind_reaches(at: Vector3) -> bool:
	return absf(at.x-gust_x)<1.15 and absf(at.z-stripe.position.z)<5.65

func _still_wind(_on_beat: bool, _charged: bool) -> void:
	if not running or phase!=Phase.RELAY or chosen_route==&"": return
	wind = false
	stripe.hide()
	gong_art.frame = 1
	calm_until = beat+4
	if is_instance_valid(camp_guard): camp_guard.set_active(false)
	_hint("锣声停风四拍，趁隙递帖",&"gong")

func _physics_process(delta: float) -> void:
	if not running: return
	if phase != Phase.CROSSING:
		if hero.is_on_floor() and hero.position.y > -0.08:
			last_ground = hero.position
		elif hero.position.y < -1.3:
			hero.position = last_ground + Vector3.UP * 0.06
			hero.velocity = Vector3.ZERO
			_hint("踩稳栈板再走", &"boat")
	if phase != Phase.RELAY: return
	if is_instance_valid(camp_guard) and not camp_awake:
		patrol_time += delta
		camp_guard.position.x = camp_entry_side * cos(patrol_time * 0.74) * 3.75
		camp_guard.puppet.frame = int(patrol_time * 3.5) % 2
	if chosen_route==&"escort":
		CastName.walk_to(actor, escort_at+Vector3.UP*0.97, 4.5*delta)

func on_beat(index: int) -> void:
	if running and phase==Phase.CROSSING:
		crossing.on_beat(index)
		return
	if running and phase==Phase.REARGUARD:
		rearguard.on_beat(index)
		return
	if not running or phase!=Phase.RELAY or chosen_route==&"": return
	beat = index
	if chosen_route==&"escort":
		var foot := Vector3(actor.position.x,0,actor.position.z)
		var goal: Vector3 = POSTS[stops[delivered]] + COMPANION_SIDE
		if stops[delivered]==2 and foot.z > -23.59:
			# Stay on the west path past the ridge and its gateposts before turning in.
			goal = Vector3(-3.95,0,-23.6)
		escort_at = foot.move_toward(goal,1.65)
	if is_instance_valid(camp_guard):
		if hero.position.z < -19.65: camp_awake = true
		var awake := running and camp_awake and beat>calm_until
		if camp_guard.active != awake: camp_guard.set_active(awake)
		camp_guard.on_beat(index)
	if index<=calm_until: return
	gong_art.frame = 0
	relay_beat += 1
	var cycle := 8-tier
	var tick := posmod(relay_beat,cycle)
	if tick==1:
		gust_x = hero.position.x
		stripe.position = Vector3(gust_x,0.037,hero.position.z)
		stripe.show()
		wind = false
		_hint("这阵只试风，走出朱带" if first_gust and tier==0 else "朱带起风，侧闪或敲定风锣",&"dodge")
	elif tick==5-tier and stripe.visible:
		wind = true
		if (not first_gust or tier>0) and _wind_reaches(hero.position) and not _sheltered(hero.position):
			hero.take_hit(1)
		first_gust = false
	elif tick==0:
		wind = false
		stripe.hide()
		_mark_next()
