extends Node3D
## The lower and upper flood platforms share a runnable lock and two approaches.
signal cue(icon: StringName, words: String)
signal upper_reached

const SHADOW := preload("res://scenes/opera/water_shadow.gd")
const TARGET := preload("res://scenes/campaign/road_target.gd")
const SET := "res://art/campaign/sets/"
const UPPER := Vector3(45,0,-53)
const WINCH := Vector3(15.4,0,-23.1)
const INBOUND: Array[Vector3] = [Vector3(3.35,0,-21.0),Vector3(9.2,0,-21.0),WINCH,
	Vector3(15.4,0,-32.9),Vector3(24,0,-34.0),Vector3(24,0,-43.0),Vector3(33,0,-43),
	Vector3(33,0,-34.0),Vector3(45,0,-34.0),Vector3(45,0,-47.8)]
const OUTBOUND: Array[Vector3] = [Vector3(45,0,-56),Vector3(33,0,-56),Vector3(12.2,0,-56),
	Vector3(12.2,0,-38.5),Vector3(7.1,0,-38.5)]
var stage
var hero: CharacterBody3D
var grade: int
var begun := false
var wound := false
var lowered := false
var arrived := false
var active := false
var entrance: CollisionShape3D
var exit_gate: CollisionShape3D
var chain: MeshInstance3D
var chain_out: MeshInstance3D
var bridge: MeshInstance3D
var bridge_floor: CollisionShape3D
var bridge_stop: CollisionShape3D
var rope: StaticBody3D
var winch_glow: Sprite3D
var enemies: Array[StaticBody3D] = []

func setup(owner_stage, avatar: CharacterBody3D, level: int) -> void:
	stage=owner_stage
	hero=avatar
	grade=level
	stage._deck(Vector3(10.2,0,-21.0),Vector2(11.25,3.5),true)
	stage._deck(Vector3(15.45,0,-23.05),Vector2(5.25,6.75),false)
	stage._deck(Vector3(15.45,0,-32.88),Vector2(5.25,5.80),false)
	# Two mangled pontoons leave an open boatyard in the middle of the turn.
	stage._deck(Vector3(19.8,0,-34),Vector2(12.65,4.4),true)
	stage._deck(Vector3(24,0,-38.45),Vector2(4.2,10.5),true)
	stage._deck(Vector3(28.5,0,-43),Vector2(13.1,4.2),true)
	stage._deck(Vector3(33,0,-38.45),Vector2(4.2,10.5),true)
	stage._deck(Vector3(39,0,-34),Vector2(15.95,4.4),true)
	stage._deck(Vector3(45,0,-40.1),Vector2(4.55,13.1),false)
	stage._deck(UPPER,Vector2(10.4,13.0),false)
	stage._deck(Vector3(26.0,0,-56),Vector2(28.0,3.72),true)
	stage._deck(Vector3(12.2,0,-47.23),Vector2(3.82,20.5),true)
	stage._deck(Vector3(9.3,0,-38.5),Vector2(7.6,3.4),true)
	for side: float in [-1.0,1.0]:
		stage._rail(Vector3(9.0,0,-21.0+1.71*side),Vector2(7.6,0.1))
		stage._rail(Vector3(19.35,0,-34+2.13*side),Vector2(4.90,0.10))
		stage._rail(Vector3(24+2.03*side,0,-38.5),Vector2(0.10,4.35))
		stage._rail(Vector3(33+2.03*side,0,-38.5),Vector2(0.10,4.35))
		stage._rail(Vector3(38.8,0,-34+2.13*side),Vector2(6.9,0.10))
		stage._rail(Vector3(45+2.22*side,0,-41.3),Vector2(0.1,9.5))
		stage._rail(Vector3(26.0,0,-56+1.79*side),Vector2(22.5,0.1))
		stage._rail(Vector3(12.2+1.85*side,0,-47.35),Vector2(0.1,14.9))
	entrance=stage._solid(Vector3(5.13,0.66,-21.0),Vector3(0.15,1.45,3.67))
	chain=stage._box(self,Vector3(5.13,0.58,-21.0),Vector3(0.14,0.14,3.55),Color("#ae7967"))
	exit_gate=stage._solid(Vector3(39.87,0.66,-56),Vector3(0.16,1.5,3.92))
	chain_out=stage._box(self,Vector3(39.87,0.58,-56),Vector3(0.14,0.14,3.76),Color("#ae7967"))
	var span:=Vector3(3.65,0.32,3.555)
	bridge=stage._box(self,Vector3(15.45,-0.16,-28.2025),span,Color("#ecc294"),SET+"set_planks.png")
	bridge_floor=stage._solid(bridge.position,span)
	bridge_floor.disabled=true
	bridge.rotation.x=-1.08
	bridge.position.y=1.55
	bridge_stop=stage._solid(Vector3(15.45,0.76,-26.15),Vector3(4.7,1.6,0.12))
	var winch: Sprite3D=stage._sprite(self,SET+"bridge_winch.png",WINCH+Vector3(-0.85,0.84,0),0.039)
	winch.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	winch_glow=stage._sprite(self,stage.BANK+"river_lamp_small.png",WINCH+Vector3(-0.8,1.95,0),0.032)
	winch_glow.modulate=Color("#8995aa")
	rope=TARGET.new()
	add_child(rope)
	stage._box(self,Vector3(18.0,1.50,-26.95),Vector3(0.20,3.0,0.22),Color("#987568"))
	stage._box(self,Vector3(17.43,3.09,-26.95),Vector3(1.62,0.20,0.22),Color("#b07a5f"))
	rope.position=Vector3(17.32,2.69,-26.68)
	rope.fit(Vector3(1.0,0.95,0.6))
	rope.collision_layer=0
	stage._sprite(rope,"res://art/campaign/finale/red_rope.png",Vector3.ZERO,0.048).billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	rope.struck.connect(_release_span)
	stage._sprite(self,stage.ART+"monastery_bluff.png",Vector3(42.1,6.52,-71.4),0.146)
	for at in [Vector3(19.7,1.42,-26.7),Vector3(39.3,1.76,-52.4),Vector3(50.7,1.76,-56.8)]:
		stage._sprite(self,stage.ART+"flood_gauge.png",at,0.049)
	stage._sprite(self,stage.ART+"jinshan.png",Vector3(50.7,4.25,-67.0),0.102)
	stage._sprite(self,stage.BANK+"opera_flags.png",Vector3(41.7,2.0,-42.0),0.050)
	stage._sprite(self,stage.BANK+"awning_boat.png",Vector3(28.25,0.24,-37.7),0.07)
	stage._sprite(self,stage.BANK+"willow.png",Vector3(16.8,2.5,-48.3),0.05)
	stage._sprite(self,stage.BANK+"river_lamp.png",OUTBOUND.back()+Vector3(1.4,0.77,0),0.05)

func start() -> void:
	begun=true
	active=true
	entrance.set_deferred("disabled",true)
	chain.hide()
	cue.emit(&"gate","沿右堤找绞盘　E 绞紧浮索")

func activate_winch(at: Vector3) -> void:
	if not begun or wound or not active or not stage._near(at,WINCH):return
	wound=true
	winch_glow.modulate=Color.WHITE
	rope.collision_layer=4
	cue.emit(&"wave","瞄准高桩红绳　左键放桥")

func _release_span(_on_beat: bool,_charged: bool) -> void:
	if not active or not wound or lowered:return
	lowered=true
	rope.collision_layer=0
	rope.hide()
	bridge.rotation.x=0.0
	bridge.position.y=-0.16
	bridge_floor.set_deferred("disabled",false)
	bridge_stop.set_deferred("disabled",true)
	_spawn(Vector3(23.5,0,-36.3))
	if grade>0:_spawn(Vector3(33,0,-40.6))
	cue.emit(&"dodge","桥放下了　过浮桥，绕过船桅向北登台")

func _spawn(at: Vector3) -> void:
	var shadow=SHADOW.new()
	add_child(shadow)
	shadow.setup(hero,at,grade==0)
	shadow.warning_time=1.13 if grade==0 else 0.78
	enemies.append(shadow)

func _physics_process(_delta: float) -> void:
	if not active or not begun or arrived or not lowered:return
	var at:=to_local(hero.global_position)
	if at.z<UPPER.z+5.9 and absf(at.x-UPPER.x)<4.8 and at.y>=-0.12:
		arrived=true
		_retire()
		upper_reached.emit()

func _retire() -> void:
	for enemy in enemies:
		enemy.active=false
		enemy.collision_layer=0
		enemy.hide()
	enemies.clear()

func open_return() -> void:
	exit_gate.set_deferred("disabled",true)
	chain_out.hide()
	_spawn(Vector3(23.0,0,-56.0))

func set_active(value: bool) -> void:
	active=value
	for enemy in enemies:enemy.active=value

func markers() -> Dictionary:
	if not wound:return {&"gate":to_global(WINCH)}
	if not lowered:return {&"wave_eye":rope.global_position}
	return {&"wave_eye":to_global(UPPER+Vector3.BACK*5.7)}
