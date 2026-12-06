extends Label3D
## A world-space name follows its actor, including stage exits and boat crossings.
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const FOOT_SHADOW := preload("res://art/teahouse/actors/paper_shadow.png")
const NAMES := {&"old_drummer":"老鼓师", &"ribbon_girl":"提灯姑娘", &"girl_father":"姑娘的爹",
	&"liang":"梁山伯", &"zhu":"祝英台", &"xu":"许仙", &"bai":"白素贞", &"qing":"小青",
	&"mulan":"花木兰", &"hua_father":"花父", &"courier":"传令兵",
	&"flute":"韩湘子", &"fire_wheels":"哪吒", &"brocade":"织女", &"thunder":"雷公"}
@export var who: StringName
var head_offset := Vector3.ZERO
static var layout_frame := -1

# Footprints stop the player without absorbing shots intended for stage targets.
const FOOTPRINT_LAYER := 16

static func add_footprint(actor: Sprite3D, feet_below_center: float, radius := 0.43) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Footprint"
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.height = feet_below_center * 1.85
	cylinder.radius = radius
	shape.shape = cylinder
	shape.position.y = -feet_below_center + cylinder.height * 0.5 + 0.04
	body.add_child(shape)
	actor.add_child(body)
	var follow_visibility := func():
		body.collision_layer = FOOTPRINT_LAYER if actor.is_visible_in_tree() else 0
		body.collision_mask = (1 | 2 | FOOTPRINT_LAYER) if actor.is_visible_in_tree() else 0
	actor.visibility_changed.connect(follow_visibility)
	follow_visibility.call()
	return body

static func walk_to(actor: Sprite3D, goal: Vector3, distance: float) -> void:
	var step := actor.position.move_toward(goal, distance) - actor.position
	var body: StaticBody3D = actor.get_node("Footprint")
	if not step.is_zero_approx() and not body.test_move(body.global_transform, step):
		actor.position += step

static func mark_stage_actor(actor: Sprite3D, id: StringName) -> void:
	above(actor, id)
	# The last two rows are transparent beneath the soles on the cast sheets.
	var sole := (actor.texture.get_height() * 0.5 / actor.vframes - 2.0) * actor.pixel_size
	add_footprint(actor, sole)
	var shadow := Sprite3D.new()
	shadow.texture = FOOT_SHADOW
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.pixel_size = actor.texture.get_height() * actor.pixel_size * 0.42 / FOOT_SHADOW.get_width()
	shadow.position.y = -sole + 0.018
	shadow.rotation.x = -PI / 2
	shadow.modulate.a = 0.42
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(shadow)

static func above(actor: Sprite3D, id: StringName, offset := Vector3.ZERO) -> Label3D:
	var plate = new()
	plate.name = "CastName"
	plate.who = id
	plate.position = Vector3.UP * (actor.texture.get_height() * actor.pixel_size / actor.vframes * 0.5 + 0.12) + offset
	actor.add_child(plate)
	return plate

func _ready() -> void:
	head_offset = position
	add_to_group(&"cast_names")
	text = NAMES.get(who,"")
	font = FACE
	font_size = 16
	outline_size = 5
	outline_modulate = Color("#33263b")
	modulate = Color("#fff0c2")
	fixed_size = true
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visibility_range_end = 16.0
	get_viewport().size_changed.connect(_size_for_view)
	_size_for_view()

func _size_for_view() -> void:
	var height := get_viewport().get_visible_rect().size.y
	pixel_size = clampf(1.65/maxf(1.0,height),0.0018,0.0056)

func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	if layout_frame==frame: return
	layout_frame=frame
	var camera:=get_viewport().get_camera_3d()
	if not camera: return
	var used: Array[Rect2] = []
	for item in get_tree().get_nodes_in_group(&"cast_names"):
		var plate: Label3D = item
		if not plate.is_visible_in_tree(): continue
		plate.position=item.head_offset
		var at:=plate.global_position
		var depth:float=-camera.to_local(at).z
		if depth<0.15 or depth>plate.visibility_range_end or not camera.is_position_in_frustum(at): continue
		var head:=camera.unproject_position(at)
		var pixels_per_m:=maxf(1.0,(head.y-camera.unproject_position(at+Vector3.UP*0.20).y)*5.0)
		var glyph:=maxf(9.0,plate.pixel_size*16.0*depth*pixels_per_m)
		var size:=Vector2(glyph*plate.text.length()+6,glyph+6.0)
		var bounds:=Rect2(head-size*0.5,size)
		var raise:=0.0
		for taken in used:
			if bounds.intersects(taken):
				var lift:=bounds.end.y-taken.position.y+3.0
				bounds.position.y-=lift
				raise+=lift
		if raise>0: plate.global_position=at+Vector3.UP*raise/pixels_per_m
		used.append(bounds)

static func find_actor(tree: SceneTree, id: StringName) -> Label3D:
	for plate in tree.get_nodes_in_group(&"cast_names"):
		if plate.who == id and plate.is_visible_in_tree() and not plate.is_queued_for_deletion():
			return plate
	return null
