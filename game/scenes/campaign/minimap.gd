extends Control
## A north-up room plan. The same collision boxes that support and block the
## player supply the floor, obstacles, gate barriers and moving bridge.

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const INK := Color("#293646")
const WATER := Color("#334c58")
const FLOOR_TINT := Color("#78918d")
const WALL := Color("#455361")
const JADE := Color("#9aede1")
const HONEY := Color("#ffda91")
const CORAL := Color("#fa9890")
const PAPER := Color("#fff0ca")
const SPENT := Color("#bec4b7")
const MAP_SIZE := Vector2(134, 143)

var world: Node3D
var player: Node3D
var room: StringName
var on_tour := false
var floor_boxes: Dictionary[CollisionShape3D, Rect2] = {}
var walls: Dictionary[CollisionShape3D, Rect2] = {}
var moving_boxes: Array[CollisionShape3D] = []
var bounds := Rect2()
var focus_bounds := Rect2()
var doors: Dictionary = {}
var tea_gate: CollisionShape3D
var fitting_scale := 1.0
var map_center := Vector2.ZERO
var tick := 0.0

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func setup(next_world: Node3D, next_player: Node3D, next_room: StringName) -> void:
	world = next_world
	player = next_player
	room = next_room
	visible = get_parent().mode == "playing"
	on_tour = "chapter" in world.get_parent()
	floor_boxes.clear()
	walls.clear()
	moving_boxes.clear()
	focus_bounds = _focus_area()
	bounds = Rect2()
	tea_gate = world.get_node_or_null("MarketGate/Barrier/Collider")
	if tea_gate != null:
		var marker: Node3D = world.get_node("MarketGate/ExitMarker")
		doors = {&"market": marker.global_position}
	else:
		doors = world.get_exit_points()
	for node in world.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var body := shape.get_parent() as StaticBody3D
		var box := shape.shape as BoxShape3D
		if box == null or body == null or (body.collision_layer & 17) == 0:
			continue
		if body is AnimatableBody3D:
			moving_boxes.append(shape)
		_record_box(shape)
	if focus_bounds.has_area(): bounds = focus_bounds
	queue_redraw()

func _focus_area() -> Rect2:
	return world.minimap_focus_rect() if world.has_method("minimap_focus_rect") else Rect2()

func _record_box(shape: CollisionShape3D) -> void:
	var size_3d: Vector3 = (shape.shape as BoxShape3D).size
	var aabb := shape.global_transform * AABB(-size_3d * 0.5, size_3d)
	var footprint := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
	if focus_bounds.has_area() and not focus_bounds.intersects(footprint, true): return
	if aabb.end.y <= 0.08:
		floor_boxes[shape] = footprint
		bounds = bounds.merge(footprint) if bounds.has_area() else footprint
	elif aabb.position.y < 1.75:
		walls[shape] = footprint

func _process(delta: float) -> void:
	if not visible:
		return
	tick -= delta
	if tick <= 0.0:
		tick = 0.05
		if is_instance_valid(world) and focus_bounds != _focus_area():
			setup(world, player, room)
		for shape in moving_boxes:
			walls.erase(shape)
			floor_boxes.erase(shape)
			_record_box(shape)
		queue_redraw()

func place_on_hud(canvas: Vector2, unit: float, margin: float, objective: Rect2, progress: Rect2) -> void:
	var panel := MAP_SIZE if canvas.x >= 700 and canvas.y >= 440 else Vector2(109, 113)
	var x := canvas.x - margin - panel.x
	var y := margin
	if objective.has_area() and x < objective.end.x + 6:
		y = objective.end.y + 5
	if progress.has_area():
		y = maxf(y, progress.end.y + 5)
	scale = Vector2.ONE * unit
	size = panel
	position = (Vector2(x, y) * unit).round()

func _map_point(pos: Vector2) -> Vector2:
	return (map_center + (pos - bounds.get_center()) * fitting_scale).round()

func _pin(at: Vector3) -> Vector2:
	return _map_point(Vector2(at.x, at.z))

func _draw_boxes(boxes: Dictionary[CollisionShape3D, Rect2], tint: Color) -> void:
	for shape in boxes:
		if shape.disabled:
			continue
		var rect: Rect2 = boxes[shape]
		var p := _map_point(rect.position)
		var extent := (_map_point(rect.end) - p).max(Vector2.ONE)
		draw_rect(Rect2(p, extent), tint)

func _draw() -> void:
	if not is_instance_valid(world) or not is_instance_valid(player) or not bounds.has_area():
		return
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, INK)
	draw_rect(panel.grow(-1), Color("#a1886c"), false, 1)
	draw_rect(panel.grow(-3), Color("#607374"), false, 1)
	var map := Rect2(6, 23, size.x-12, size.y-30)
	draw_rect(map, WATER)
	draw_string(FACE, Vector2(9,18), "方位", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	if room != &"ferry" and tea_gate == null:
		var controls := "M 戏单" if on_tour else "M 路线"
		draw_string(FACE, Vector2(size.x - 9 - FACE.get_string_size(controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x,18), controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HONEY)
	var usable := map.size - Vector2(10, 11)
	fitting_scale = minf(usable.x / bounds.size.x, usable.y / bounds.size.y)
	map_center = map.get_center()
	_draw_boxes(floor_boxes, FLOOR_TINT)
	_draw_boxes(walls, WALL)
	var encounter := world.get_parent()
	var open := tea_gate.disabled if tea_gate != null else bool(encounter.get("cleared"))
	if room == &"teahouse" and encounter.stage in [encounter.Stage.ARRIVAL,encounter.Stage.EXIT]:
		_draw_gate(_pin(encounter.MARKET_LANE), &"market", true)
	if on_tour:
		# Actors, water gates and goods change as the scene is played.
		doors = world.get_exit_points() if room != &"homecoming" else {}
	for destination: StringName in doors:
		# The curtain call has its own gongs. The stage's painted gate is scenery.
		if on_tour:
			_draw_tour_marker(_pin(doors[destination]), destination)
		elif room != &"stage":
			_draw_gate(_pin(doors[destination]), destination, open)
	if room == &"stage" and open:
		for gong: Node3D in get_tree().get_nodes_in_group(&"stage_gongs"):
			var at := _pin(gong.global_position)
			draw_circle(at, 5.0, INK)
			draw_circle(at, 4.0, HONEY)
			draw_circle(at, 2.0, INK)
			draw_rect(Rect2(at, Vector2.ONE), HONEY)
	var npc: Node3D = encounter.get("npc") if tea_gate != null else encounter.get("drummer")
	if is_instance_valid(npc) and npc.is_visible_in_tree():
		_draw_speaker(_pin(npc.global_position))
	for companion: Node3D in get_tree().get_nodes_in_group(&"relay_companion"):
		if companion.is_visible_in_tree():
			_draw_speaker(_pin(companion.global_position))
	for enemy: Node3D in get_tree().get_nodes_in_group(&"paper_walkers"):
		if enemy.is_visible_in_tree() and not enemy.is_queued_for_deletion():
			var p := _pin(enemy.global_position)
			draw_circle(p, 4, INK)
			draw_line(p-Vector2(2,2),p+Vector2(2,2),CORAL,2)
			draw_line(p+Vector2(2,-2),p+Vector2(-2,2),CORAL,2)
	if tea_gate == null:
		var supply: Sprite3D = encounter.get("supply")
		if is_instance_valid(supply) and supply.is_visible_in_tree():
			_draw_supply(_pin(supply.global_position), room == &"tea_stop", supply.frame != 0)
	for target: Node3D in get_tree().get_nodes_in_group(&"practice_target"):
		if target.is_visible_in_tree():
			var p := _pin(target.global_position)
			draw_circle(p, 4, INK)
			draw_circle(p, 3, CORAL)
			draw_circle(p, 1, INK)
	_draw_player()

func _draw_speaker(p: Vector2) -> void:
	draw_rect(Rect2(p - Vector2(5,5), Vector2(10,7)), INK)
	draw_rect(Rect2(p - Vector2(4,4), Vector2(8,5)), JADE)
	draw_rect(Rect2(p + Vector2(-2,0), Vector2(2,3)), JADE)
	for x in [-2, 1]:
		draw_rect(Rect2(p + Vector2(x,-2),Vector2.ONE), INK)

func _draw_tour_marker(p: Vector2, destination: StringName) -> void:
	match destination:
		&"xu", &"bai", &"letter", &"book":
			_draw_speaker(p)
		&"tea", &"chest":
			_draw_supply(p, destination == &"tea", false)
		&"wave_eye", &"paired_lamps":
			draw_circle(p, 5, INK)
			draw_circle(p, 4, HONEY)
			draw_circle(p, 2, CORAL)
		&"bank", &"tide", &"long_walk", &"stone_bridge", &"escort", &"express":
			_draw_gate(p, destination, true)
			var color := CORAL if destination in [&"tide", &"express", &"stone_bridge"] else HONEY
			draw_rect(Rect2(p + Vector2(-2,4),Vector2(5,2)),color)
			if world.has_method("map_label"):
				var number: String = world.map_label(destination)
				draw_string(FACE,p + Vector2(6,4),number,HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
		_:
			var corners := PackedVector2Array([p+Vector2(0,-4), p+Vector2(4,0), p+Vector2(0,4), p+Vector2(-4,0)])
			draw_colored_polygon(corners, HONEY)
			corners.append(corners[0])
			draw_polyline(corners, INK, 1.0)

func _draw_gate(p: Vector2, destination: StringName, open: bool) -> void:
	var color := JADE if open else CORAL
	draw_rect(Rect2(p - Vector2(5,3), Vector2(11,6)), INK)
	draw_rect(Rect2(p - Vector2(4,2), Vector2(2,5)), color)
	draw_rect(Rect2(p + Vector2(3,-2), Vector2(2,5)), color)
	if not open:
		draw_rect(Rect2(p - Vector2(3,0), Vector2(7,2)), color)
	if destination in [&"tea_stop", &"backstage", &"drum"]:
		_draw_supply(p + Vector2(0,9), destination == &"tea_stop", false)
	elif destination == &"wardrobe":
		var at := p + Vector2(0,9)
		draw_circle(at, 4.0, INK)
		draw_circle(at, 3.0, HONEY)
		draw_circle(at, 1.0, INK)
		draw_rect(Rect2(at + Vector2(1,2), Vector2(2,3)), CORAL)
	elif destination == &"riverside":
		var at := p + Vector2(0,9)
		draw_rect(Rect2(at - Vector2(4,1), Vector2(10,5)), INK)
		draw_rect(Rect2(at - Vector2(4,0), Vector2(9,2)), JADE)
		draw_rect(Rect2(at + Vector2(1,-3), Vector2(3,4)), JADE)

func _draw_supply(p: Vector2, is_tea: bool, spent: bool) -> void:
	var color := SPENT if spent else (JADE if is_tea else HONEY)
	if is_tea:
		draw_rect(Rect2(p - Vector2(4,2), Vector2(9,4)), INK)
		draw_rect(Rect2(p - Vector2(3,1), Vector2(7,2)), color)
		draw_rect(Rect2(p + Vector2(-2,1), Vector2(5,2)), color)
		if not spent:
			draw_rect(Rect2(p + Vector2(-1,-5), Vector2(2,2)), color)
	else:
		draw_rect(Rect2(p - Vector2(5,4), Vector2(11,8)), INK)
		draw_rect(Rect2(p - Vector2(4,3), Vector2(9,2)), color)
		draw_rect(Rect2(p + Vector2(-4,0), Vector2(9,3)), color)
		draw_rect(Rect2(p, Vector2.ONE), INK)
	if spent:
		draw_line(p+Vector2(-4,4),p+Vector2(4,-4),INK,2.0)

func _draw_player() -> void:
	var p := _pin(player.global_position)
	var forward := Vector2(-player.global_basis.z.x, -player.global_basis.z.z).normalized()
	var side := Vector2(-forward.y, forward.x)
	var arrow := PackedVector2Array([p + forward * 7.0, p - forward * 4.0 + side * 4.0, p - forward, p - forward * 4.0 - side * 4.0])
	draw_colored_polygon(arrow, PAPER)
	arrow.append(arrow[0])
	draw_polyline(arrow, INK, 1.0)
