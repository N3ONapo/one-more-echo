extends StaticBody3D
const CastName := preload("res://scenes/teahouse/cast_name.gd")

@onready var sprite: Sprite3D = $Sprite
@onready var marker: Node3D = $QuestMarker
@onready var question: Sprite3D = $QuestMarker/Question
@onready var pick_area: Area3D = $QuestMarker/PickArea
@onready var bubble_anchor: Marker3D = $BubbleAnchor
const LANTERN_UP := preload("res://art/teahouse/actors/ribbon_girl_beat.png")
const CAST_SHEET := preload("res://art/teahouse/actors/ribbon_girl.png")
var pointing := false
var lamp_up := false
var _time := 0.0
var _marker_phase := 0.0

func teach(raise_lamp: bool, point: bool) -> void:
	pointing = point
	if lamp_up == raise_lamp: return
	lamp_up = raise_lamp
	sprite.frame = 0
	sprite.hframes = 1 if lamp_up else 3
	sprite.texture = LANTERN_UP if lamp_up else CAST_SHEET

func set_marker_state(available: bool, nearby: bool) -> void:
	if marker.visible != available:
		marker.visible = available
		pick_area.collision_layer = 8 if available else 0
	question.frame = 1 if nearby else 0

func get_bubble_anchor() -> Vector3:
	return bubble_anchor.global_position

func _ready() -> void:
	# All three poses share a baseline, regardless of the source grid used.
	sprite.pixel_size = 1.25 / float(sprite.texture.get_height())
	sprite.position.y = 0.625
	CastName.above(sprite,&"ribbon_girl")

func _process(delta: float) -> void:
	_time = fmod(_time + delta, 3.85)
	if not lamp_up: sprite.frame = 2 if pointing else (1 if _time < 0.11 else 0)
	if marker.visible:
		_marker_phase = fmod(_marker_phase + delta * 2.2, TAU)
		marker.position.y = 1.82 + 0.022 * sin(_marker_phase)
