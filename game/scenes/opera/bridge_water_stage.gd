extends Node3D
## Water-theatre island. The travelling company has two stone flag stages and
## one large public floor. The gate behind the audience opens onto a real dock.
const CENTER := Vector3(32.0, 0.0, -100.1)
const SIZE := Vector2(21.6,17.6)
const ENTRY := Vector3(32.0,0.02,-100.65)
const BOARD := Vector3(32.0,0.0,-89.55)
const BOSS := Vector3(32.0,0.0,-110.0)
const FRONT := -108.9
const BACK := -91.3
const FLAG_X := 4.6

var gate: CollisionShape3D
var bar: MeshInstance3D
var boat: Sprite3D
var boat_label: Label3D
var gate_open := false

func build(stage) -> void:
	stage._deck(CENTER, SIZE, true)
	stage._deck(Vector3(CENTER.x,0,-89.65),Vector2(4.4,3.9),true)
	var plank: String = stage.SET + "set_planks.png"
	var paving: String = stage.TEA + "teacourt_paving.png"
	# Distinct thin straight seams across the public floor make sideways and
	# longitudinal movement readable while the water pattern remains legible.
	for z in [-104.7,-95.2]:
		stage._box(self,Vector3(CENTER.x,0.019,z),Vector3(21.15,0.018,0.11),Color("#caab7a"),plank)
	stage._box(self,Vector3(CENTER.x,0.017,CENTER.z),Vector3(0.10,0.016,17.35),Color("#cfac80"),plank)
	for side: float in [-1.0,1.0]:
		var edge: float = CENTER.x + side*10.76
		stage._rail(Vector3(edge,0,CENTER.z),Vector2(0.14,17.55))
		stage._rail(Vector3(CENTER.x+side*6.50,0,BACK),Vector2(8.52,0.16))
		stage._rail(Vector3(CENTER.x+side*2.16,0,-89.4),Vector2(0.15,3.65))
		# Side galleries face one another beyond the playable railings.
		for row in 2:
			var x := edge + side*(0.7+float(row)*0.93)
			stage._box(self,Vector3(x,0.19+row*0.22,CENTER.z-1.4),Vector3(1.0,0.38+row*0.44,10.6),Color("#997d6d"),plank)
		var gallery_x := edge + side*1.18
		for z in [-106.0,-98.0]:
			stage._box(self,Vector3(gallery_x,1.48,z),Vector3(0.18,2.96,0.18),Color("#9b6256"),plank)
		stage._box(self,Vector3(gallery_x,2.94,-102.0),Vector3(2.4,0.18,9.4),Color("#76979d"),plank)
		stage._box(self,Vector3(gallery_x-side*1.12,2.83,-102.0),Vector3(0.14,0.13,9.4),Color("#be8d66"),plank)
		var bank_x: float = BOSS.x + side*FLAG_X
		stage._box(self,Vector3(bank_x,-0.37,BOSS.z-0.38),Vector3(2.65,0.75,2.33),Color("#b3c2c6"),paving)
		stage._box(self,Vector3(bank_x,-0.05,BOSS.z-0.38),Vector3(2.85,0.11,2.50),Color("#c8b8a0"),paving)
		var banner_x := BOSS.x+side*7.1
		stage._box(self,Vector3(banner_x,1.62,BOSS.z-1.45),Vector3(0.19,4.1,0.19),Color("#934f4a"),plank)
		stage._box(self,Vector3(banner_x,3.45,BOSS.z-1.45),Vector3(1.25,0.12,0.15),Color("#855b54"),plank)
		stage._sprite(self,stage.BANK+"paper_lantern_large.png",Vector3(banner_x-side*0.46,2.69,BOSS.z-1.38),0.026)
		stage._sprite(self,stage.BANK+"lotus.png",Vector3(BOSS.x+side*8.7,-0.32,BOSS.z-1.4),0.090)
	# A low coping leaves the actors and the approaching crest in clear view.
	stage._box(self,Vector3(CENTER.x,0.12,FRONT),Vector3(21.6,0.24,0.2),Color("#bf9d76"),plank)
	stage._solid(Vector3(CENTER.x,0.48,FRONT), Vector3(21.6,0.96,0.14))
	stage._sprite(self,stage.SET+"canal_bridge.png",Vector3(BOSS.x+1.7,1.2,BOSS.z-10.9),0.115)
	stage._sprite(self,stage.BANK+"willow.png",Vector3(BOSS.x-11.6,2.58,BOSS.z-4.3),0.072)
	boat = stage._sprite(self,stage.BANK+"awning_boat.png", BOARD+Vector3(3.4,0.38,1.62),0.062)
	boat.hide()
	stage._sprite(self,stage.BANK+"river_lamp.png",BOARD+Vector3(1.26,0.7,0.15),0.043)
	bar = stage._box(self,Vector3(CENTER.x,1.0,BACK),Vector3(4.45,0.26,0.18),Color("#a96755"),plank)
	gate = stage._solid(Vector3(CENTER.x,0.99,BACK), Vector3(4.45,1.98,0.22))
	boat_label = Label3D.new()
	boat_label.text = "回船埠"
	boat_label.font = stage.FACE
	boat_label.font_size = 16
	boat_label.pixel_size = 0.024
	boat_label.outline_size = 3
	boat_label.modulate = Color("#ffdfab")
	boat_label.position = BOARD+Vector3(0,2.2,0.12)
	boat_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	boat_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(boat_label)

func open_dock() -> void:
	gate_open = true
	gate.set_deferred("disabled",true)
	bar.hide()
	boat.show()
