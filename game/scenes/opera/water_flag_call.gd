extends Node3D
## Water flags in Jingju's Jinshan water fight embody the waves. Reporting a side
## is this game's exercise. Both actors remain visible while the player decides.
const CastName := preload("res://scenes/teahouse/cast_name.gd")
const PLAYERS := preload("res://art/opera/white_snake/water_flag_players.png")
const POSES := [1, 2, 1, 3]
const STAGE_MARKS := [Vector3(-1.95, 0, -1.15), Vector3(1.95, 0, -1.15)]
const REACH := 1.65

var operators: Array[Sprite3D] = []
var awaiting_answer := false
var _moving_side := 0
var _elapsed := 0.0

func _ready() -> void:
	for i in STAGE_MARKS.size():
		var actor := Sprite3D.new()
		actor.texture = PLAYERS
		actor.hframes = 4
		actor.pixel_size = 0.036
		actor.position = STAGE_MARKS[i] + Vector3.UP * 1.33
		actor.flip_h = i == 1
		actor.offset.x = -18.0 if actor.flip_h else 18.0
		actor.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		actor.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		actor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(actor)
		CastName.add_footprint(actor, 1.33)
		operators.append(actor)
	hide()

func begin(origin: Vector3, moving_side: int) -> void:
	position = origin
	_moving_side = moving_side
	_elapsed = 0.0
	awaiting_answer = true
	for i in operators.size():
		operators[i].frame = POSES[0] if i == _moving_side else 0
	show()

func animate(delta: float) -> void:
	_elapsed += delta
	operators[_moving_side].frame = POSES[floori(_elapsed * 4.0) % POSES.size()]

func nearest_side(world_pos: Vector3) -> int:
	var local_pos := to_local(world_pos)
	for i in STAGE_MARKS.size():
		var offset: Vector3 = local_pos - STAGE_MARKS[i]
		if absf(offset.y) < 1.35 and Vector2(offset.x, offset.z).length() <= REACH:
			return i
	return -1

func report(side: int) -> bool:
	if side != _moving_side:
		return false
	awaiting_answer = false
	return true

func rising_lane() -> int:
	return -1 if _moving_side == 0 else 1
