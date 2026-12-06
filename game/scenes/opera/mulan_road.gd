extends "res://scenes/campaign/room_world.gd"

const ART := "res://art/opera/mulan/"
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
var camp_sky: ProceduralSkyMaterial
var valley_rails: Array[MeshInstance3D] = []
var valley_blocks: Array[CollisionShape3D] = []
var return_bridge_lock: CollisionShape3D
var return_bridge_rail: MeshInstance3D
var field_gate: CollisionShape3D
var field_bar: MeshInstance3D
var field_exit: CollisionShape3D
var exit_bar: MeshInstance3D

func build_road() -> void:
	var sky := ProceduralSkyMaterial.new()
	camp_sky = sky
	sky.sky_top_color = Color("#88a9c4")
	sky.sky_horizon_color = Color("#f3c698")
	sky.ground_horizon_color = Color("#d6b086")
	sky.ground_bottom_color = Color("#bb9678")
	var daylight := WorldEnvironment.new()
	daylight.environment = Environment.new()
	daylight.environment.background_mode = Environment.BG_SKY
	daylight.environment.sky = Sky.new()
	daylight.environment.sky.sky_material = sky
	daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	daylight.environment.ambient_light_color = Color("#ffe9d0")
	add_child(daylight)
	_box(Vector3(0,-0.98,-14),Vector3(145,0.4,140),"#cbab79")
	_sprite(BANK+"distant_hills.png",Vector3(0,2.2,-57),0.18).modulate = Color("#cab4af")
	# The weave yard, two sides of the ridge, and the army camp form one walkable road.
	_deck(2.5,11.0,"flagstones","#ead1ab")
	_floor(Vector3(-5,-0.25,-11.35),Vector3(5.25,0.5,16.7),"flagstones","#e8d8ad")
	_floor(Vector3(5,-0.25,-11.35),Vector3(5.25,0.5,16.7),"set_planks","#ddac83")
	_deck(-25.6,11.8,"set_market_paving","#c69883")
	for side in [-1,1]:
		var x := 7.65*float(side)
		if side < 0:
			_obstacle(Vector3(x,1.4,-11.75),Vector3(0.35,2.8,39.7))
		else:
			for span in [Vector2(-31.5,-28.6),Vector2(-24,-9.0),Vector2(-4.4,8.15)]:
				_obstacle(Vector3(x,1.4,(span.x+span.y)*0.5),Vector3(0.35,2.8,span.y-span.x))
		for z in [6.2,1.4,-4.5,-9.8,-15.2,-20.5,-25.7,-30.4]:
			if side>0 and z in [-25.7,-4.5]: continue
			_post(x*0.97,z,1.48 if z>-20 else 2.55,DARK)
			_box(Vector3(x*0.97,0.74,z-1.8),Vector3(0.18,0.28,3.6),WOOD,"timber")
	_obstacle(Vector3(0,1.3,-31.5),Vector3(15.3,2.6,0.32))
	for side in [-1,1]:
		_obstacle(Vector3(4.85*side,1.3,8.15),Vector3(5.7,2.6,0.32))
	_box(Vector3(0,0.77,-11.5),Vector3(4.75,1.54,17.0),"#a89a77","flagstones")
	_obstacle(Vector3(0,1.0,-11.5),Vector3(4.75,2.0,17.0))
	for z in [-5.5,-12.0,-17.7]:
		_sprite(BANK+"willow.png",Vector3(-1.1,2.8,z),0.048)
		_sprite(BANK+"willow.png",Vector3(-9.3,2.8,z+0.4),0.061)
		_sprite(BANK+"opera_flags.png",Vector3(8.1,2.5,z),0.042)
	_sprite(BANK+"riverside_houses.png",Vector3(-9.1,1.62,6.0),0.095,PI*0.45)
	_sprite(ART+"home_gate.png",Vector3(-5.25,1.92,8.55),0.046,PI)
	_sprite(ART+"loom.png",Vector3(-3.20,0.67,5.00),0.028,PI)
	_obstacle(Vector3(-3.20,0.54,5.00),Vector3(1.45,1.08,0.68),16)
	# The covered relay is a shelter. The eastern causeway is exposed.
	for z in [-8.2,-13.1]:
		_post(-6.8,z,2.35)
		_post(-3.5,z,2.35)
	_box(Vector3(-5.15,2.46,-10.65),Vector3(3.65,0.20,5.55),"#799b8b","awning_cloth")
	for x in [-2.45,2.45]:
		_post(x,-22.35,3.6)
		_sprite(BANK+"opera_flags.png",Vector3(x,3.2,-22.35),0.047)
	_box(Vector3(0,3.67,-22.35),Vector3(5.5,0.38,0.65),WOOD,"timber")
	for x in [-6.2,6.2]:
		_box(Vector3(x,1.32,-29.5),Vector3(2.35,2.64,2.35),"#965e52","timber")
		_box(Vector3(x,2.9,-29.5),Vector3(3.2,0.52,3.2),"#6b7181")
		_obstacle(Vector3(x,1.32,-29.5),Vector3(2.35,2.64,2.35))
	_label("花家",Vector3(-3.05,2.7,4.4))
	_label("营门",Vector3(0,3.73,-22.18))
	_sprite(ART+"garrison_ridge.png",Vector3(0.1,5.35,-39.2),0.122)
	_sprite(ART+"garrison_ridge.png",Vector3(33,3.62,-36.9),0.087,-0.21)
	_build_valley()
	_build_home_wharf()

func _build_valley() -> void:
	_floor(Vector3(22.5875,-0.25,-17.25),Vector3(29.925,0.5,28.5),"set_market_paving","#c7aa94")
	for z in [-31.48]:
		_obstacle(Vector3(22.55,1.1,z),Vector3(29.9,2.2,0.35))
		_box(Vector3(22.55,0.67,z),Vector3(29.9,1.34,0.52),"#9f8073","flagstones")
	for span in [Vector2(7.5,11.8),Vector2(16.2,37.5)]:
		var at:=Vector3((span.x+span.y)*0.5,0.8,-3.12)
		_obstacle(at,Vector3(span.y-span.x,2.2,0.35))
		_box(at,Vector3(span.y-span.x,1.6,0.52),"#9f8073","flagstones")
	_obstacle(Vector3(37.45,1.1,-17.3),Vector3(0.4,2.2,28.5))
	_box(Vector3(37.45,0.68,-17.3),Vector3(0.58,1.36,28.5),"#9f8073","flagstones")
	for z in [-26.3,-6.7]:
		var at := Vector3(7.65,0.9,z)
		valley_rails.append(_box(at,Vector3(0.26,0.48,4.6),WOOD,"timber"))
		valley_blocks.append(_obstacle(at,Vector3(0.28,2.2,4.6)))
	# Reeds and a cut bank divide the courier path from the exposed signal tower.
	_box(Vector3(22.6,0.78,-16.2),Vector3(5.5,1.56,12.5),"#ac9177","flagstones")
	_obstacle(Vector3(22.6,0.93,-16.2),Vector3(5.5,1.86,12.5))
	for z in [-19.3,-14.8,-10.8]:
		_sprite(BANK+"willow.png",Vector3(22.1,2.55,z),0.052)
		_sprite(BANK+"opera_flags.png",Vector3(35.8,2.3,z),0.044)
	_sprite(BANK+"riverside_houses.png",Vector3(23,0.36,-0.55),0.067,PI)
	_sprite("res://art/campaign/sets/paper_vendor_cart.png",Vector3(11.2,1.0,-17.6),0.027).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_box(Vector3(11.3,0.68,-17.6),Vector3(2.25,1.36,1.28),"#92716a","timber")
	_obstacle(Vector3(11.3,0.68,-17.6),Vector3(2.25,1.36,1.28)).get_parent().add_to_group(&"charge_obstacle")
	for x in [12.35,15.6]:
		_post(x,-4.4,2.6)
	_box(Vector3(14,2.77,-4.5),Vector3(4.45,0.22,2.8),"#72a090","awning_cloth")
	for x in [30.6,34.5]:
		_post(x,-12.45,3.7,RED)
	_box(Vector3(32.55,3.7,-12.45),Vector3(4.25,0.28,0.67),WOOD,"timber")
	_label("东沟 · 断车",Vector3(14,2.7,-27.8))
	_label("接应棚",Vector3(14,2.94,-4.7))

func open_valley_gate(index: int) -> void:
	valley_rails[index].hide()
	valley_blocks[index].set_deferred("disabled",true)

func _build_home_wharf() -> void:
	_box(Vector3(26,-0.57,15),Vector3(78,0.18,61),"#557e8d")
	_sprite(ART+"lantern_fleet.png",Vector3(56.6,3.82,34.5),0.093,PI-0.26)
	_sprite(ART+"lantern_fleet.png",Vector3(67.6,3.05,8.4),0.073,-PI*0.42)
	_sprite(ART+"garrison_ridge.png",Vector3(28.4,3.70,43.0),0.092,PI)
	for i in 30:
		var glint := Vector3(20.0+posmod(i*13,28),-0.46,17.8+fposmod(i*1.7,6.8))
		_box(glint,Vector3(0.58+float(i%4)*0.34,0.012,0.085),"#c8a78b" if i%5==0 else "#84a6a3")
	# Each turn shares an edge. Overlapping coplanar slabs flicker under the player's feet.
	for plank in [Rect2(10.8,-3.0,6.3,4.2),Rect2(10.8,1.2,25.7,5.4),Rect2(29.7,6.6,6.8,4.2),
			Rect2(29.7,10.8,25.2,5.4),Rect2(47.5,16.2,7.4,8.8),Rect2(-2.25,25.0,57.15,5.0),Rect2(-2.25,8.0,5.0,17.0)]:
		var middle:Vector2=plank.get_center()
		_floor(Vector3(middle.x,-0.20,middle.y),Vector3(plank.size.x,0.40,plank.size.y),"set_planks","#dfc6ad")
	for x in [12,20,27,34,42,49]:
		_post(x,25.05,1.18,DARK)
		_post(x,29.93,1.18,DARK)
		_sprite(BANK+"paper_lantern_small.png",Vector3(x,1.55,29.93),0.026)
	for x in [30.6,35.6]:
		_post(x,8.0,3.25,DARK)
	_box(Vector3(33.1,3.31,8.0),Vector3(5.5,0.30,0.5),"#679398","timber")
	_sprite(BANK+"awning_boat.png",Vector3(57.7,0.46,15.5),0.075,PI*0.5)
	_sprite(BANK+"riverside_houses.png",Vector3(-4,2.18,32.5),0.14,PI)
	for x in [17,29,44]:
		_sprite(BANK+"river_lamp.png",Vector3(x,0.03,19.0),0.027)
	var at:=Vector3(44.7,0.78,27.5)
	return_bridge_rail=_box(at,Vector3(0.31,0.45,5.0),WOOD,"timber")
	return_bridge_lock=_obstacle(at,Vector3(0.34,2.15,5.0))
	_label("望火台",Vector3(32.8,3.73,8.0))
	_label("归桥点名",Vector3(2,2.37,26.0))
	_build_mounted_field()

func _build_mounted_field() -> void:
	# Two gangplanks reach different gaps along the western rail. The return plank
	# meets the existing home bridge at its east end; its far shore is unchanged.
	_box(Vector3(77,-0.56,21),Vector3(31,0.18,36),"#557e8d")
	_floor(Vector3(57.95,-0.20,20.0),Vector3(6.1,0.40,3.6),"set_planks","#d4ac80")
	_floor(Vector3(57.95,-0.20,27.3),Vector3(6.1,0.40,3.6),"set_planks","#d4ac80")
	_floor(Vector3(73.50,-0.20,21.0),Vector3(25,0.40,21),"set_planks","#c99872")
	for z in [10.55,31.45]:
		_field_rail(Vector3(73.5,0.74,z), Vector3(25.0,0.19,0.18))
		for x in [61.2,67.2,73.5,79.8,85.8]:
			_post(x,z,2.05,DARK)
	for x in [61.05,85.95]:
		if x>80:
			_field_rail(Vector3(x,0.74,21.0),Vector3(0.18,0.19,20.8))
		else:
			for ends: Vector2 in [Vector2(10.6,18.2),Vector2(21.8,25.5),Vector2(29.1,31.4)]:
				_field_rail(Vector3(x,0.74,(ends.x+ends.y)*0.5),Vector3(0.18,0.19,ends.y-ends.x))
	for z in [18.18,21.82,25.48,29.12]:
		_field_rail(Vector3(57.95,0.74,z),Vector3(6.05,0.19,0.13))
	for z in [18.17,21.83]:
		_post(61,z,4.0,DARK)
	_box(Vector3(61,4.0,20),Vector3(0.48,0.40,4.63),WOOD,"timber")
	_label("水军浮营",Vector3(61,3.32,20))
	field_bar=_box(Vector3(59.9,0.84,20),Vector3(0.23,0.24,3.6),WOOD,"timber")
	field_gate=_obstacle(Vector3(59.9,0.96,20),Vector3(0.26,1.92,3.6))
	exit_bar=_box(Vector3(60.9,0.84,27.3),Vector3(0.23,0.24,3.6),WOOD,"timber")
	field_exit=_obstacle(Vector3(60.9,0.96,27.3),Vector3(0.26,1.92,3.6))
	_label("归桥",Vector3(60.95,2.35,27.3))
	for x in [65.2,73.5,82.6]:
		for z in [13.45,27.25]:
			_box(Vector3(x,0.012,z),Vector3(2.65,0.014,0.21),"#ead499")
			_box(Vector3(x,0.014,z),Vector3(0.21,0.014,1.65),"#ead499")
	for x in [65.2,82.6]:
		var blue: bool=x<70
		var color := "#448b91" if blue else "#a44f48"
		_label("青旗舷" if blue else "朱旗舷",Vector3(x,4.73,29.55))
		for z in [11.1,30.7]:
			_post(x,z,4.30,DARK)
			_box(Vector3(x+0.51,3.75,z),Vector3(1.06,1.02,0.08),color)
			_box(Vector3(x+0.92,3.78,z-0.05),Vector3(0.13,0.90,0.035),"#f5d48d")
	for x in [67.2,79.8]:
		_sprite(BANK+"opera_flags.png",Vector3(x,3.65,32.25),0.051,PI)
	_sprite(ART+"lantern_fleet.png",Vector3(75.0,4.65,38.5),0.11,PI)

func _field_rail(at:Vector3, dims:Vector3)->void:
	_box(at,dims,DARK,"timber")
	_obstacle(at,Vector3(dims.x,1.35,dims.z))

func open_mounted_field()->void:
	field_bar.hide()
	field_gate.set_deferred("disabled",true)

func night_falls() -> void:
	var colors := create_tween().set_parallel()
	colors.tween_property(camp_sky,"sky_top_color",Color("#354568"),2.3)
	colors.tween_property(camp_sky,"sky_horizon_color",Color("#bd8e92"),2.3)
	colors.tween_property(camp_sky,"ground_horizon_color",Color("#a28187"),2.3)

func lower_return_bridge() -> void:
	exit_bar.hide()
	field_exit.set_deferred("disabled",true)
	return_bridge_rail.hide()
	return_bridge_lock.set_deferred("disabled",true)

func _label(line: String, at: Vector3) -> Label3D:
	var signpost := Label3D.new()
	signpost.font = FACE
	signpost.text = line
	signpost.font_size = 16
	signpost.modulate = Color("#ffebb8")
	signpost.outline_size = 4
	signpost.pixel_size = 0.018
	signpost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	signpost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	signpost.position = at
	add_child(signpost)
	return signpost
