extends Node3D
## Two stops on the ridge: find the scholar's calling card or lower the wedding screen.
signal released
signal hint(line: String, icon: StringName)

const Road := preload("res://scenes/opera/farewell_road.gd")
const Target := preload("res://scenes/campaign/road_target.gd")
const CARD := Vector3(-29.15,0,-68.25)
const WEDDING := Vector3(29.1,0,-68.6)
const LAMP := Vector3(-27.6,2.22,-68.8)
const PAPER := preload("res://art/opera/liang_zhu/letter_props.png")
var ties: Array[StaticBody3D] = []
var lantern_art: Sprite3D
var lantern: StaticBody3D
var paper: Sprite3D
var curtain_footprint: CollisionShape3D
var curtain: MeshInstance3D
var beam: MeshInstance3D
var label: Label3D
var active := false
var complete := false
var flame := true
var exposed := false
var direct := false
var tier := 0
var hero: CharacterBody3D
var road: Road

func setup(set_road: Road, player: CharacterBody3D, grade: int, open_wedding: bool) -> void:
	road=set_road
	hero=player
	tier=grade
	direct=open_wedding
	if direct:
		curtain=road._box(WEDDING+Vector3(0,1.60,-1.0),Vector3(4.0,2.0,0.12),"#ba6661","awning_cloth")
		curtain_footprint=road._obstacle(curtain.position,Vector3(4.0,2.0,0.12))
		for side in [-1,1]:
			var knot:=_target(WEDDING+Vector3(side*1.6,2.4,-0.76),Vector3(0.8,0.9,0.40))
			var tied:=road._sprite("res://art/campaign/road/drum_knot.png",knot.position+Vector3(0,0,0.22),0.031)
			knot.struck.connect(_cut.bind(knot,tied))
			ties.append(knot)
		label=road.put_placard("喜幡 · 两道结",WEDDING+Vector3.UP*3.05,0.024)
	else:
		road._box(CARD+Vector3.UP*0.65,Vector3(1.38,0.20,0.84),"#94705a","timber")
		road._obstacle(CARD+Vector3.UP*0.36,Vector3(1.35,0.72,0.82))
		paper=Sprite3D.new()
		paper.texture=PAPER
		paper.hframes=6
		paper.frame=0
		paper.position=CARD+Vector3.UP*1.04
		paper.pixel_size=0.027
		paper.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
		paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(paper)
		lantern=_target(LAMP,Vector3(0.85,1.18,0.48))
		lantern_art=road._sprite("res://art/river_pavilion/paper_lantern_large.png",LAMP+Vector3(0,0,0.05),0.037)
		lantern.struck.connect(_dim)
		beam=road._box(CARD+Vector3(0.45,0.038,0.5),Vector3(2.30,0.035,2.5),"#da9965","awning_cloth")
		beam.hide()
		label=road.put_placard("书窗 · 取名帖",CARD+Vector3.UP*1.93,0.020)

func destination() -> Vector3:
	return WEDDING if direct else CARD

func _target(at: Vector3, size: Vector3) -> StaticBody3D:
	var target:=Target.new()
	add_child(target)
	target.position=at
	target.fit(size)
	return target

func _near(at: Vector3, goal: Vector3, radius: float) -> bool:
	return Vector2(at.x-goal.x,at.z-goal.z).length()<=radius

func interact(at: Vector3) -> bool:
	if not active or complete or not _near(at,destination(),1.95):return false
	if direct:
		hint.emit("两道红绳 · 瞄喜幡上角",&"stone")
	elif exposed and flame and at.x>=CARD.x-0.68:
		hint.emit("纸媒的灯照着书窗 · 绕左窗或把灯打灭",&"lantern")
	else:
		paper.hide()
		hint.emit("取到名帖 · 山伯已往花田长亭",&"letter")
		_finish()
	return true

func on_beat(index: int) -> void:
	if not active or complete or direct or not flame:return
	exposed=posmod(index,4) in [1,2]
	beam.visible=exposed
	if posmod(index,4)==2 and _near(hero.position,CARD,1.80) and hero.position.x>=CARD.x-0.68:
		# The first play displays the illuminated search area without dealing damage.
		if tier>0:hero.take_hit(1)

func _dim(_on_time: bool, _bright: bool) -> void:
	if not active or complete or not _near(hero.position,CARD,7.5):return
	flame=false
	beam.hide()
	lantern.collision_layer=0
	lantern_art.modulate=Color("#817a85")
	label.text="灯灭 · 取名帖 [E]"
	hint.emit("灯灭了 · 取走书窗名帖 [E]",&"letter")

func _cut(on_time: bool, bright: bool, body: StaticBody3D, knot: Sprite3D) -> void:
	if not active or complete or not ties.has(body):return
	if not _near(hero.position,WEDDING,7.5):return
	if tier==2 and not (on_time or bright):
		hint.emit("绳打了死结 · 合拍或用亮石",&"stone")
		return
	ties.erase(body)
	body.collision_layer=0
	knot.hide()
	if ties.is_empty():
		curtain_footprint.set_deferred("disabled",true)
		curtain.scale.y=0.18
		curtain.position.y=0.25
		label.text="喜幡落 · 赴长亭"
		_finish()
	else:
		label.text="喜幡 · 还剩一结"
		curtain.rotation.z=0.11 if body.position.x<WEDDING.x else -0.11

func _finish() -> void:
	complete=true
	if beam:beam.hide()
	released.emit()
