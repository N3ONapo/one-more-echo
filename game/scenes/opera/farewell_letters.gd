extends Node3D
## The same farewell can be told as a riddle or spoken in Ying-tai's own voice.
signal cue(text: String, icon: StringName)
signal story(speaker: StringName, intent: String, line: String)
signal danger(title: String, current: int, total: int)
signal delivered
signal letter_stowed(frame: int)

const Road := preload("res://scenes/opera/farewell_road.gd")
const Villages := preload("res://scenes/opera/letter_villages.gd")
const Shadow := preload("res://scenes/teahouse/paper_walker.tscn")
const Props := preload("res://art/opera/liang_zhu/letter_props.png")
const DESKS := [Vector3(-3.45,0,-31.8), Vector3(3.45,0,-31.8)]
const DUCKS := Vector3(-9.30,0,-41.15)
const LONE_BIRD := Vector3(-3.45,0,-42.6)
const SEAL := Vector3(8.35,0,-44.1)
const RECIPIENTS := [Vector3(-3.45,0,-98.25), Vector3(3.45,0,-98.25)]
enum Step { HIDDEN, CHOOSE, SIGN, VILLAGE, CARRY, FINISHED }

var step := Step.HIDDEN
var direct := false
var guard_engaged := false
var memory := ""
var marks := {}
var guards: Array[CharacterBody3D] = []
var road: Road
var actor: CharacterBody3D
var difficulty: int
var active := false
var guard_count := 0
var guarding_ink := false
var props: Array[Sprite3D] = []
var placards: Array[Label3D] = []
var village: Villages

func setup(set_world: Road, hero: CharacterBody3D, grade: int) -> void:
	road = set_world
	actor = hero
	difficulty = grade
	_station(DESKS[0],0,"素笺 · 借诗　回1气血")
	_station(DESKS[1],1,"朱笺 · 直说　添1亮石")
	_station(DUCKS,2,"鸳鸯印")
	_station(LONE_BIRD,3,"孤雁印")
	_station(SEAL,4,"被扣的朱印")
	for prop in props: prop.hide()
	for plaque in placards: plaque.hide()

func _station(at: Vector3, shape: int, label: String) -> void:
	road._box(at+Vector3.UP*0.66,Vector3(1.28,0.20,0.85),"#a38b77","flagstones")
	road._box(at+Vector3.UP*0.30,Vector3(0.72,0.60,0.54),"#766f6b","flagstones")
	road._obstacle(at+Vector3.UP*0.38,Vector3(1.28,0.76,0.85))
	props.append(_paper(self,at+Vector3.UP*1.11,0.032,shape))
	placards.append(road.put_placard(label,at+Vector3.UP*1.90,0.020))

func _paper(parent: Node3D, at: Vector3, pitch: float, frame: int) -> Sprite3D:
	var pic := Sprite3D.new()
	pic.texture = Props
	pic.hframes = 6
	pic.frame = frame
	pic.position = at
	pic.pixel_size = pitch
	pic.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	parent.add_child(pic)
	return pic

func offer() -> void:
	step = Step.CHOOSE
	for i in 2:
		props[i].show()
		placards[i].show()
	marks = {&"poem":DESKS[0], &"confession":DESKS[1]}
	cue.emit("石几上取一封笺 [E]",&"fork")
	story.emit(&"liang","letters_at_table","祝家来人催她回去。一路的并蒂花、成双鸟，她到底想说什么？")

func set_active(value: bool) -> void:
	active = value
	for guard in guards: guard.set_active(value)
	if village: village.active=value

func on_beat(index: int) -> void:
	if active:
		if guarding_ink and actor.position.z <= -37.0:
			guarding_ink = false
			for guard in guards: guard.set_physics_process(true)
		for guard in guards: guard.on_beat(index)
		if step==Step.VILLAGE: village.on_beat(index)

func _near(at: Vector3, target: Vector3) -> bool:
	return Vector2(at.x-target.x,at.z-target.z).length()<=1.80

func interact(at: Vector3) -> bool:
	if not active: return false
	match step:
		Step.CHOOSE:
			for i in 2:
				if _near(at,DESKS[i]):
					_take_letter(i==1)
					return true
		Step.SIGN:
			if direct and _near(at,SEAL):
				if guards.is_empty(): _stamp()
				else: cue.emit("纸媒扣着朱印 · 击退它",&"stone")
				return true
			if not direct:
				if _near(at,LONE_BIRD):
					cue.emit("一只孤雁 · 再找成双的鸟",&"letter")
					return true
				if _near(at,DUCKS):
					if _ink_clear(): _stamp()
					else: cue.emit("纸媒守着印 · 引它扑空或打散",&"dodge")
					return true
		Step.VILLAGE:
			return village.interact(at)
		Step.CARRY:
			if _near(at,RECIPIENTS[int(direct)]):
				_hand_over()
				return true
	return false

func _take_letter(plain: bool) -> void:
	direct = plain
	step = Step.SIGN
	for i in 2:
		props[i].hide()
		placards[i].hide()
	road.open_gate("letter%d"%int(direct))
	letter_stowed.emit(int(direct))
	if direct:
		props[4].show()
		placards[4].show()
		marks = {&"seal":SEAL}
	else:
		for i in [2,3]:
			props[i].show()
			placards[i].show()
		marks = {&"ink":DUCKS, &"inkstone":LONE_BIRD}
	guard_count = 1 + int(direct and difficulty==2)
	guarding_ink = not direct
	for i in guard_count:
		var guard := Shadow.instantiate() as CharacterBody3D
		add_child(guard)
		guard.position = (Vector3(6.5,0.05,-39.1) if direct else Vector3(-7.25,0.05,-39.8)) + Vector3(1.8*i,0,-3.8*i)
		guard.setup(actor)
		guard.puppet.texture = preload("res://art/opera/liang_zhu/matchmaker.png")
		guard.puppet.pixel_size = 0.034
		guard.puppet.position.y = 1.04
		# The keeper guards the inkstone until someone enters its wider court.
		guard.set_physics_process(not guarding_ink)
		guard.hp = 1 if difficulty==0 else 2
		guard.action.connect(_guard_action)
		guard.defeated.connect(_guard_gone.bind(guard))
		guards.append(guard)
	danger.emit("扣印纸媒" if direct else "拦信纸媒",guards.size(),guard_count)
	if direct:
		cue.emit("击退纸媒 · 到红台取朱印 [E]",&"stone")
		story.emit(&"zhu","claim_seal","这一次我来开口。纸媒把我的朱印扣下了，帮我取回来。")
	else:
		cue.emit("避纸媒 · 找成双的鸟拓印 [E]",&"dodge")
		story.emit(&"zhu","poem_imprint","别替我说破。印上那一对水鸟，梁兄见了自然明白。")

func _guard_action(action: String) -> void:
	if step!=Step.SIGN: return
	if action in ["charge","crash","interrupted"]:
		guard_engaged = true
	if action=="windup": cue.emit("纸媒压肩 · 侧闪或先出手",&"dodge")

func _guard_gone(guard: CharacterBody3D) -> void:
	guards.erase(guard)
	guard_engaged = true
	danger.emit("拦信纸媒" if not guards.is_empty() else "",guards.size(),guard_count if not guards.is_empty() else 0)
	if step==Step.SIGN and guards.is_empty():
		cue.emit("到红台取朱印 [E]" if direct else "找成双的鸟拓印 [E]",&"letter")

func _ink_clear() -> bool:
	if not guard_engaged: return false
	for guard in guards:
		if _near(guard.global_position,DUCKS) and guard.state!=guard.State.STUNNED:
			return false
	return true

func _stamp() -> void:
	step = Step.VILLAGE
	road.open_gate("reading%d"%int(direct))
	letter_stowed.emit(1 if direct else 5)
	var mark := 4 if direct else 2
	props[mark].hide()
	for i in [2,3,4]: placards[i].hide()
	for guard in guards:
		guard.set_active(false)
		guard.collision_layer=0
		guard.hide()
		guard.queue_free()
	guards.clear()
	danger.emit("",0,0)
	village=Villages.new()
	add_child(village)
	village.setup(road,actor,difficulty,direct)
	village.active=active
	village.hint.connect(func(line: String, icon: StringName): cue.emit(line,icon))
	village.released.connect(_leave_village)
	marks={&"wedding" if direct else &"calling_card":village.destination()}
	cue.emit("翻山到祝庄 · 打落喜幡两道结" if direct else "翻山到梁家书斋 · 按 E 取山伯的名帖",&"stone" if direct else &"letter")

func _leave_village() -> void:
	step = Step.CARRY
	road.open_gate("village%d"%int(direct))
	marks = {&"reader":RECIPIENTS[int(direct)]}
	cue.emit("过花田赴长亭 · 朱笺交英台 [E]" if direct else "过花田赴长亭 · 诗笺交山伯 [E]",&"letter")
	story.emit(&"zhu" if direct else &"liang","leave_village",
		"喜幡落了，我能走出这道门了。花田那头有座长亭，带上信，到那里听我说。" if direct else
		"名帖背后写着：十八里相送，有一亭未别。拿着帖子到花田，我等你和英台。")

func _hand_over() -> void:
	step = Step.FINISHED
	letter_stowed.emit(-1)
	marks.clear()
	if direct:
		memory = "英台亲口告诉山伯，她就是信里的九妹"
		if actor.rounds.size()<actor.CAPACITY: actor.rounds.append(true)
		elif actor.rounds.has(false): actor.rounds[actor.rounds.find(false)]=true
		actor.weapon_changed.emit()
		actor.feedback.emit("charged")
	else:
		memory = "山伯读懂了鸳鸯诗，收下英台的心意"
		actor.restore_health(1)
	delivered.emit()
	if direct:
		story.emit(&"zhu","letter_confession","梁兄，你要娶的九妹，就是眼前人。这句话，我总算自己说了。")
	else:
		story.emit(&"liang","letter_poem","一对鸳鸯，一双同窗。原来你早把名字写进了这首诗。")

