extends "res://scenes/campaign/road_target.gd"
signal lantern_caught
## A river shadow swims across the approach, gathers itself, then lunges.
const CARP := preload("res://art/opera/white_snake/tide_carp.png")
enum Motion { PATROL, WARN, LUNGE, RETURN }

var player: CharacterBody3D
var visual := Sprite3D.new()
var home: Vector3
var target: Vector3
var motion := Motion.PATROL
var health := 2
var timer := 0.0
var age := 0.0
var active := true
var gentle := false
var landed := false
var lantern: Node3D
var hunting_lantern := false
var warning_time := 0.75

func setup(hero: CharacterBody3D, origin: Vector3, practice: bool) -> void:
	player = hero
	home = origin + Vector3.UP * 0.9
	position = home
	age = absf(origin.z)
	gentle = practice
	fit(Vector3(1.15,1.15,0.72))
	visual.texture = CARP
	visual.hframes = 5
	visual.pixel_size = 0.035
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.modulate = Color.WHITE
	add_child(visual)
	struck.connect(_hurt)

func _physics_process(delta: float) -> void:
	if not active or health <= 0:
		return
	timer = maxf(0.0,timer - delta)
	age += delta
	var feet := get_parent_node_3d().to_local(player.global_position)
	var chest := feet + Vector3.UP * 0.85
	match motion:
		Motion.PATROL:
			visual.frame = floori(age*3.8)%2
			position = home + Vector3(sin(age * 2.0) * 0.7, sin(age * 3.4) * 0.15,0)
			hunting_lantern = is_instance_valid(lantern) and global_position.distance_to(lantern.global_position) < position.distance_to(chest)
			var prey := get_parent_node_3d().to_local(lantern.global_position) if hunting_lantern else chest
			if timer <= 0.0 and position.distance_to(prey) < 4.1:
				target = prey
				visual.frame = 2
				visual.modulate = Color("#ffcf86")
				timer = warning_time
				motion = Motion.WARN
		Motion.WARN:
			if timer <= 0.0:
				motion = Motion.LUNGE
				visual.frame = 3
				landed = false
		Motion.LUNGE:
			position = position.move_toward(target, delta * 5.6)
			if not landed and position.distance_to(chest) < 1.05:
				landed = true
				if not gentle:
					player.take_hit(1)
			elif not landed and hunting_lantern and global_position.distance_to(lantern.global_position) < 1.30:
				landed = true
				lantern_caught.emit()
			if position.is_equal_approx(target) or landed:
				motion = Motion.RETURN
				visual.frame = 4
				visual.modulate = Color.WHITE
		Motion.RETURN:
			position = position.move_toward(home, delta * 2.8)
			if position.is_equal_approx(home):
				timer = 1.6
				motion = Motion.PATROL

func _hurt(on_beat: bool, charged: bool) -> void:
	if not active or health <= 0:
		return
	health = maxi(0, health - (2 if charged or on_beat else 1))
	if health == 0:
		collision_layer = 0
		preload("res://scenes/teahouse/encounter_exit.gd").play(visual,get_parent_node_3d())
		hide()
	else:
		motion = Motion.RETURN
		visual.frame = 4
		visual.modulate = Color("#ffc2a2")
