extends Node3D
const CastName := preload("res://scenes/teahouse/cast_name.gd")
const Tale := preload("res://scenes/opera/troupe_story.gd")
## On the way home Mulan finds a wounded runner. The runner and the flag are physical targets.
signal objective(text: String, icon: StringName)
signal progress(title: String, left: int, total: int)
signal speak(speaker: StringName, intent: String, line: String)
signal resolved

const MESSENGER := Vector3(14,0,-27.0)
const ESCORT := Vector3(12,0,-22)
const RAID := Vector3(19,0,-29)
const REFUGE := Vector3(14,0,-5.7)
const FLAG := Vector3(32.6,0,-12.7)
const COURIER_CENTER := Vector3.UP * 1.045
const ESCORT_STOPS := [Vector3(14.2,0,-18.9),Vector3(15.8,0,-12.8),REFUGE]
const SENTRY := preload("res://scenes/teahouse/paper_walker.tscn")
const TARGET := preload("res://scenes/campaign/road_target.gd")
const HORSE := preload("res://art/opera/mulan/paper_rider.png")
enum Step { FIND, CHOOSE, FIGHT, FINISHED }
var step := Step.FIND
var route: StringName
var tier := 0
var seed_side := 1
var beat := 0
var quiet_until := -1
var active := false
var player: CharacterBody3D
var road
var courier: Sprite3D
var courier_label: Label3D
var finish_label: Label3D
var signs: Array[Label3D] = []
var banner: Sprite3D
var flag_target: StaticBody3D
var retreat_gong: StaticBody3D
var gong_picture: Sprite3D
var raiders: Array[CharacterBody3D] = []
var posted := 0
var broken := 0
var waypoint := 0
var opening_beat := 0
var memory := ""

func start(world: Node3D, who: CharacterBody3D, grade: int, side: int) -> void:
	road = world
	player = who
	tier = grade
	seed_side = side
	courier = road._sprite("res://art/opera/mulan/courier.png",MESSENGER+COURIER_CENTER,0.0275)
	courier.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	courier.add_to_group(&"relay_companion")
	CastName.mark_stage_actor(courier,&"courier")
	courier_label = road._label("",MESSENGER+Vector3.UP*2.86)
	signs.append(road._label("护人 · 断车道",ESCORT+Vector3.UP*2.06))
	signs.append(road._label("断旗 · 东旗台",RAID+Vector3.UP*2.06))
	for signpost in signs: signpost.hide()
	banner = road._sprite(road.BANK+"opera_flags.png",FLAG+Vector3.UP*2.95,0.065)
	banner.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	flag_target = TARGET.new()
	add_child(flag_target)
	flag_target.position = FLAG+Vector3.UP*1.65
	flag_target.fit(Vector3(1.45,1.45,0.36))
	flag_target.collision_layer = 0
	flag_target.struck.connect(_flag_hit)
	var knot:Sprite3D = road._sprite("res://art/campaign/road/drum_knot.png",flag_target.position,0.056)
	knot.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	finish_label = road._label("东旗台",FLAG+Vector3.UP*4.15)
	retreat_gong = TARGET.new()
	add_child(retreat_gong)
	retreat_gong.position = Vector3(18.8,1.85,-23.3)
	retreat_gong.fit(Vector3(1.5,1.5,0.34))
	retreat_gong.struck.connect(_still)
	gong_picture = road._sprite("res://art/campaign/road/side_gong.png",retreat_gong.position,0.041)
	gong_picture.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	gong_picture.hframes=2
	road._label("退骑锣",retreat_gong.position+Vector3.UP)
	active=true

func points() -> Dictionary:
	match step:
		Step.FIND:return {&"letter":MESSENGER}
		Step.CHOOSE:return {&"escort":ESCORT,&"express":RAID}
		Step.FIGHT:
			if route==&"escort":return {&"relay":ESCORT_STOPS[mini(waypoint,ESCORT_STOPS.size()-1)]}
			if flag_target.collision_layer!=0:return {&"paired_lamps":FLAG}
			if not raiders.is_empty():return {&"relay":raiders[0].global_position}
			return {&"relay":FLAG}
	return {}

func set_active(value: bool) -> void:
	active=value and step!=Step.FINISHED
	for rider in raiders:
		if is_instance_valid(rider):_pace(rider)

func _pace(rider: CharacterBody3D) -> void:
	rider.set_active(active)
	rider.set_physics_process(active and beat>=opening_beat and beat>quiet_until)

func interact(at: Vector3) -> void:
	if not active:return
	match step:
		Step.FIND:
			if not road._near(at,MESSENGER):return
			step=Step.CHOOSE
			for signpost in signs: signpost.show()
			objective.emit("左护传令兵，右上东旗台断旗　·　E 选路",&"fork")
			speak.emit(&"mulan","wounded_courier","他怀里揣的是报平安的家书。你护他绕过断车，我给他包扎；也可以去东边斩了旗，叫伏骑听不见号令")
		Step.CHOOSE:
			if road._near(at,ESCORT): _choose(&"escort")
			elif road._near(at,RAID): _choose(&"raid")
		Step.FIGHT:
			if route==&"escort" and road._near(at,REFUGE):
				if waypoint==ESCORT_STOPS.size() and broken==_count():
					_finish()
				elif raiders.is_empty():
					objective.emit("回到传令兵身边，伴他走进接应棚",&"letter")

func _count() -> int:
	return tier+1

func _choose(pick: StringName) -> void:
	route=pick
	step=Step.FIGHT
	for signpost in signs:signpost.hide()
	if route==&"escort":
		# Stand across the marker from the person choosing the escort route.
		var side := -1.0 if player.position.x > ESCORT.x else 1.0
		courier.position = ESCORT + Vector3.RIGHT * side * 0.90 + COURIER_CENTER
	if route==&"raid":courier_label.text="等旗落"
	# On the opening play a solitary horse gives three warning beats.
	_spawn(ESCORT_STOPS[0] if route==&"escort" else Vector3(24.5,0,-27.4))
	if tier==2 and route==&"raid":_spawn(Vector3(29.3,0,-24.8))
	_progress()
	objective.emit("纸骑压低肩头会冲锋　·　踩拍打断，或敲退骑锣" if route==&"escort" else "先击退先锋，再去东旗台打金色旗绳",&"gong" if route==&"escort" else &"dodge")

func _spawn(where: Vector3) -> void:
	posted+=1
	var rider= SENTRY.instantiate()
	add_child(rider)
	rider.position=where+Vector3(0.8*seed_side*(1 if posted%2==1 else -1),0.04,0)
	rider.setup(player)
	rider.hp=2
	rider.puppet.texture=HORSE
	rider.puppet.pixel_size=0.053
	rider.puppet.position.y=1.05
	rider.puppet.flip_h=seed_side<0
	rider.add_to_group(&"paper_cavalry")
	raiders.append(rider)
	rider.defeated.connect(_repelled.bind(rider))
	rider.action.connect(_react.bind(rider))
	opening_beat=beat+[3,2,1][tier]
	_pace(rider)

func _react(kind: String,rider: CharacterBody3D) -> void:
	if kind in ["interrupted","crash"]:
		_repelled(rider)
	elif kind=="windup":
		objective.emit("纸骑压肩！踩拍射击或侧闪引它撞断车",&"dodge")

func _repelled(rider: CharacterBody3D) -> void:
	if not raiders.has(rider):return
	raiders.erase(rider)
	broken+=1
	rider.set_active(false)
	rider.show_exit()
	rider.collision_layer=0
	rider.hide()
	rider.queue_free()
	_progress()
	if broken==_count() and route==&"raid":
		flag_target.collision_layer=4
		finish_label.text="旗绳已露 · 射落"
		objective.emit("到东旗台下，瞄准金绳踩拍打断",&"gong")
	elif raiders.is_empty():
		objective.emit("跟在传令兵身旁，带他往接应棚走" if route==&"escort" else "先锋已退，向东旗台推进",&"letter" if route==&"escort" else &"dodge")

func _progress() -> void:
	progress.emit("归路伏骑",_count()-broken,_count() if broken<_count() else 0)

func _still(_timed: bool,_bright: bool) -> void:
	if not active or step!=Step.FIGHT:return
	quiet_until=beat+4
	gong_picture.frame=1
	for rider in raiders:_pace(rider)
	objective.emit("纸骑停了四拍，装石还击",&"gong")

func _flag_hit(timed: bool,bright: bool) -> void:
	if not active or step!=Step.FIGHT or route!=&"raid" or broken<_count():return
	if Vector2(player.position.x-FLAG.x,player.position.z-FLAG.z).length()>8.0:
		objective.emit("走近东旗台，贴着旗架打金绳",&"gong")
		return
	if tier>0 and not (timed or bright):
		objective.emit("旗绳还绷着，踩拍或用亮纹石",&"stone")
		return
	flag_target.collision_layer=0
	banner.position.y-=1.75
	banner.rotation.z=0.75
	finish_label.text="敌旗已落"
	_finish()

func _finish() -> void:
	step=Step.FINISHED
	active=false
	if courier.is_in_group(&"relay_companion"):courier.remove_from_group(&"relay_companion")
	memory = Tale.COURIER_ESCORTED if route == &"escort" else Tale.FLAG_FELLED
	progress.emit("",0,0)
	resolved.emit()

func _physics_process(delta: float) -> void:
	if not active or step!=Step.FIGHT:return
	if route==&"raid":
		if posted<_count() and raiders.is_empty() and player.position.x>25 and player.position.z>-25:
			_spawn(FLAG+Vector3(-1.2,0,-4.8))
			objective.emit("旗台又冲出一骑，听蹄声侧闪还击",&"dodge")
		return
	if not raiders.is_empty() or waypoint>=ESCORT_STOPS.size():return
	var to:Vector3=ESCORT_STOPS[waypoint]
	var where:=courier.position-COURIER_CENTER
	if Vector2(player.position.x-where.x,player.position.z-where.z).length()>4.8:return
	CastName.walk_to(courier, to+COURIER_CENTER, delta*2.65)
	courier_label.position=courier.position+Vector3.UP*1.86
	if courier.position.distance_to(to+COURIER_CENTER)>0.79:return
	waypoint+=1
	if waypoint<ESCORT_STOPS.size() and posted<_count():
		_spawn(ESCORT_STOPS[waypoint]+Vector3(1.25,0,-0.7))
		objective.emit("又有伏骑截路，护住传令兵",&"dodge")
	elif waypoint==ESCORT_STOPS.size():
		courier_label.text="接应棚 · 交信"
		objective.emit("到棚下按 E，护他交出平安信",&"letter")

func on_beat(index: int) -> void:
	if not active:return
	beat=index
	if step!=Step.FIGHT:return
	if index<=quiet_until:return
	gong_picture.frame=0
	for rider in raiders:
		var ready:=index>=opening_beat
		if rider.is_physics_processing()!=ready:_pace(rider)
		if ready:rider.on_beat(index)
