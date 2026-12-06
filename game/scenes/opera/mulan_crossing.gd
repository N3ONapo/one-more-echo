extends Node3D
## A lookout recognizes the returning vessel, whose lamp releases the village bridge.
signal objective(text:String, icon:StringName)
signal progress(title:String,left:int,total:int)
signal completed
const LOOKOUT:=Vector3(32.8,0,9.6)
const BOARD:=Vector3(51.1,0,19.2)
const LANDING:=Vector3(2.05,0,26.55)
const TARGET:=preload("res://scenes/campaign/road_target.gd")
const Elite := preload("res://scenes/opera/mulan_rider_boss.gd")
enum Step { LOOK, LAMP, ARENA, CROSS, HOME }
var step:=Step.LOOK
var road
var player:CharacterBody3D
var active:=false
var answer:=0
var tier:=0
var rescued:StringName
var lamps:Array[StaticBody3D]=[]
var shades:Array[Sprite3D]=[]
var plaques:Array[Label3D]=[]
var elite: Elite
var last_safe:Vector3

func start(world:Node3D,who:CharacterBody3D,grade:int,side:int,route:StringName)->void:
	road=world
	player=who
	tier=grade
	rescued=route
	answer=int(side>0) if rescued==&"escort" else int(side<0)
	active=true
	last_safe=Vector3(14,0.02,-6)
	for i in 2:
		var p:=Vector3(49.15+i*3.3,1.95,23.85)
		road._post(p.x,p.z,2.23,road.DARK)
		var lamp:=TARGET.new()
		add_child(lamp);lamp.position=p;lamp.fit(Vector3(1.25,1.54,.42));lamp.collision_layer=0
		lamp.struck.connect(_light.bind(i))
		lamps.append(lamp)
		var pic:Sprite3D=road._sprite(road.BANK+"paper_lantern_large.png",p,0.041)
		pic.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
		shades.append(pic)
		plaques.append(road._label("归船" if i==0 else "补给船",p+Vector3.UP*1.14))
	objective.emit("沿接应棚南口上栈道，到望火台按 E 认归船",&"boat")

func points()->Dictionary:
	match step:
		Step.LOOK:return {&"relay":LOOKOUT}
		Step.LAMP:return {&"paired_lamps":BOARD}
		Step.ARENA:return {&"relay":elite.flank_at if elite.next_target==2 else elite.ring_at}
		Step.CROSS:return {&"relay":LANDING}
	return {}

func set_active(value:bool)->void:
	active=value and step!=Step.HOME
	if is_instance_valid(elite): elite.set_active(active)

func interact(at:Vector3)->void:
	if not active:return
	if step==Step.LOOK and road._near(at,LOOKOUT):
		step=Step.LAMP
		var target_name:="青灯" if rescued==&"escort" else "金灯"
		for i in lamps.size():
			lamps[i].collision_layer=4
			var true_lamp:=i==answer
			shades[i].modulate=Color("#95f6e4") if true_lamp and rescued==&"escort" else (Color("#ffe298") if true_lamp else Color("#a58a9e"))
			plaques[i].text=target_name+" · 家船" if true_lamp else "空船"
		elite = Elite.new()
		add_child(elite)
		elite.cue.connect(func(line: String, icon: StringName): objective.emit(line,icon))
		elite.progress.connect(func(title: String, left: int, total: int): progress.emit(title,left,total))
		elite.retired.connect(_release_bridge)
		elite.start(player,Vector3(73.5,0,28.7),tier,rescued==&"escort")
		objective.emit("铁骑拦桥　·　到东船，左键打青灯" if rescued==&"escort" else "铁骑拦桥　·　到东船，左键打金灯",&"lantern")
	elif step==Step.CROSS and road._near(at,LANDING):
		step=Step.HOME
		active=false
		completed.emit()

func _light(timed:bool,bright:bool,index:int)->void:
	if not active or step!=Step.LAMP:return
	if Vector2(player.position.x-BOARD.x,player.position.z-BOARD.z).length()>6.4:
		objective.emit("隔着水听不准，沿栈道走到东船",&"boat");return
	if index!=answer or (tier>0 and not (timed or bright)):
		objective.emit("打亮着的家船灯　·　合拍或亮石",&"lantern");return
	if elite.lit: return
	for lamp in lamps: lamp.collision_layer=0
	shades[answer].modulate=Color.WHITE
	plaques[answer].text="已点灯"
	step = Step.ARENA
	road.open_mounted_field()
	elite.light_standard()
	objective.emit("营门开　·　过东跳板，进水军浮营打领旗",&"boat")

func _release_bridge() -> void:
	step = Step.CROSS
	road.lower_return_bridge()
	objective.emit("旗落桥开　·　出西南回船板，到归桥按 E 点名",&"boat")

func on_beat(_index:int)->void:
	if active and is_instance_valid(elite): elite.on_beat()

func _physics_process(_delta:float)->void:
	if not active:return
	if player.position.y< -1.3:
		player.position=last_safe+Vector3.UP*.04
		player.velocity=Vector3.ZERO
		objective.emit("岸上有人拉住了你，沿木板继续走",&"boat")
	elif player.is_on_floor() and player.position.y>-.08:
		last_safe=player.position
