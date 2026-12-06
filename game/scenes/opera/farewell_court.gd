extends "res://scenes/campaign/room_world.gd"
## A freestanding wedding pavilion, with a bamboo gallery and an apricot gallery.
const ORIGIN := Vector3(96,0,-97)
const START := Vector3(0,0,8.2)
const GATE := Vector3(0,0,2.8)
const MASTER := Vector3(0,0,-5.2)
const EXIT := Vector3(0,0,-8.0)
const ART := "res://art/opera/liang_zhu/"
const Screen := preload("res://art/opera/elites/letter_court_screens.png")
const Face := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
var exit_sign: Label3D
var panels: Array[Sprite3D] = []
var lamps: Array[Sprite3D] = []

func build() -> void:
	position=ORIGIN
	# 23 metres between rails, with a 6-metre central court and two covered walks.
	_box(Vector3(0,-0.22,0),Vector3(24,0.44,20),"#d9b49f","set_planks")
	_obstacle(Vector3(0,-0.25,0),Vector3(24,0.5,20))
	_box(Vector3(0,0.014,0),Vector3(9.8,0.025,19.4),"#d1b7a7","flagstones")
	for side in [-1,1]:
		_box(Vector3(side*5.05,0.032,0),Vector3(0.18,0.02,19.2),"#a76664" if side>0 else "#789c92")
		_obstacle(Vector3(side*11.75,1.58,0),Vector3(0.36,3.16,20.1))
		_box(Vector3(side*11.70,0.60,0),Vector3(0.24,1.18,20),"#c9927f","timber")
		_box(Vector3(side*11.70,1.29,0),Vector3(0.40,0.20,20),"#965f65","timber")
		for z in [-9,-3,3,9]:
			_post(side*11.5,z,2.4,RED)
		for z in [-5.1,2.6]:
			_box(Vector3(side*8.3,3.63,z),Vector3(5.9,0.17,0.19),"#926c6d","timber")
			_post(side*5.7,z,3.65,RED)
			_obstacle(Vector3(side*5.7,1.70,z),Vector3(0.28,3.4,0.28))
			var lit := _sprite(BANK+"paper_lantern_large.png",Vector3(side*6.20,3.11,z),0.030)
			lamps.append(lit)
		# Two low screens break sight from the centre. Players can pass on either side.
		var panel := _screen(Vector3(side*4.55,1.24,-0.85),0 if side<0 else 1,0.034,0.12*side)
		panels.append(panel)
		var blocker := _obstacle(Vector3(side*4.55,1.17,-0.85),Vector3(2.08,2.34,0.31))
		blocker.get_parent().add_to_group(&"wedding_paper_screen")
		_sprite(ART+"bamboo_grove.png",Vector3(side*14.2,3.0,-2.5),0.064)
		_sprite(ART+"rapeseed_terraces.png",Vector3(side*17.0,2.05,-16.3),0.083)
	_obstacle(Vector3(0,1.64,9.88),Vector3(24,3.28,0.4))
	_obstacle(Vector3(0,1.64,-9.88),Vector3(24,3.28,0.4))
	for z in [-9.75,9.75]:
		_box(Vector3(0,0.63,z),Vector3(23.5,1.25,0.30),"#e1c5b0")
		_box(Vector3(0,1.31,z),Vector3(23.5,0.16,0.38),DARK,"timber")
	# The entrance is visible from the starting terrace, then frames the court as one walks in.
	for side in [-1,1]:
		_post(side*2.80,4.35,3.71,RED)
		_obstacle(Vector3(side*2.8,1.84,4.35),Vector3(0.34,3.68,0.34))
		_box(Vector3(side*3.68,2.92,4.35),Vector3(1.40,1.15,0.12),"#ad6468")
		_screen(Vector3(side*8.55,2.12,-8.32),0 if side<0 else 1,0.055,-0.14*side)
	_box(Vector3(0,3.66,4.35),Vector3(7.56,0.26,0.37),"#895e65","timber")
	_box(Vector3(0,3.92,4.35),Vector3(7.94,0.15,0.55),"#697e7b")
	_name("双笺长庭",Vector3(0,3.23,4.57),0.025)
	# The top of the distant pavilion and the sides of the sealing screen are real stage landmarks.
	_sprite(ART+"farewell_pavilion.png",Vector3(0,4.0,-12.15),0.094)
	_sprite(ART+"academy_terraces.png",Vector3(0,4.35,-18.5),0.126)
	for side in [-1,1]:
		_post(side*4.8,-8.43,4.1,RED)
		_lantern(side*4.38,3.58,-8.37,0.039)
	_box(Vector3(0,0.035,-7.82),Vector3(3.35,0.05,2.45),"#bc897b","set_planks")
	exit_sign=_name("归亭门",Vector3(0,2.50,-9.13),0.024)
	exit_sign.hide()

func _screen(at: Vector3, picture: int, pitch: float, yaw: float) -> Sprite3D:
	var sprite:=Sprite3D.new()
	sprite.texture=Screen
	sprite.hframes=2
	sprite.frame=picture
	sprite.pixel_size=pitch
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.position=at
	sprite.rotation.y=yaw
	add_child(sprite)
	return sprite

func _name(words: String, at: Vector3, pitch: float) -> Label3D:
	var label:=Label3D.new()
	label.text=words
	label.font=Face
	label.font_size=16
	label.pixel_size=pitch
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.modulate=Color("#ffe1ac")
	label.outline_size=3
	label.position=at
	add_child(label)
	return label

func in_ring(feet: Vector3) -> bool:
	var p:=to_local(feet)
	return absf(p.x)<11.6 and p.z<=GATE.z and p.z>=-9.65

func light_gallery(remaining: int, floral: bool) -> void:
	for i in lamps.size():
		var matching: bool = (i>=2)==floral
		lamps[i].modulate=Color("#ffe8aa") if remaining<3 and matching else Color.WHITE

func open_exit() -> void:
	exit_sign.show()
	for lamp in lamps: lamp.modulate=Color("#ffedbd")
