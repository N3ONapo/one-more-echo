extends StaticBody3D

signal struck(source: StaticBody3D, on_beat: bool, charged: bool)

func hit(on_beat: bool, charged: bool) -> void:
	if collision_layer == 4:
		struck.emit(self, on_beat, charged)

func enable_target(enabled: bool) -> void:
	collision_layer = 4 if enabled else 0
