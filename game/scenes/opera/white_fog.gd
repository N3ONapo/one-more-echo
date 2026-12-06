extends Node3D
## Two banks of the same fog crossing. On the west bank the skiff follows lit
## navigation lamps. On the east bank the bell spirits sound the shoals.
signal cue(icon: StringName, words: String)
signal finished

const SHADOW := preload("res://scenes/opera/water_shadow.gd")
const BELL := preload("res://scenes/opera/bell_spirit.gd")
const BANK := "res://art/river_pavilion/"
const GUIDE_GATE := Vector3(-5.25,0,-38.2)
const BELL_GATE := Vector3(5.25,0,-38.2)
const GUIDE_END := Vector3(-5.25,0,-69.4)
const BELL_END := Vector3(5.25,0,-69.4)
const LAMP_POINTS: Array[Vector3] = [Vector3(-5.3,0,-46.3),Vector3(-9.05,0,-55.5),Vector3(-5.3,0,-64.6)]
const CHANNEL: Array[Vector3] = [Vector3(-5.3,0,-46.3),Vector3(-5.3,0,-49.4),Vector3(-9.05,0,-49.4),
	Vector3(-9.05,0,-55.5),Vector3(-9.05,0,-60.8),Vector3(-5.3,0,-60.8),Vector3(-5.3,0,-64.6),GUIDE_END]
const WATERWAY: Array[Vector3] = [Vector3(-2.45,-0.18,-46.3),Vector3(-2.45,-0.18,-52.1),Vector3(-6.4,-0.18,-52.1),
	Vector3(-6.4,-0.18,-55.5),Vector3(-6.4,-0.18,-58.4),Vector3(-2.45,-0.18,-58.4),Vector3(-2.45,-0.18,-64.6),Vector3(-2.45,-0.18,-66.5)]
const NEED_LIGHT := [0,1,1,1,2,2,2,3]
const BELL_POINTS: Array[Vector3] = [Vector3(7.15,0,-49.2),Vector3(3.1,0,-61.2)]
var stage
var hero: CharacterBody3D
var grade: int
var route: StringName
var resolved := false
var active := false
var lit := 0
var rung := 0
var leg := 0
var snagged := false
var skiff: Node3D
var torch: Sprite3D
var lamps: Array[Sprite3D] = []
var bells: Array[StaticBody3D] = []
var hunters: Array[StaticBody3D] = []
var gates: Array[CollisionShape3D] = []
var rails: Array[MeshInstance3D] = []
var signs: Array[Node3D] = []

func setup(owner_stage, actor: CharacterBody3D, difficulty: int) -> void:
	stage = owner_stage
	hero = actor
	grade = difficulty
	stage._deck(Vector3(0,0,-38.05),Vector2(15.8,8.8),false)
	stage._deck(Vector3(-5.30,0,-45.5),Vector2(4.1,8.2),true)
	stage._deck(Vector3(-7.10,0,-49.4),Vector2(7.85,4.3),true)
	stage._deck(Vector3(-9.05,0,-55.2),Vector2(3.95,12.5),true)
	stage._deck(Vector3(-7.10,0,-61.1),Vector2(7.85,4.3),true)
	stage._deck(Vector3(-5.30,0,-65.3),Vector2(4.1,8.6),true)
	stage._deck(Vector3(5.30,0,-54.9),Vector2(4.3,27.0),false)
	stage._deck(Vector3(7.05,0,-49.2),Vector2(6.1,5.2),false)
	stage._deck(Vector3(3.65,0,-61.2),Vector2(6.1,5.2),false)
	stage._deck(Vector3(0,0,-69.9),Vector2(15.65,6.1),false)
	stage._deck(Vector3(0,0,-76.3),Vector2(3.8,7.9),false)
	stage._deck(Vector3(0.65,0,-81.3),Vector2(5.55,4.4),true)
	for side: float in [-1.0,1.0]:
		stage._rail(Vector3(side*1.87,0,-76.4),Vector2(0.12,7.45))
	stage._rail(Vector3(0,0,-42.19),Vector2(6.25,0.15))
	for gate in [GUIDE_GATE,BELL_GATE]:
		var at: Vector3=gate + Vector3(0,0.65,-4.0)
		gates.append(stage._solid(at,Vector3(4.35,1.40,0.14)))
		rails.append(stage._box(self,at,Vector3(4.30,0.14,0.14),Color("#b78373")))
	_add_sign(GUIDE_GATE,"护船灯","res://art/river_pavilion/river_lamp.png")
	_add_sign(BELL_GATE,"破双铃","res://art/campaign/road/side_gong.png",2)
	for at in LAMP_POINTS:
		var lamp: Sprite3D=stage._sprite(self,BANK+"paper_lantern_large.png",at+Vector3(-0.9,1.3,0),0.040)
		lamp.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
		lamp.modulate=Color("#7a778c")
		lamps.append(lamp)
	for at in BELL_POINTS:
		var bell= BELL.new()
		add_child(bell)
		bell.setup(hero,at,stage,grade)
		bell.hide()
		bell.collision_layer=0
		bell.broken.connect(_bell_broken)
		bell.warned.connect(func(): cue.emit(&"wave","金铃响　打金眼，或侧闪避开浪圈"))
		bells.append(bell)
	for at in [Vector3(-12.2,1.7,-49),Vector3(-12.6,1.8,-61.4)]:
		stage._sprite(self,stage.ART+"bridge_plum.png",at,0.049)
	for at in BELL_POINTS:
		stage._sprite(self,"res://art/campaign/finale/gong_rack.png",at+Vector3(2.8,1.35,-1.3),0.045)
	skiff=Node3D.new()
	add_child(skiff)
	skiff.position=GUIDE_GATE+Vector3(1.1,0,0)
	stage._sprite(skiff,BANK+"awning_boat.png",Vector3(0,0.37,0),0.046).billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	torch=stage._sprite(skiff,BANK+"paper_lantern_small.png",Vector3(-0.55,1.05,0),0.048)
	torch.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y

func _add_sign(at: Vector3, caption: String, art: String, frames := 1) -> void:
	var marker:=Node3D.new()
	marker.position=at
	add_child(marker)
	var pic: Sprite3D=stage._sprite(marker,art,Vector3.UP*1.14,0.029 if frames>1 else 0.050)
	pic.hframes=frames
	pic.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	var nameplate:=Label3D.new()
	nameplate.text=caption
	nameplate.font=stage.FACE
	nameplate.font_size=16
	nameplate.pixel_size=0.022
	nameplate.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	nameplate.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	nameplate.position.y=2.24
	marker.add_child(nameplate)
	signs.append(marker)

func choose(guide: bool) -> void:
	route = &"guide" if guide else &"bell"
	for sign_node in signs: sign_node.hide()
	var side:=0 if guide else 1
	gates[side].set_deferred("disabled",true)
	rails[side].hide()
	if guide:
		skiff.position=Vector3(-2.45,-0.18,-42.8)
		_spawn_hunters(0)
		_guide_cue()
	else:
		skiff.position=Vector3(2.20,-0.18,-42.8)
		_wake_bell(0)
		if grade>0:_wake_bell(1)
		cue.emit(&"wave","沿石堤找两声铃　金眼一亮就打")

func _wake_bell(i: int) -> void:
	var bell= bells[i]
	bell.show()
	bell.collision_layer=4
	bell.active=active

func _spawn_hunters(index: int) -> void:
	for old in hunters:
		old.active=false
		old.collision_layer=0
		old.hide()
	hunters.clear()
	var target: Vector3=LAMP_POINTS[index]
	var offsets: Array[Vector3] = [Vector3(0.4,0,1.4)]
	if grade>0 and index>0:offsets.append(Vector3(1.10,0,-2.0))
	for delta in offsets:
		var hunter=SHADOW.new()
		add_child(hunter)
		hunter.setup(hero,target+delta,grade==0 and index==0)
		hunter.warning_time=1.28 if grade==0 else 0.82
		hunter.lantern=torch
		hunter.lantern_caught.connect(_snag)
		hunters.append(hunter)

func _snag() -> void:
	if resolved or snagged:return
	snagged=true
	torch.modulate=Color("#888096")
	cue.emit(&"lantern","船灯被拖住了　回船边按 E，或打散追灯影")

func _guide_cue() -> void:
	if lit==3:cue.emit(&"boat","三盏都亮了　陪船过最后一弯")
	else:cue.emit(&"lantern","护船穿雾　E 扶正船灯　%d / 3" % lit)

func _bell_broken() -> void:
	rung+=1
	if rung==1:
		_wake_bell(1)
		cue.emit(&"wave","第二声铃在下游的石滩")
	else:
		cue.emit(&"boat","双铃已静　走到石堤尽头接船")

func set_active(value: bool) -> void:
	active=value
	for bell in bells: bell.active=value and bell.visible and not bell.broken_already
	for hunter in hunters:hunter.active=value and not resolved

func interact(at: Vector3) -> void:
	if route!=&"guide" or resolved:return
	var feet:=to_local(at)
	if snagged and _distance(feet,skiff.position)<2.6:
		snagged=false
		torch.modulate=Color.WHITE
		_guide_cue()
	if lit<LAMP_POINTS.size() and _distance(feet,LAMP_POINTS[lit])<2.1:
		lamps[lit].modulate=Color("#ffdfa0")
		lit+=1
		_guide_cue()

func _distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _physics_process(delta: float) -> void:
	if not active or resolved or route==&"":return
	var feet:=to_local(hero.global_position)
	if route==&"bell":
		var mooring := Vector3(2.2,-0.18,-46.7)
		if rung==1: mooring=Vector3(0.1,-0.18,-58.3)
		elif rung==2: mooring=Vector3(2.2,-0.18,-66.5)
		skiff.position=skiff.position.move_toward(mooring,3.85*delta)
		if rung==2 and _distance(feet,BELL_END)<2.2:_finish()
		return
	if snagged:
		var blockade := false
		for hunter in hunters:
			if hunter.health>0:blockade=true
		if blockade:return
		snagged=false
		torch.modulate=Color.WHITE
		_guide_cue()
	if _distance(feet,skiff.position)>7.75 or lit<NEED_LIGHT[leg]:return
	var to:Vector3=WATERWAY[leg]
	skiff.position=skiff.position.move_toward(to,3.1*delta)
	if skiff.position.is_equal_approx(to):
		leg+=1
		if leg==CHANNEL.size():
			_finish()
		elif leg in [1,4]:
			_spawn_hunters(1 if leg==1 else 2)
			_guide_cue()

func _finish() -> void:
	resolved=true
	for hunter in hunters:
		hunter.active=false
		hunter.collision_layer=0
		hunter.hide()
	finished.emit()

func on_beat() -> void:
	if route==&"bell" and not resolved:
		for bell in bells:bell.on_beat()

func markers() -> Dictionary:
	if route==&"":return {&"escort":to_global(GUIDE_GATE),&"express":to_global(BELL_GATE)}
	if route==&"bell":
		for bell in bells:
			if bell.visible and not bell.broken_already:return {&"wave_eye":bell.global_position}
		return {&"boat":to_global(BELL_END)}
	if snagged or _distance(to_local(hero.global_position),skiff.position)>7.75 or lit>=3:return {&"boat":skiff.global_position}
	return {&"lantern":to_global(LAMP_POINTS[lit])}
