extends CharacterBody3D

signal health_changed
signal weapon_changed
signal feedback(kind: String)
signal struck(target: Node, remaining: int)
signal died

const CAPACITY := 4
const MAX_HEALTH := 4
const WALK_SPEED := 3.8
const LOOK_SENSITIVITY := 0.0022
const DODGE_SPEED := 11.5
const DODGE_DURATION := 0.19
const Divine := preload("res://scenes/opera/divine_blessings.gd")

var hp := MAX_HEALTH
var rounds: Array[bool] = [false, false]
var box_open := false
var beat_clock: Node
var active := false

var keepsake: StringName
var charm_ready := false
var relic: StringName
var last_gong := false
var in_combat := false
var _last_timed_shot := -100

var _move_input := Vector2.ZERO
var _dash_vector := Vector3.ZERO
var _dash_left := 0.0
var _dash_cooldown := 0.0
var _hurt_guard := 0.0
var _reload_beat := -1
var _timed_reload := false
var _ready_blessings: Array[StringName] = []

@onready var camera: Camera3D = $Camera3D


func set_active(value: bool, hold_dash := false) -> void:
	active = value and hp > 0
	if not active:
		_move_input = Vector2.ZERO
		if not hold_dash: _dash_left = 0.0
		velocity = Vector3.ZERO


func set_move(value: Vector2) -> void:
	_move_input = value.limit_length(1.0) if active else Vector2.ZERO


func look_by(delta_pixels: Vector2) -> void:
	if not active:
		return
	rotation.y -= delta_pixels.x * LOOK_SENSITIVITY
	camera.rotation.x = clampf(camera.rotation.x - delta_pixels.y * LOOK_SENSITIVITY, -1.18, 1.18)


func reset_beat_sequence() -> void:
	_reload_beat = -1
	box_open = false
	_last_timed_shot = -100
	_dash_left = 0.0
	_dash_cooldown = 0.0
	_hurt_guard = 0.0
	_move_input = Vector2.ZERO


func reset_loadout() -> void:
	hp = MAX_HEALTH
	rounds.assign([false, false])
	box_open = false
	_ready_blessings.clear()


func begin_blessings(ids: Array[StringName]) -> void:
	_ready_blessings.clear()
	for id in ids:
		if id in Divine.IDS and id not in _ready_blessings:
			_ready_blessings.append(id)


func _use_blessing(id: StringName) -> bool:
	if not in_combat or id not in _ready_blessings:
		return false
	_ready_blessings.erase(id)
	return true


func set_beat(index: int) -> void:
	if active and box_open and index >= _reload_beat:
		_finish_reload()


func dodge() -> void:
	if not active or _dash_cooldown > 0.0:
		return
	var direction := _move_input.normalized() if not _move_input.is_zero_approx() else Vector2.DOWN
	_dash_vector = transform.basis * Vector3(direction.x, 0.0, direction.y)
	_dash_left = DODGE_DURATION
	_dash_cooldown = 0.58
	var wind_step := _use_blessing(&"fire_wheels")
	if wind_step:
		_dash_cooldown = Divine.WIND_COOLDOWN
	if relic == &"riverside" and in_combat and rounds.size() < CAPACITY and beat_clock.is_on_beat():
		rounds.append(false)
		weapon_changed.emit()
		feedback.emit("water_step")
	feedback.emit("dodge")
	if wind_step:
		feedback.emit("wind_step")


func toggle_box() -> void:
	if active and not box_open and rounds.size() < CAPACITY:
		_start_reload(beat_clock.is_on_beat())


func _start_reload(timed: bool) -> void:
	box_open = true
	_timed_reload = timed
	# Use the next musical slot, even when the last shot lands just before a beat.
	_reload_beat = beat_clock.beat_slot() + 1
	weapon_changed.emit()
	feedback.emit("box_open")


func _finish_reload() -> void:
	var first := rounds.size()
	var chime := keepsake == &"chime" and charm_ready and first < CAPACITY
	var flute := _timed_reload and first + 1 < CAPACITY and _use_blessing(&"flute")
	while rounds.size() < CAPACITY:
		var slot := rounds.size() - first
		rounds.append((slot == 0 and (_timed_reload or chime)) or (slot == 1 and flute))
	if chime:
		charm_ready = false
	box_open = false
	weapon_changed.emit()
	feedback.emit("beat_loaded" if _timed_reload else "loaded")
	feedback.emit("reload_ready")
	if chime: feedback.emit("charm")
	if flute: feedback.emit("flute_bonus")


func primary() -> void:
	if not active:
		return
	var on_beat: bool = beat_clock.is_on_beat()
	if rounds.is_empty():
		if not box_open: _start_reload(on_beat)
		return
	# A tactical refill can be interrupted as long as a stone remains.
	box_open = false
	_fire(on_beat)


func aimed_target() -> Node3D:
	var origin := camera.global_position
	var end := origin - camera.global_basis.z * 45.0
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1 | 4, [get_rid()])
	var body: Node3D = get_world_3d().direct_space_state.intersect_ray(query).get("collider")
	return body if is_instance_valid(body) and body.has_method("hit") else null


func _fire(on_beat: bool) -> void:
	var charged: bool = rounds.pop_front()
	var slot: int = beat_clock.beat_slot()
	var echo := relic == &"wardrobe" and on_beat and slot == _last_timed_shot + 1
	_last_timed_shot = slot if on_beat else -100
	var last := rounds.is_empty()
	weapon_changed.emit()
	feedback.emit("shot")
	if last: feedback.emit("last_shot")
	var target := aimed_target()
	if target:
		var thunder_hit := not on_beat and rounds.is_empty() and _use_blessing(&"thunder")
		on_beat = on_beat or thunder_hit
		struck.emit(target, rounds.size())
		var repels: bool = last_gong and on_beat and rounds.is_empty() and not target.is_in_group(&"stage_gongs")
		if keepsake == &"ribbon" and charged:
			_dash_cooldown = 0.0
		target.call("hit", on_beat, charged)
		if echo and is_instance_valid(target) and not target.is_queued_for_deletion():
			target.call("hit", on_beat, false)
			feedback.emit("echo")
		if repels:
			for paper in get_tree().get_nodes_in_group(&"paper_walkers"):
				if paper.global_position.distance_to(global_position) < 5.2:
					paper.repel(global_position)
		feedback.emit("beat_hit" if on_beat or charged else "hit")
		if thunder_hit:
			feedback.emit("thunder_hit")
	else:
		feedback.emit("miss")
	if last and active and rounds.is_empty():
		_start_reload(on_beat)


func restore_health(amount: int) -> int:
	var gained := clampi(amount, 0, MAX_HEALTH - hp)
	if hp <= 0 or gained == 0:
		return 0
	hp += gained
	health_changed.emit()
	return gained


func take_hit(amount: int = 1) -> void:
	if not active or _dash_left > 0.0 or _hurt_guard > 0.0 or amount <= 0:
		return
	if keepsake == &"silk" and charm_ready:
		charm_ready = false
		_hurt_guard = 0.85
		feedback.emit("guard")
		return
	if _use_blessing(&"brocade"):
		_hurt_guard = 0.85
		feedback.emit("brocade_guard")
		return
	hp = maxi(hp - amount, 0)
	_hurt_guard = 0.85
	health_changed.emit()
	feedback.emit("hurt")
	if hp == 0:
		set_active(false)
		died.emit()


func _physics_process(delta: float) -> void:
	if not active:
		return
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_hurt_guard = maxf(0.0, _hurt_guard - delta)
	var wish := transform.basis * Vector3(_move_input.x, 0.0, _move_input.y) * WALK_SPEED
	if _dash_left > 0.0:
		wish = _dash_vector * DODGE_SPEED
		_dash_left = maxf(0.0, _dash_left - delta)
	velocity.x = wish.x
	velocity.z = wish.z
	if not is_on_floor():
		velocity.y -= 15.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
