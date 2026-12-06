extends Node
## This adapter only translates desktop input. Other devices can use the same
## move_intent / look_intent / perform_action methods on the encounter.

@onready var encounter := get_parent()
@onready var _phone := get_node_or_null("/root/PhoneBox")
var _last_move := Vector2.ZERO
var _dragging := false
var _mouse_before_drag := Vector2.ZERO

func _movement() -> Vector2:
	var stick: Vector2 = _phone.movement if _phone else Vector2.ZERO
	return (Input.get_vector(&"walk_left", &"walk_right", &"walk_forward", &"walk_back") + stick).limit_length()

func _physics_process(_delta: float) -> void:
	var movement := _movement()
	if movement != _last_move or (movement != Vector2.ZERO and encounter.mode == "playing"):
		_last_move = movement
		encounter.move_intent(movement)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if encounter.mode == "playing" and encounter.is_exploring():
			if event.pressed:
				_mouse_before_drag = event.position
				_dragging = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif _dragging:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				get_viewport().warp_mouse(_mouse_before_drag)
			if not event.pressed:
				_dragging = false
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			encounter.look_intent(event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative)
		return
	if event is InputEventKey and event.echo:
		return
	if event is InputEventKey and event.pressed and encounter.mode == "dialogue":
		if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
			get_viewport().set_input_as_handled()
			encounter.choose_reply(event.keycode - KEY_1)
			return
	if event is InputEventMouseButton and event.is_action_pressed(&"primary") and encounter.mode == "playing" and encounter.is_exploring():
		var at: Vector2 = get_viewport().get_visible_rect().get_center() if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else event.position
		get_viewport().set_input_as_handled()
		encounter.click_at(at)
		return
	for action: StringName in [&"pause_game", &"route_map", &"interact", &"toggle_box", &"dodge", &"primary", &"ui_accept"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			if action == &"dodge":
				encounter.move_intent(_movement())
			encounter.perform_action(action)
			return
