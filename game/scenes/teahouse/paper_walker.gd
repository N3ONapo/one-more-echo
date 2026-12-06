extends CharacterBody3D

const ExitPose := preload("res://scenes/teahouse/encounter_exit.gd")

var exit_shown := false
signal defeated
signal action(kind: String)

enum State { APPROACH, WINDUP, CHARGE, STUNNED, RECOVER, DEAD }

const WALK_SPEED := 1.3
const CHARGE_SPEED := 11.0
const CHARGE_REACH := 7.6
const CHARGE_TIME := 0.9

var state := State.APPROACH
var hp := 2
var active := false
var guards_rack := false
var _player: Node3D
var _remaining := 0.0
var _charge_direction := Vector3.FORWARD
var _ready_to_warn := 0.75
var _windup_age := 0.0
var _step_phase := 0.0
var _flash_left := 0.0
var _push := Vector3.ZERO
# Set only in rooms with solid clothing racks
var route_guide: RefCounted
var _route_wait := 0.0
var _route_stop := Vector3.ZERO
var _straight_approach := true

@onready var puppet: Sprite3D = $Puppet


func setup(player: Node3D) -> void:
	add_to_group(&"paper_walkers")
	_player = player
	set_active(true)


func set_active(value: bool) -> void:
	active = value and state != State.DEAD
	velocity = Vector3.ZERO


func on_beat(_index: int) -> void:
	if not active or not is_instance_valid(_player):
		return
	if state == State.WINDUP and _windup_age >= 0.16:
		state = State.CHARGE
		_remaining = CHARGE_TIME
		puppet.frame = 3
		action.emit("charge")


func show_exit() -> void:
	if exit_shown: return
	exit_shown = true
	ExitPose.play(puppet,get_parent_node_3d())

func hit(on_beat: bool, charged: bool) -> void:
	if not active or state == State.DEAD:
		return
	if guards_rack and state != State.STUNNED and not (on_beat or charged):
		action.emit("guard")
		return
	hp -= 2 if charged or on_beat else 1
	if hp <= 0:
		state = State.DEAD
		set_active(false)
		collision_layer = 0
		collision_mask = 0
		show_exit()
		hide()
		defeated.emit()
		queue_free()
		return
	_flash_left = 0.12
	if guards_rack:
		action.emit("wounded")
	if on_beat or charged:
		_stun(0.72, "interrupted")


func _stun(duration: float, cue: String) -> void:
	state = State.STUNNED
	_remaining = duration
	puppet.frame = 4
	action.emit(cue)


func repel(from: Vector3) -> void:
	if not active:
		return
	var away := global_position - from
	away.y = 0.0
	_push = away.normalized() * 9.0
	_stun(0.58, "interrupted")


func _begin_windup(towards: Vector3) -> void:
	state = State.WINDUP
	_charge_direction = towards.normalized() if towards.length_squared() > 0.001 else Vector3.FORWARD
	_windup_age = 0.0
	puppet.frame = 2
	action.emit("windup")


func _recover() -> void:
	state = State.RECOVER
	_remaining = 0.5
	puppet.frame = 0


func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(_player):
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	puppet.modulate = Color(1.4, 1.23, 1.08) if _flash_left > 0.0 else Color.WHITE
	var towards := _player.global_position - global_position
	towards.y = 0.0
	var motion := Vector3.ZERO
	match state:
		State.APPROACH:
			_ready_to_warn -= delta
			_step_phase += delta
			puppet.frame = int(_step_phase * 4.4) % 2
			var heading := towards
			if route_guide:
				_route_wait -= delta
				if _route_wait <= 0.0:
					_route_stop = route_guide.next_stop(global_position, _player.global_position)
					_straight_approach = _route_stop.is_equal_approx(_player.global_position)
					_route_wait = 0.14
				if not _straight_approach:
					heading = _route_stop - global_position
					heading.y = 0.0
			motion = heading.normalized() * WALK_SPEED
			if _straight_approach and _ready_to_warn <= 0.0 and towards.length() <= CHARGE_REACH:
				_begin_windup(towards)
				motion = Vector3.ZERO
		State.WINDUP:
			_windup_age += delta
		State.CHARGE:
			motion = _charge_direction * CHARGE_SPEED
			_remaining -= delta
		State.STUNNED, State.RECOVER:
			_remaining -= delta
			if _remaining <= 0.0:
				state = State.APPROACH
				_ready_to_warn = 0.42
	motion += _push
	_push = _push.move_toward(Vector3.ZERO, 24.0 * delta)
	velocity.x = motion.x
	velocity.z = motion.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 15.0 * delta
	move_and_slide()
	if state == State.CHARGE:
		_resolve_charge()


func _resolve_charge() -> void:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		if absf(contact.get_normal().y) > 0.72:
			continue
		var body := contact.get_collider()
		if body == _player:
			_player.call("take_hit", 1)
			_recover()
			return
		if body is Node and body.is_in_group("charge_obstacle"):
			_stun(1.55, "crash")
		else:
			_recover()
		return
	if _remaining <= 0.0:
		_recover()
