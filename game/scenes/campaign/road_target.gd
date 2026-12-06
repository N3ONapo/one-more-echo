extends StaticBody3D
## A physical target for the four-stone box, shared by lanterns, gongs and knots

signal struck(on_beat: bool, charged: bool)

func fit(size: Vector3) -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

func hit(on_beat: bool, charged: bool) -> void:
	if collision_layer == 4:
		struck.emit(on_beat, charged)
