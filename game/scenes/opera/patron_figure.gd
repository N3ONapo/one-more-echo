extends Sprite3D
## Painted opera figures are used for the shrine and the patron's first appearance.
const CastName := preload("res://scenes/teahouse/cast_name.gd")
const ART := preload("res://art/opera/patron_figures.png")
const PATRONS: Array[StringName] = [&"flute",&"fire_wheels",&"brocade",&"thunder"]
const GESTURES := preload("res://art/opera/patron_gestures.png")
const SOUNDS := {
	&"flute": preload("res://audio/sfx/patron_flute.wav"),
	&"fire_wheels": preload("res://audio/sfx/patron_fire_wheels.wav"),
	&"brocade": preload("res://audio/sfx/patron_brocade.wav"),
	&"thunder": preload("res://audio/sfx/patron_thunder.wav"),
}
const DURATION := 1.20
var plate: Label3D
var gesture: Sprite3D
var elapsed := 0.0
var origin := Vector3.ZERO
var right := Vector3.RIGHT

func _ready() -> void:
	set_process(false)

func show_patron(id: StringName) -> void:
	texture = ART
	hframes = 4
	frame = PATRONS.find(id)
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pixel_size = 0.0175
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	if not plate: plate = CastName.above(self,id)
	plate.who = id
	plate.text = CastName.NAMES[id]
	show()

func enter_stage(id: StringName, viewer: Vector3) -> void:
	show_patron(id)
	billboard = BaseMaterial3D.BILLBOARD_DISABLED
	look_at(Vector3(viewer.x,global_position.y,viewer.z),Vector3.UP,true)
	origin = global_position
	right = global_basis.x
	gesture = Sprite3D.new()
	gesture.texture = GESTURES
	gesture.hframes = 8
	gesture.vframes = PATRONS.size()
	gesture.pixel_size = pixel_size * 0.78
	gesture.texture_filter = texture_filter
	if id == &"fire_wheels":
		gesture.position.y = -0.12
	gesture.position.z = 0.035
	add_child(gesture)
	var voice := AudioStreamPlayer.new()
	voice.stream = SOUNDS[id]
	voice.volume_db = -10.0
	add_child(voice)
	voice.play()
	_pose(0.0)
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		queue_free()
		return
	_pose(elapsed / DURATION)

func _pose(t: float) -> void:
	gesture.frame_coords = Vector2i(mini(floori(t * gesture.hframes),gesture.hframes-1),frame)
	var lift := sin(t * PI)
	match PATRONS[frame]:
		&"flute":
			# Lift into the phrase and lean back as the breath curls outward.
			global_position = origin + Vector3.UP * (0.15 * lift)
			rotation.z = 0.08 * lift
		&"fire_wheels":
			# A spring off the first wheel, then a shorter landing on the second.
			global_position = origin + right * ((t - 0.45) * 0.34) + Vector3.UP * (0.28 * absf(sin(t * TAU)))
			rotation.z = -0.13 * sin(t * TAU)
		&"brocade":
			global_position = origin + right * (0.10 * sin(t * TAU))
			rotation.z = 0.10 * sin(t * TAU)
		&"thunder":
			# The body rises, drops onto the drum, then settles into its stance.
			var strike := maxf(0.0,1.0 - absf(t - 0.26) * 11.0)
			global_position = origin + Vector3.UP * (0.15 * lift - 0.19 * strike)
			rotation.z = -0.13 * strike
	var opacity := clampf((1.0-t) * 5.0,0.0,1.0)
	modulate.a = opacity
	gesture.modulate.a = opacity
	plate.modulate.a = opacity
