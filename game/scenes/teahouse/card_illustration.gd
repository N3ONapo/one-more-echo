extends Control
## Stage props and cast portraits come from the same sprites that appear in the plays.

const TEXTURES := {
	&"water_flag": preload("res://art/opera/white_snake/water_flag_players.png"),
	&"box": preload("res://art/teahouse/hud/four_echo_open.png"),
	&"stone": preload("res://art/teahouse/hud/status_icons.png"),
	&"gong": preload("res://art/campaign/road/side_gong.png"),
	&"boat": preload("res://art/river_pavilion/awning_boat.png"),
	&"liang_zhu": preload("res://art/opera/liang_zhu/lost_bookmark.png"),
	&"white_snake": preload("res://art/opera/white_snake/paper_umbrella.png"),
	&"mulan": preload("res://art/opera/mulan/shuttle.png"),
	&"pavilion": preload("res://art/opera/liang_zhu/farewell_pavilion.png"),
	&"classmates": preload("res://art/opera/liang_zhu/classmates.png"),
	&"lake_cast": preload("res://art/opera/white_snake/players.png"),
	&"loom": preload("res://art/opera/mulan/loom.png"),
	&"warrior": preload("res://art/opera/mulan/mulan.png"),
}
const REGIONS := {
	&"box": Rect2(17,6,99,77),
	&"stone": Rect2(96,0,16,16),
	&"gong": Rect2(0,0,49,62),
}
var subjects: Array = []
var flag_time := 0.0
const FLAG_POSES := preload("res://scenes/opera/water_flag_call.gd").POSES

func _process(delta: float) -> void:
	var before := floori(flag_time * 4.0)
	flag_time += delta
	if before != floori(flag_time * 4.0): queue_redraw()


func present(items: Array, compact: bool) -> void:
	subjects = items
	flag_time = 0.0
	set_process(&"water_flag" in items)
	visible = not items.is_empty()
	custom_minimum_size.y = 70 if compact else 96
	queue_redraw()

func _draw() -> void:
	if subjects.is_empty():
		return
	var span := minf(size.x / subjects.size(), 148.0)
	var left := (size.x - span * subjects.size()) * 0.5
	for i in subjects.size():
		var id: StringName = subjects[i]
		var texture: Texture2D = TEXTURES[id]
		var region: Rect2 = REGIONS.get(id, Rect2(Vector2.ZERO, texture.get_size()))
		if id == &"water_flag":
			var pose: int = FLAG_POSES[floori(flag_time * 4.0) % FLAG_POSES.size()]
			region.size.x /= 4.0
			region.position.x = region.size.x * pose
		var scale_factor := minf((span - 9.0) / region.size.x, size.y / region.size.y)
		if id == &"stone":
			scale_factor = minf(scale_factor, 3.0)
		var extent := (region.size * scale_factor).round()
		var center := Vector2(left + span * (i + 0.5), size.y * 0.5)
		draw_texture_rect_region(texture, Rect2((center - extent * 0.5).round(), extent), region)
