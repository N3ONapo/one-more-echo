extends "res://scenes/campaign/room_world.gd"
const Elite := preload("res://scenes/opera/farewell_elite.gd")
const Court := preload("res://scenes/opera/farewell_court.gd")
var elite: Elite
var arena: Court
var inside_court := false
var court_finished := false
const CastName := preload("res://scenes/teahouse/cast_name.gd")
## A continuous trip from the study desks through the bamboo grove or the crooked bridge.
signal cue(text: String)
signal vitality_changed(title: String, current: int, total: int)
signal story(speaker: StringName, intent: String, line: String)
signal cleared

const Road := preload("res://scenes/opera/farewell_road.gd")
const Letters := preload("res://scenes/opera/farewell_letters.gd")
const Target := preload("res://scenes/campaign/road_target.gd")
const Shadow := preload("res://scenes/teahouse/paper_walker.tscn")
const LAMPS := preload("res://art/opera/liang_zhu/paired_lamps.png")
const WINGS := preload("res://art/opera/liang_zhu/bookmark_butterflies.png")
const BOOKMARK := preload("res://art/opera/liang_zhu/lost_bookmark.png")
const CLASSMATES := preload("res://art/opera/liang_zhu/classmates.png")
const ROLL := Vector3(0,0,1.8)
const LONG_WALK := Vector3(-6.4,0,-1.2)
const STONE_BRIDGE := Vector3(6.4,0,-1.2)
const CROSSINGS := [Vector3(-6.4,0,-18.1),Vector3(6.4,0,-18.1)]
const MUSIC_STONE := Vector3(0,0,-100.5)
const LAMP_NAMES := ["青竹灯","杏花灯"]
enum Phase { SCHOOL, FORK, ROAD, ANSWER, LETTERS, BOOK, FLIGHT, DONE }
var phase := Phase.SCHOOL
var actor: CharacterBody3D
var road: Road
var letters: Letters
var running := false
var stone_route := false
var difficulty := 0
var steps: Array[int] = []
var answered := 0
var next_slot := -1
var last_beat := 0
var shining := 0.0
var flight_time := 0.0
var first_lamp := 0
var fixtures: Array[StaticBody3D] = []
var lights: Array[Sprite3D] = []
var plaques: Array[Label3D] = []
var air: Array[Sprite3D] = []
var classmates: Array[Sprite3D] = []
var walkers: Array[CharacterBody3D] = []
var bookmark: Sprite3D
var written: Label3D
var latest_icon: StringName = &"letter"

func set_difficulty(value: int) -> void:
	difficulty = clampi(value,0,2)

func start(player: CharacterBody3D, variant: int) -> void:
	actor = player
	actor.in_combat = false
	first_lamp = posmod(variant,2)
	road = Road.new()
	add_child(road)
	road.build()
	_dress_destinations()
	letters = Letters.new()
	add_child(letters)
	letters.setup(road,actor,difficulty)
	letters.cue.connect(_letter_cue)
	letters.story.connect(_letter_story)
	letters.danger.connect(func(title: String, hp: int, cap: int): vitality_changed.emit(title,hp,cap))
	letters.delivered.connect(_letter_delivered)
	_mark(&"book",ROLL)
	set_active(true)
	cue.emit("书院门口按 E 辞行")

func _dress_destinations() -> void:
	for i in 2:
		var side := -1 if i==0 else 1
		var at := Vector3(side*3.0,1.96,-25.3)
		road._post(at.x,-25.6,3.35,TEAL if i==0 else RED)
		var target := Target.new()
		target.position = at
		target.fit(Vector3(1.28,1.52,0.44))
		target.struck.connect(_answer.bind(i))
		target.collision_layer = 0
		add_child(target)
		fixtures.append(target)
		var lamp := _billboard(LAMPS,at,0.037,4)
		lamp.frame = i*2
		lights.append(lamp)
		plaques.append(road.put_placard(LAMP_NAMES[i],at+Vector3(0,-1.07,0.12),0.019))
		var person := _billboard(CLASSMATES,ROLL+Vector3(side*1.28,1.04,-0.85),0.0208,2)
		person.frame = i
		CastName.mark_stage_actor(person,&"liang" if i==0 else &"zhu")
		classmates.append(person)
		var butterfly := _billboard(WINGS,MUSIC_STONE+Vector3.UP*1.22,0.035,4,2)
		butterfly.frame = i*4
		butterfly.hide()
		air.append(butterfly)
	road._box(MUSIC_STONE+Vector3.UP*0.33,Vector3(1.12,0.66,0.76),STONE,"flagstones")
	road._obstacle(MUSIC_STONE+Vector3.UP*0.33,Vector3(1.12,0.66,0.76))
	bookmark = _billboard(BOOKMARK,MUSIC_STONE+Vector3.UP*1.03,0.027)
	bookmark.hide()
	written = road.put_placard("相送长亭",Vector3(0,3.65,-103.8),0.033)

func set_active(value: bool) -> void:
	running = value and phase != Phase.DONE
	set_process(running)
	for shadow in walkers:
		shadow.set_active(running)
	if letters: letters.set_active(running)
	if is_instance_valid(elite): elite.set_active(running)

func get_exit_points() -> Dictionary:
	if phase!=Phase.LETTERS: return super.get_exit_points()
	var points := {}
	for id in letters.marks: points[id] = to_global(letters.marks[id])
	return points

func stage_memory() -> String:
	return letters.memory if letters else ""

func stage_witnesses() -> PackedStringArray:
	if stage_memory().is_empty(): return PackedStringArray()
	return PackedStringArray(["zhu","liang"]) if letters.direct else PackedStringArray(["liang"])

func stage_cadence() -> StringName:
	if stage_memory().is_empty(): return &""
	return &"lead" if letters.direct else &"together"

func _letter_cue(line: String, icon: StringName) -> void:
	latest_icon=icon
	cue.emit(line)

func _mark(id: StringName, at: Vector3) -> void:
	_exit_points.clear()
	_exit_points[id] = at

func _near(at: Vector3, spot: Vector3, radius := 1.95) -> bool:
	return Vector2(at.x-spot.x, at.z-spot.z).length() <= radius

func interact(at: Vector3) -> bool:
	if not running: return false
	match phase:
		Phase.SCHOOL:
			if _near(at,ROLL):
				phase = Phase.FORK
				latest_icon = &"fork"
				_exit_points = {&"long_walk":LONG_WALK,&"stone_bridge":STONE_BRIDGE}
				cue.emit("左走竹径　·　右过石桥　[E] 选路")
				story.emit(&"zhu","leave_academy","梁兄，我就要回家了。你再送我一程，好么？\n路过池塘，我还想同你看看那对鸳鸯")
				return true
		Phase.FORK:
			if _near(at,LONG_WALK) or _near(at,STONE_BRIDGE):
				_choose(_near(at,STONE_BRIDGE))
				return true
		Phase.ROAD:
			if _near(at,CROSSINGS[int(stone_route)]):
				if stone_route and not walkers.is_empty():
					cue.emit("石桥还有纸媒　·　打散后取亮石")
				else:
					_enter_lights()
				return true
		Phase.LETTERS:
			return letters.interact(at)
		Phase.BOOK:
			if inside_court:
				if is_instance_valid(elite) and elite.defeated and _near(at,arena.to_global(Court.EXIT)):
					_leave_court()
					return true
				return false
			if _near(at,MUSIC_STONE):
				if not court_finished:
					_enter_court()
					return true
				phase = Phase.FLIGHT
				flight_time = 0.0
				written.text = "化蝶"
				_exit_points.clear()
				cue.emit("双蝶出亭")
				return true
	return false

func _enter_court() -> void:
	arena=Court.new()
	add_child(arena)
	arena.build()
	inside_court=true
	bookmark.hide()
	written.hide()
	actor.position=arena.to_global(Court.START)+Vector3.UP*0.08
	actor.velocity=Vector3.ZERO
	actor.rotation.y=0
	actor.camera.rotation.x=0
	_exit_points={&"crossing":arena.to_global(Court.GATE)}
	_letter_cue("双笺长庭　·　穿过绣门入场",&"fork")

func minimap_focus_rect() -> Rect2:
	return Rect2(Court.ORIGIN.x-12,Court.ORIGIN.z-10,24,20) if inside_court else Rect2()

func _meet_matchmaker() -> void:
	elite=Elite.new()
	arena.add_child(elite)
	elite.cue.connect(_letter_cue)
	elite.progress.connect(func(title: String, left: int, total: int):
		vitality_changed.emit(title,left,total)
		arena.light_gallery(left,letters.direct))
	elite.retired.connect(_release_bookmark)
	actor.in_combat=true
	_exit_points={&"paired_lamps":arena.to_global(Court.MASTER)}
	elite.start(actor,Court.MASTER,difficulty,letters.direct,first_lamp)

func _release_bookmark() -> void:
	arena.open_exit()
	_exit_points={&"bookmark":arena.to_global(Court.EXIT)}
	_letter_cue("红线解开　·　穿庭到归亭门 [E]",&"letter")

func _leave_court() -> void:
	inside_court=false
	court_finished=true
	remove_child(arena)
	arena.queue_free()
	arena=null
	elite=null
	actor.in_combat=false
	actor.position=MUSIC_STONE+Vector3(0,0.08,1.68)
	actor.velocity=Vector3.ZERO
	actor.rotation.y=0
	actor.camera.rotation.x=0
	bookmark.show()
	written.text="拾签化蝶"
	written.show()
	_exit_points={&"bookmark":MUSIC_STONE}
	_letter_cue("戏签回到石上，按 E 拾签",&"letter")

func _choose(fast: bool) -> void:
	stone_route = fast
	phase = Phase.ROAD
	actor.in_combat = true
	road.open_gate("start%d" % int(fast))
	_mark(&"crossing",CROSSINGS[int(fast)])
	latest_icon = &"dodge"
	var spots := [Vector3(6.55,0.03,-8.25),Vector3(8.8,0.03,-13.95)] if fast else [Vector3(-6.85,0.03,-10.10),Vector3(-8.0,0.03,-14.2)]
	var count := 1 + int(difficulty==2 or (fast and difficulty==1))
	for i in count:
		var shadow = Shadow.instantiate()
		add_child(shadow)
		shadow.position = spots[i]
		shadow.setup(actor)
		shadow.puppet.texture = preload("res://art/opera/liang_zhu/matchmaker.png")
		shadow.puppet.pixel_size = 0.034
		shadow.puppet.position.y = 1.04
		shadow.hp = 1 if difficulty == 0 else 2
		shadow.defeated.connect(_shadow_gone.bind(shadow))
		walkers.append(shadow)
	_display_road()
	story.emit(&"zhu","stone_reflection" if fast else "pavilion_farewell",
		"梁兄，桥上那团影子总挡着路。打散它，看看水里映的谁？" if fast else
		"梁兄，绕过竹影，陪我再走一亭吧。我把要说的话夹在了书签里")

func _display_road() -> void:
	vitality_changed.emit("拦路纸媒",walkers.size(),2 if difficulty==2 or (stone_route and difficulty==1) else 1)
	cue.emit("打散纸媒 · 桥尾 E 取石" if stone_route else "陪走竹径 · 尽头按 E")

func _shadow_gone(shadow: CharacterBody3D) -> void:
	walkers.erase(shadow)
	_display_road()
	if walkers.is_empty():
		vitality_changed.emit("",0,0)
		cue.emit("前路已开　·　桥尾按 E" if stone_route else "竹影散了　·　往前按 E 过亭门")

func _enter_lights() -> void:
	for shadow in walkers:
		shadow.set_active(false)
		shadow.hide()
		shadow.collision_layer = 0
		shadow.queue_free()
	walkers.clear()
	if stone_route:
		if actor.rounds.size() < actor.CAPACITY:
			actor.rounds.append(true)
		elif actor.rounds.has(false):
			actor.rounds[actor.rounds.find(false)] = true
		actor.weapon_changed.emit()
		actor.feedback.emit("charged")
	road.open_gate("end%d" % int(stone_route))
	phase = Phase.ANSWER
	latest_icon = &"lantern"
	_mark(&"paired_lamps",Vector3(0,0,-23.0))
	for body in fixtures: body.collision_layer = 4
	for i in 2:
		classmates[i].position = Letters.DESKS[i]+Vector3(0,1.04,-1.56)
	for note: int in [3,4,6][difficulty]:
		var change: int = note % 2 if stone_route else floori(note/2.0) % 2
		steps.append(first_lamp if change==0 else 1-first_lamp)
	_show_phrase()

func _billboard(tex: Texture2D, at: Vector3, pitch: float, cols := 1, rows := 1) -> Sprite3D:
	var pic := Sprite3D.new()
	pic.texture = tex
	pic.hframes = cols
	pic.vframes = rows
	pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pic.pixel_size = pitch
	pic.position = at
	add_child(pic)
	return pic

func _show_phrase() -> void:
	var want := steps[answered]
	for i in 2:
		lights[i].frame = i*2 + int(i==want)
		plaques[i].text = ("◆ " if i==want else "") + LAMP_NAMES[i]
	vitality_changed.emit("十八相送 · 回声", steps.size()-answered, steps.size())
	if difficulty == 0 and answered == 0:
		cue.emit("左键　打亮起的%s" % LAMP_NAMES[want])
	else:
		var timing := "跟拍点左键" if stone_route else "跟拍点左键，亮石也行"
		cue.emit("%s　·　%s" % [LAMP_NAMES[want],timing])

func _answer(on_beat: bool, charged: bool, index: int) -> void:
	if not running or phase != Phase.ANSWER:
		return
	if actor.position.z > -19.8:
		cue.emit("走近双灯，对准亮灯点左键")
		return
	var slot := last_beat
	var clock: Node = actor.get("beat_clock")
	if is_instance_valid(clock):
		slot = int(clock.call("beat_slot"))
	if slot == next_slot:
		return
	if index != steps[answered]:
		cue.emit("听亮的那一盏　这句应" + LAMP_NAMES[steps[answered]])
		return
	var demonstration := difficulty == 0 and answered == 0
	if not demonstration and not on_beat and not (charged and not stone_route):
		cue.emit("再听一次梆子　拍上敲" + LAMP_NAMES[index])
		return
	next_slot = slot
	answered += 1
	if answered < steps.size():
		_show_phrase()
		return
	phase = Phase.LETTERS
	latest_icon = &"letter"
	for i in 2:
		fixtures[i].collision_layer = 0
		lights[i].frame = i*2+1
		plaques[i].text = LAMP_NAMES[i]
	road.open_gate("pavilion")
	vitality_changed.emit("",0,0)
	letters.offer()

func _letter_story(who: StringName, intent: String, line: String) -> void:
	if intent=="leave_village":
		var pupil := int(who==&"zhu")
		var spot: Vector3 = letters.village.destination()
		var side := -1.60 if pupil else 1.60
		var offset := Vector3(side,1.04,-0.65)
		if Vector2(actor.position.x-spot.x-side,actor.position.z-spot.z-offset.z).length()<0.8:
			offset.x = -side
		classmates[pupil].position = spot + offset
	story.emit(who,intent,line)

func _letter_delivered() -> void:
	phase = Phase.BOOK
	latest_icon = &"letter"
	bookmark.show()
	written.text = "双笺长庭"
	_exit_points.clear()
	_exit_points[&"bookmark"] = MUSIC_STONE
	cue.emit("纸媒扣签　·　长亭石 [E] 入双笺长庭")

func on_beat(index: int) -> void:
	if not running:
		return
	last_beat = index
	if is_instance_valid(elite): elite.on_beat()
	for shadow in walkers:
		shadow.on_beat(index)
	if phase==Phase.LETTERS: letters.on_beat(index)
	if phase==Phase.LETTERS and letters.step==letters.Step.CARRY and actor.position.z < -76.0:
		for i in 2:
			classmates[i].position=Letters.RECIPIENTS[i]+Vector3(0,1.04,-0.65)
	if phase == Phase.ANSWER:
		shining = 0.19

func _process(delta: float) -> void:
	if not running: return
	if inside_court:
		if arena.to_local(actor.global_position).y < -1.4:
			actor.global_position=arena.to_global(Court.START)+Vector3.UP*0.08
			actor.velocity=Vector3.ZERO
		if not is_instance_valid(elite) and arena.in_ring(actor.global_position):
			_meet_matchmaker()
	if phase==Phase.LETTERS and letters.step==letters.Step.CARRY and actor.position.z < -76.0:
		for i in 2:
			classmates[i].position=Letters.RECIPIENTS[i]+Vector3(0,1.04,-0.65)
	if phase == Phase.ANSWER:
		shining = maxf(0.0,shining-delta)
		for i in 2:
			lights[i].scale = Vector3.ONE * (1.0+shining*0.95 if i==steps[answered] else 1.0)
	elif phase == Phase.FLIGHT:
		flight_time += delta
		bookmark.position.y = MUSIC_STONE.y+1.03+minf(flight_time,0.55)*0.88
		bookmark.rotation.z = sin(flight_time*5.0)*0.13
		if flight_time >= 0.48:
			bookmark.hide()
			for student in classmates:
				student.hide()
			var t := flight_time-0.48
			for i in 2:
				var side := -1.0 if i==0 else 1.0
				var butterfly := air[i]
				butterfly.show()
				butterfly.frame = i*4 + posmod(floori(t*9.0)+2*i,4)
				butterfly.position = MUSIC_STONE + Vector3(side*(sin(t*2.2)*0.54+t*0.48),1.5+t*0.78+sin(t*3.8+i)*0.15,-t*0.77)
				butterfly.rotation.z = side*sin(t*2.1)*0.21
		if flight_time >= 3.8:
			phase = Phase.DONE
			set_active(false)
			cleared.emit()
