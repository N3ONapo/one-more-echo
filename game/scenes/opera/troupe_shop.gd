extends "res://scenes/campaign/room_world.gd"
const CastName := preload("res://scenes/teahouse/cast_name.gd")
## The troupe sells its provisions from the working deck between performances.

signal counter(id: StringName)

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Bill := preload("res://scenes/opera/opera_bill.gd")
const COUNTERS := {
	&"tea": Vector3(-4.57,0,-1.62),
	&"stones": Vector3(-0.90,0,-0.86),
	&"chest": Vector3(3.85,0,-1.62),
	&"board": Vector3(1.75,0,-7.27),
	&"listeners": Vector3(-4.05,0,-5.10),
	&"sticks": Vector3(4.3,0,3.8),
}
const TITLES := {&"tea":"热茶", &"stones":"亮石袋", &"chest":"行头箱"}
const EFFECTS := {&"tea":"回两格气血", &"stones":"补两颗亮石", &"chest":"两件选一件"}
const PRICES := Bill.PRICES
const GOODS := {
	&"tea": preload("res://art/campaign/ferry/rest_tea.png"),
	&"stones": preload("res://art/opera/shop/bright_stone_pouch.png"),
	&"chest": preload("res://art/campaign/ferry/troupe_chest.png")
}
const FABRICS := {&"tea":"#619998", &"stones":"#868db2", &"chest":"#bf7970"}

var manifest: Bill
var stock: Dictionary[StringName, Sprite3D] = {}
var placards: Dictionary[StringName, Label3D] = {}
var counter_labels: Dictionary[StringName, Label3D] = {}
var bow_sign: Label3D
var memory_lamps: Array[Sprite3D] = []
var patron_sign: Label3D
var nearby_counter: StringName
var patron_figure := preload("res://scenes/opera/patron_figure.gd").new()

func setup(bill: Bill) -> void:
	if manifest == null:
		_build_boat()
		for id: StringName in TITLES:
			_stall(id)
		_bow()
	refresh(bill)

func refresh(bill: Bill) -> void:
	manifest = bill
	_exit_points.clear()
	for id: StringName in TITLES:
		var bought: bool = manifest.sold.has(id)
		stock[id].frame = 1 if bought else 0
		placards[id].text = "%s　%s" % [TITLES[id], "售完" if bought else "%d钱" % PRICES[id]]
		placards[id].modulate = Color("#e2c9aa") if bought else Color("#fff0bd")
		counter_labels[id].text = "下站再来" if bought else "E " + EFFECTS[id]
		counter_labels[id].visible = nearby_counter == id
		if not bought:
			_exit_points[id] = COUNTERS[id]
	_exit_points[&"board"] = COUNTERS[&"board"]
	_exit_points[&"listeners"] = COUNTERS[&"listeners"]
	if not bill.blessings.is_empty(): _exit_points[&"sticks"] = COUNTERS[&"sticks"]
	patron_sign.visible = not bill.blessings.is_empty()
	if bill.blessings.is_empty(): patron_figure.hide()
	else: patron_figure.show_patron(bill.blessings.back())
	for i in memory_lamps.size():
		memory_lamps[i].modulate = Color.WHITE if i<bill.reported else Color("#526173")
	bow_sign.text = "船头排戏" if bill.done < 2 else "末场开船"

func get_exit_points() -> Dictionary:
	return _exit_points

func _counter_at(at: Vector3) -> StringName:
	var best: StringName = &""
	var reach := 1.95
	for id: StringName in COUNTERS:
		var dest: Vector3 = COUNTERS[id]
		var gap := Vector2(dest.x-at.x,dest.z-at.z).length()
		if gap < reach:
			best = id
			reach = gap
	return best

func hint(at: Vector3) -> String:
	if manifest == null:
		return ""
	var id := _counter_at(at)
	if nearby_counter != id:
		if counter_labels.has(nearby_counter): counter_labels[nearby_counter].hide()
		nearby_counter = id
		if counter_labels.has(id): counter_labels[id].show()
	if id == &"":
		return "逛行头铺　·　船头按 E 排戏"
	if id == &"board":
		return "E　选下一出" if manifest.done < 2 else "E　取末场戏票"
	if id == &"listeners": return "E　与鼓师说说四响匣和上趟的戏"
	if id == &"sticks": return "E　问签，听神仙说一拍" if not manifest.blessings.is_empty() else "签筒未开　·　第一出揭幕后请神"
	if manifest.sold.has(id):
		return TITLES[id] + "已售完　船头可以排戏"
	if manifest.coins < PRICES[id]:
		return "%s要%d钱　身上只有%d钱" % [TITLES[id],PRICES[id],manifest.coins]
	return "E 买%s　%d钱　%s" % [TITLES[id],PRICES[id],EFFECTS[id]]

func interact(at: Vector3) -> bool:
	var id := _counter_at(at)
	if manifest == null or id == &"":
		return false
	if id == &"sticks" and manifest.blessings.is_empty(): return false
	if id == &"board" or not manifest.sold.has(id):
		counter.emit(id)
	return true

func _build_boat() -> void:
	_horizon(&"ferry")
	# A stepped hull narrows to the bow. Every tread and rail has a matching collider.
	var stretches := [[-8.50,-6.50,3.45],[-6.50,-4.50,5.05],[-4.50,4.50,6.64],[4.50,7.60,5.45]]
	for leg in stretches:
		var far: float = leg[0]
		var near_z: float = leg[1]
		var half: float = leg[2]
		var middle := (far+near_z)*0.5
		_floor(Vector3(0,-0.22,middle),Vector3(half*2,0.44,near_z-far),"set_planks","#f7dfc3")
		for sign_x: float in [-1.0,1.0]:
			var flank := sign_x*(half-0.03)
			_rail(flank,far,near_z)
			_obstacle(Vector3(flank,0.53,middle),Vector3(0.18,1.06,near_z-far))
			_box(Vector3(flank,0.04,middle),Vector3(0.17,0.11,near_z-far),BRASS)
	for i in range(1,stretches.size()):
		var edge: float = stretches[i][0]
		var inner := minf(stretches[i-1][2],stretches[i][2])
		var outer := maxf(stretches[i-1][2],stretches[i][2])
		_barrier_segment(-outer,-inner,edge)
		_barrier_segment(inner,outer,edge)
	_barrier_segment(-3.45,3.45,-8.52)
	_barrier_segment(-5.45,5.45,7.62)
	_sprite(BANK+"flower_bank.png",Vector3(-8.65,0.52,2.53),0.040)
	_sprite(BANK+"willow.png",Vector3(-11.42,3.12,-1.27),0.060)
	_sprite(BANK+"awning_boat.png",Vector3(10.43,0.02,1.64),0.069,-0.40)
	_sprite(SET+"canal_bridge.png",Vector3(-14.1,1.25,-13.86),0.081,0.28)
	# The gangplank and wharf stay outside the rail while the troupe takes on stock.
	_box(Vector3(-9.00,-0.25,1.42),Vector3(4.40,0.40,15.2),WOOD,"set_planks")
	_quay_standard(Vector3(-7.57, -0.04, -1.88), 0.49)
	for z in [-5.58,-0.18,5.22]:
		_post(-8.65,z,1.25,WOOD)
	_sprite(SET+"creels.png",Vector3(-8.04,0.47,0.08),0.036,0.13)
	_sprite(SET+"drying_net.png",Vector3(-9.61,1.22,-2.7),0.036,-0.15)
	_lantern(5.83,2.92,1.34,0.034)
	_post(5.96,1.31,3.63,DARK)
	_box(Vector3(5.71,3.44,1.34),Vector3(0.63,0.09,0.11),WOOD)
	_lantern_cast(5.62,1.41,0.043)
	var desk: Vector3 = COUNTERS[&"listeners"]
	_box(desk+Vector3(0,0.82,0.28),Vector3(1.95,0.10,0.60),"#b99075","timber")
	for edge: float in [-0.89,0.89]:
		_box(desk+Vector3(edge,0.39,0.25),Vector3(0.095,0.78,0.095),DARK)
		_box(desk+Vector3(edge,1.57,-0.70),Vector3(0.09,3.14,0.10),WOOD)
	_box(desk+Vector3(0,3.12,-0.69),Vector3(2.12,0.12,0.11),DARK)
	var elder := _sprite("res://art/campaign/ferry/old_drummer.png",desk+Vector3(-0.5,0.88,-0.36),0.0196)
	elder.hframes = 3
	CastName.above(elder,&"old_drummer")
	var child := _sprite("res://art/teahouse/actors/ribbon_girl.png",desk+Vector3(1.28,0.625,0.14),1.25 / 84.0)
	child.hframes = 3
	CastName.above(child,&"ribbon_girl")
	_letter(desk+Vector3(0,0.57,0.29),"灯案",0.025)
	for i in 3:
		memory_lamps.append(_sprite(BANK+"paper_lantern_small.png",desk+Vector3(i*0.55-0.55,2.8,-0.66),0.033))
	var shrine: Vector3 = COUNTERS[&"sticks"]
	_box(shrine+Vector3.UP*0.60,Vector3(0.85,1.18,0.62),DARK,"timber")
	for i in 4:
		_box(shrine+Vector3(i*0.13-0.20,1.43,0.03),Vector3(0.06,0.5+(i%2)*0.16,0.08),BRASS)
	patron_sign = _letter(shrine+Vector3(0,0.75,0.42),"签筒 · 问神",0.019)
	add_child(patron_figure)
	patron_figure.position = shrine+Vector3(0,2.10,-0.16)

func _stall(id: StringName) -> void:
	var p: Vector3 = COUNTERS[id]
	var sewing := [&"tea",&"stones",&"chest"].find(id)
	var width := 2.82
	var canopy_color: String = FABRICS[id]
	var surface_y := 1.02
	_box(p+Vector3.UP*(surface_y-0.07),Vector3(width,0.14,1.22),"#c69b82","timber")
	_box(p+Vector3(0,0.53,-0.04),Vector3(width-0.24,0.88,0.97),WOOD,"timber")
	_box(p+Vector3(0,0.60,0.51),Vector3(width-0.23,0.49,0.055),canopy_color)
	_obstacle(p+Vector3.UP*0.51,Vector3(width,1.02,1.22))
	_cast_shadow(p.x+0.13,p.z+0.18,Vector2(3.04,1.55),-0.07)
	for side: float in [-1.0,1.0]:
		var off := p+Vector3(side*(width*0.45),1.49,-0.62)
		_box(off,Vector3(0.12,2.98,0.14),WOOD)
	var canopy := _box(p+Vector3(0,2.95,-0.17),Vector3(width+0.24,0.13,1.86),canopy_color,"awning_cloth")
	canopy.rotation.x = 0.085
	_box(p+Vector3(0,2.81,0.72),Vector3(width+0.24,0.19,0.14),canopy_color)
	var fascia := _sprite("res://art/opera/shop/embroidered_valances.png",p+Vector3(0,2.96,0.81),0.027)
	fascia.hframes = 3
	fascia.frame = sewing
	var skirt := _sprite("res://art/opera/shop/embroidered_fronts.png",p+Vector3(0,0.56,0.59),0.024)
	skirt.hframes = 3
	skirt.frame = sewing
	_box(p+Vector3(0,2.51,0.73),Vector3(1.90,0.43,0.10),"#806757")
	_box(p+Vector3(0,2.51,0.79),Vector3(1.83,0.36,0.035),"#504452")
	placards[id] = _letter(p+Vector3(0,2.50,0.82),"",0.017)
	counter_labels[id] = _letter(p+Vector3(0,1.13,0.66),"",0.014)
	counter_labels[id].outline_size = 5
	counter_labels[id].outline_modulate = Color("#4e4853")
	var goods := Sprite3D.new()
	goods.name = String(id).capitalize()+"Stock"
	goods.texture = GOODS[id]
	goods.hframes = 2
	goods.pixel_size = 0.022 if id != &"chest" else 0.025
	goods.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	goods.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	goods.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	goods.position = p+Vector3(0,surface_y+goods.texture.get_height()*goods.pixel_size*0.5,0.1)
	add_child(goods)
	stock[id] = goods

func _bow() -> void:
	var p: Vector3 = COUNTERS[&"board"]
	for dx in [-1.44,1.44]:
		_post(p.x+dx,p.z,3.22,TEAL)
		_lantern(p.x+dx,2.27,p.z+0.06,0.024)
	_box(p+Vector3.UP*3.10,Vector3(3.28,0.17,0.44),WOOD)
	_box(p+Vector3.UP*2.61,Vector3(2.52,0.75,0.18),DARK)
	bow_sign = _letter(p+Vector3(0,2.61,0.11),"",0.032)
	_box(p+Vector3(0,1.04,0),Vector3(1.86,0.59,0.14),TEAL)
	_letter(p+Vector3(0,1.04,0.10),"E 选戏",0.025)
	_box(p+Vector3.UP*0.55,Vector3(0.16,1.1,0.17),WOOD)

func _letter(at: Vector3, line: String, pitch: float) -> Label3D:
	var plaque := Label3D.new()
	plaque.font = FACE
	plaque.font_size = 16
	plaque.outline_size = 0
	plaque.text = line
	plaque.position = at
	plaque.pixel_size = pitch
	plaque.modulate = Color("#fff0bf")
	plaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(plaque)
	return plaque
