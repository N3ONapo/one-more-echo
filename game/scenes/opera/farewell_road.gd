extends "res://scenes/campaign/room_world.gd"
## One continuous walk from the academy to the pavilion. Each occupied tile owns its outside rails.
const ART := "res://art/opera/liang_zhu/"
const FONT := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const PLAN := [
	"...aaa...", "..aaaaa..", "..aaaaa..", "..l...r..", ".lll..rr.",
	".lll...r.", ".lll..rr.", "..l...r..", "..ccccc..", "..ccccc..",
	"....p....", "..ppppp..", "..l...r..", ".lll..rr.",
	".lll..rr.", ".ll...rr.", "..l...r.."
]
const VILLAGES := [
	"....llllll...rrrrrr....", "....l.............r....", "....l.............r....",
	".llll.............rrrr.", ".llll.............rrrr.", ".llll.............rrrr.",
	"..llllll.......rrrrrr..", ".......l.......r.......", ".......llll.rrrr.......",
	"..........ppp..........", ".......ppppppppp.......", ".......p.......p.......",
	".......ppppppppp.......", ".........ppppp.........", ".........ppppp.........",
	".........ppppp.........",
]
const CELL := Vector2(3.2,3.4)
const PALETTES := {"a":["flagstones","#eac99e"],"l":["set_planks","#a69b65"],
	"r":["flagstones","#aec2c1"],"c":["set_market_paving","#d0c5ad"],"p":["set_planks","#d5a877"]}
var route_signs: Array[Label3D] = []
var gates := {}
var beams := {}

func build() -> void:
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = _texture(ART+"academy_spring_sky.png")
	sky_mat.filter = false
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff1d5")
	var daylight := WorldEnvironment.new()
	daylight.environment = env
	add_child(daylight)
	_box(Vector3(0,-0.85,-48),Vector3(155,0.22,175),"#b2c38e")
	_box(Vector3(9.4,-0.53,-11),Vector3(8.6,0.1,16.4),"#a0c5bd","water_ripples")
	_sprite(ART+"academy_terraces.png",Vector3(1,4.15,-114.2),0.135)
	for row in PLAN.size()+VILLAGES.size():
		var col := -7
		while col <= 15:
			var zone := _tile(col,row)
			if zone == ".":
				col += 1
				continue
			var start := col
			while _tile(col,row) == zone:
				_outline(col,row,zone)
				col += 1
			var width := col - start
			var center := _point(start,row) + Vector3((width-1)*CELL.x/2.0,-0.19,0)
			var slab := Vector3(width*CELL.x,0.38,CELL.y)
			_box(center,slab,PALETTES[zone][1],PALETTES[zone][0])
			_obstacle(center,slab)
	_school()
	_paths()
	_villages()
	for i in 2:
		var x := 6.4 if i == 1 else -6.4
		_gate_rail("start%d"%i,Vector3(x,0,-3.05))
		_gate_rail("end%d"%i,Vector3(x,0,-20.0))
		_gate_rail("letter%d"%i,Vector3(x,0,-33.7))
		_gate_rail("reading%d"%i,Vector3(x,0,-50.7))
		_gate_rail("village%d"%i,Vector3(x*2.0,0,-74.5))
	_gate_rail("pavilion",Vector3(0,0,-26.8))
	_sprite(ART+"farewell_pavilion.png",Vector3(0,2.9,-106.9),0.064)

func _tile(col: int, row: int) -> String:
	if row<0 or row>=PLAN.size()+VILLAGES.size(): return "."
	var post_road := row>=PLAN.size()
	var plan: String = VILLAGES[row-PLAN.size()] if post_road else PLAN[row]
	var x := col+7 if post_road else col
	return plan.substr(x,1) if x>=0 and x<plan.length() else "."

func _point(col: int, row: int) -> Vector3:
	return Vector3((col-4)*CELL.x,0,5.4-row*CELL.y)

func _outline(col: int, row: int, zone: String) -> void:
	var center := _point(col,row)
	for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		if _tile(col+side.x,row+side.y) != ".": continue
		var offset := Vector3(side.x*CELL.x*0.5,0,-side.y*CELL.y*0.5)
		var span := Vector3(0.15,1.55,CELL.y) if side.x != 0 else Vector3(CELL.x,1.55,0.15)
		_obstacle(center+offset+Vector3.UP*0.77,span)
		var wall := zone=="a"
		span.y = 1.2 if wall else 0.14
		_box(center+offset+Vector3.UP*(0.60 if wall else 0.66),span,"#e6cca1" if wall else "#846a57","timber")
		_box(center+offset+Vector3.UP*0.49,Vector3(0.22,0.98,0.22),"#685950")

func _school() -> void:
	for side in [-1.0,1.0]:
		var hall := _sprite(ART+"academy_window_hall.png",Vector3(side*11.9,2.00,-1.85),0.049,-side*0.29)
		hall.flip_h = side>0
	for x in [-4.25,4.25]:
		_post(x,3.75,3.4,RED)
		_sprite(SET+"roof_eaves.png",Vector3(x,3.55,2.2),0.040)
		_box(Vector3(x*1.5,1.16,2.2),Vector3(2.25,2.32,0.30),"#edcfab")
		_obstacle(Vector3(x*1.5,1.16,2.30),Vector3(2.25,2.32,0.42))
		_sprite(SET+"plum_screen.png",Vector3(x*1.5,1.20,2.40),0.031)
	var table := Vector3(0,0,0.63)
	_box(table+Vector3.UP*0.57,Vector3(1.4,0.15,0.78),"#825d52","timber")
	_box(table+Vector3.UP*0.28,Vector3(0.72,0.56,0.42),"#856452")
	_obstacle(table+Vector3.UP*0.31,Vector3(1.38,0.62,0.72))
	# The bookmark peeks out of the study copy until the farewell at the pavilion.
	_box(table+Vector3(0.19,0.67,0.02),Vector3(0.49,0.043,0.32),"#547376")
	_box(table+Vector3(0.19,0.704,0.02),Vector3(0.46,0.035,0.30),"#e2c89a")
	_box(table+Vector3(0.19,0.729,0.02),Vector3(0.49,0.02,0.32),"#638b86")
	_box(table+Vector3(0.25,0.702,0.22),Vector3(0.075,0.012,0.18),"#e9a17b")
	put_placard("万松书院",Vector3(-4.23,3.10,1.73),0.021)

func _paths() -> void:
	for x in [-13.9,0.85]:
		for z in [-5.4,-11.2,-16.4]:
			_sprite(ART+"bamboo_grove.png",Vector3(x,2.95,z),0.058)
	for z in [-6.4,-11.0,-15.8]:
		_sprite(BANK+"flower_bank.png",Vector3(-9.15,0.4,z),0.04)
		_sprite(BANK+"lotus.png",Vector3(5.0,-0.42,z),0.035)
	for x in [-2.9,2.9]:
		_post(x,-28.45,2.6,RED)
		_post(x,-98.4,2.6,RED)
		_lantern(x,2.7,-98.15,0.047)
	_sprite(BANK+"willow.png",Vector3(-11.8,3.1,-43.0),0.059)
	_sprite(BANK+"flower_bank.png",Vector3(-11.9,0.6,-46.3),0.056)
	_sprite(SET+"plum_screen.png",Vector3(14.15,1.45,-42.2),0.046)
	route_signs.append(put_placard("竹径 · 绕纸影",Vector3(-7.65,2.07,-3.8),0.018))
	route_signs.append(put_placard("石桥 · 破影取亮石",Vector3(7.65,2.07,-3.8),0.018))
	for marker in route_signs:
		marker.fixed_size=true
		marker.pixel_size=0.003
		marker.visibility_range_end=13.0

func _villages() -> void:
	# Low, sunny banks frame the bends. The tall eaves sit behind the actors.
	for field in [Vector3(-17,1.18,-33),Vector3(25.6,1.42,-48.0),Vector3(-43.0,1.16,-69),
			Vector3(34,1.29,-82),Vector3(-17,1.55,-97),Vector3(16,1.42,-102)]:
		var terrace := _sprite(ART+"rapeseed_terraces.png",field,0.072,0.22 if field.x<0 else -0.28)
		terrace.flip_h = field.z<-70
	_sprite(ART+"academy_window_hall.png",Vector3(-31,2.33,-78.2),0.070,0.05)
	_sprite(ART+"bamboo_grove.png",Vector3(-10.95,2.7,-100.8),0.055)
	# The houses sit off their respective paths. A distant pavilion aligns the return walk.
	_sprite(SET+"roof_eaves.png",Vector3(-29.0,3.35,-75.5),0.079)
	_box(Vector3(-29.0,1.38,-75.8),Vector3(6.0,2.75,0.3),"#e7cfaa")
	_sprite(SET+"plum_screen.png",Vector3(-28.5,1.41,-75.55),0.042)
	_sprite(SET+"roof_eaves.png",Vector3(29.1,3.78,-75.45),0.086)
	_box(Vector3(29.1,1.6,-75.8),Vector3(6.5,3.2,0.32),"#a85a55")
	for side in [-1,1]:
		_post(29.1+side*2.2,-74.0,3.0,RED)
		_lantern(29.1+side*2.2,3.25,-73.9,0.046)
		_sprite(BANK+"flower_bank.png",Vector3(side*14,0.45,-82.0),0.060)
		_sprite(ART+"bamboo_grove.png",Vector3(side*18.5,2.8,-60.3),0.051)
		_sprite(ART+"academy_terraces.png",Vector3(side*47,2.7,-82),0.100)
	put_placard("梁家书斋",Vector3(-29,3.04,-75.25),0.025)
	put_placard("祝庄喜门",Vector3(29,3.40,-75.25),0.025)
	put_placard("过花田 · 赴长亭",Vector3(0,2.10,-85.0),0.025)

func _gate_rail(id: String, at: Vector3) -> void:
	gates[id] = _obstacle(at+Vector3.UP*0.85,Vector3(3.20,1.70,0.12))
	beams[id] = _box(at+Vector3.UP*0.86,Vector3(3.20,0.14,0.13),RED)

func open_gate(id: String) -> void:
	if id.begins_with("start"):
		for marker in route_signs: marker.hide()
	gates[id].set_deferred("disabled",true)
	beams[id].hide()

func put_placard(words: String, at: Vector3, pitch: float) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 16
	label.outline_size = 3
	label.modulate = Color("#fff0c7")
	label.outline_modulate = Color("#513d51")
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.pixel_size = pitch
	label.position = at
	add_child(label)
	return label
