extends Node

var windowed_mode := Window.MODE_WINDOWED

func _ready() -> void:
	if OS.has_feature("web") or Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
	if window.mode == Window.MODE_WINDOWED and screen.has_area():
		var decoration := window.get_size_with_decorations() - window.size
		var available := screen.size - decoration.max(Vector2i.ZERO) - Vector2i(20, 28)
		var fit := minf(float(available.x) / window.size.x, float(available.y) / window.size.y)
		if fit > 0 and fit < 1.0:
			window.size = Vector2i(Vector2(window.size) * fit)
			window.move_to_center()
	window.window_input.connect(_window_input)

func _window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window := get_window()
		if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			window.mode = windowed_mode
		else:
			windowed_mode = window.mode
			window.mode = Window.MODE_FULLSCREEN
