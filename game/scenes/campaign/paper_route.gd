extends RefCounted
## The wardrobe floor grid is shared by all three paper walkers. Charge trajectories stay straight.

const CELL := 0.22
const CLEARANCE := 0.46
var grid := AStarGrid2D.new()
var racks: Array[AABB] = []

func build(obstacles: Array[Node]) -> void:
	grid.region = Rect2i(-30, -38, 61, 70)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for body in obstacles:
		for collider in body.get_children():
			if collider is CollisionShape3D and collider.shape is BoxShape3D:
				var size: Vector3 = collider.shape.size
				var bounds: AABB = collider.global_transform * AABB(-size / 2.0, size)
				bounds = bounds.grow(CLEARANCE)
				racks.append(bounds)
				var min_cell := Vector2i(ceili(bounds.position.x / CELL), ceili(bounds.position.z / CELL))
				var max_cell := Vector2i(floori(bounds.end.x / CELL), floori(bounds.end.z / CELL))
				grid.fill_solid_region(Rect2i(min_cell, max_cell - min_cell + Vector2i.ONE).intersection(grid.region))

func _clear(a: Vector3, b: Vector3) -> bool:
	var origin := Vector3(a.x, 0.6, a.z)
	var end := Vector3(b.x, 0.6, b.z)
	for rack in racks:
		if rack.intersects_segment(origin, end) != null:
			return false
	return true

func _free_cell(point: Vector3) -> Vector2i:
	var id := Vector2i(roundi(point.x / CELL), roundi(point.z / CELL)).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
	if not grid.is_point_solid(id):
		return id
	for radius in range(1, 7):
		var best := Vector2i(-1000,-1000)
		var shortest := INF
		for j in range(-radius, radius+1):
			for i in range(-radius, radius+1):
				var candidate := id + Vector2i(i,j)
				if grid.region.has_point(candidate) and not grid.is_point_solid(candidate):
					var dist := (Vector2(candidate)*CELL).distance_squared_to(Vector2(point.x,point.z))
					if dist < shortest:
						best = candidate
						shortest = dist
		if shortest != INF:
			return best
	return id

func next_stop(origin: Vector3, destination: Vector3) -> Vector3:
	if _clear(origin, destination):
		return destination
	var path := grid.get_id_path(_free_cell(origin), _free_cell(destination), true)
	var stop := origin
	for i in range(1, path.size()):
		var p := Vector3(path[i].x * CELL, origin.y, path[i].y * CELL)
		if i > 1 and not _clear(origin, p):
			break
		stop = p
	return stop
