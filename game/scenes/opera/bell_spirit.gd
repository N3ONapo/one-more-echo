extends "res://scenes/campaign/road_target.gd"
## A bell draws the water to the place where it first saw the player.
signal broken
signal warned

const CLOSED := preload("res://art/opera/white_snake/wave_closed.png")
const GOLD := preload("res://art/opera/white_snake/wave_open.png")
var player: CharacterBody3D
var face := Sprite3D.new()
var warning: Sprite3D
var tone := AudioStreamPlayer3D.new()
var center: Vector3
var ringing := 0
var resting := 0
var age := 0.0
var active := false
var broken_already := false
var warning_beats := 2

func setup(hero: CharacterBody3D, at: Vector3, stage, grade: int) -> void:
	player = hero
	center = at + Vector3.UP * 1.10
	warning_beats = 3 if grade == 0 else 2
	position = center
	fit(Vector3(1.60,1.50,0.8))
	face.texture = CLOSED
	face.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	face.pixel_size = 0.043
	face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(face)
	var bell: Sprite3D = stage._sprite(self,"res://art/campaign/road/side_gong.png",Vector3(0.78,0.64,-0.06),0.014)
	bell.hframes=2
	bell.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	warning = stage._sprite(stage,"res://art/campaign/road/strike_ring.png",Vector3.ZERO,0.06)
	warning.rotation.x = -PI*0.5
	warning.hide()
	tone.stream = preload("res://audio/sfx/bright_chime.wav")
	tone.volume_db = -13
	tone.unit_size = 6.0
	add_child(tone)
	struck.connect(_hit_bell)

func _physics_process(delta: float) -> void:
	if not active or broken_already:
		return
	age += delta
	position = center + Vector3(sin(age*1.7)*0.93,sin(age*2.1)*0.20,0.0)

func on_beat() -> void:
	if not active or broken_already:
		return
	if ringing > 0:
		ringing -= 1
		if ringing == 0:
			var d := player.global_position - warning.global_position
			if Vector2(d.x,d.z).length() < 1.4: player.take_hit(1)
			warning.hide()
			face.texture = CLOSED
			resting = 1
		return
	if resting > 0:
		resting -= 1
	elif player.global_position.distance_to(global_position) < 7.4:
		ringing = warning_beats
		warning.global_position = player.global_position + Vector3.UP*0.045
		warning.show()
		face.texture = GOLD
		tone.play()
		warned.emit()

func _hit_bell(_on_beat: bool, _charged: bool) -> void:
	if not active or broken_already or ringing == 0:
		return
	broken_already = true
	active = false
	collision_layer = 0
	warning.hide()
	preload("res://scenes/teahouse/encounter_exit.gd").play(face,get_parent_node_3d())
	hide()
	broken.emit()
