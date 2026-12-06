extends Node3D
## Room-scale encounters for the two paths between the tea stall and the stage

signal cleared
signal cue(text: String)
signal sound_requested(kind: String)
signal vitality_changed(title: String, current: int, total: int)

const ExitPose := preload("res://scenes/teahouse/encounter_exit.gd")
const WALKER := preload("res://scenes/teahouse/paper_walker.tscn")
const ROUTE := preload("res://scenes/campaign/paper_route.gd")
const RiverDirector := preload("res://scenes/campaign/river_director.gd")
const TARGET := preload("res://scenes/campaign/road_target.gd")
const BEARER := preload("res://art/campaign/road/lantern_bearer.png")
const CORD := preload("res://art/campaign/road/lantern_cord.png")
const EMBERS := preload("res://art/campaign/road/risen_embers.png")
const LANTERN := preload("res://art/campaign/road/folded_lantern.png")
const SEAM := preload("res://art/campaign/road/floor_seam.png")
const PUPPET := preload("res://art/campaign/road/sleeve_puppet.png")
const SLEEVE := preload("res://art/campaign/road/white_sleeve.png")
const GONG := preload("res://art/campaign/road/side_gong.png")
const DRUM := preload("res://art/campaign/road/drum_warden.png")
const KNOT := preload("res://art/campaign/road/drum_knot.png")
const RING := preload("res://art/campaign/road/strike_ring.png")
const SWEEP := preload("res://art/campaign/road/sleeve_sweep.png")
const IMPACT := preload("res://art/campaign/road/mallet_aftershock.png")
const CHIPS := preload("res://art/campaign/road/flying_splinters.png")
const SHADOW := preload("res://art/teahouse/actors/paper_shadow.png")

class LanternRig:
	var actor: Sprite3D
	var cord: Sprite3D
	var lantern: StaticBody3D
	var seam: Sprite3D
	var lane_x := 0.0
	var raised := false
	var dropping := false
	var fall_speed := 0.0
	var spent := false
	var heat := 0.0

class Burst:
	var sprite: Sprite3D
	var lifetime: float
	var age := 0.0
	var first: int

var room: StringName
var player: CharacterBody3D
var active := false
var finished := false
var walkers: Array[Node3D] = []
var lamps: Array[LanternRig] = []
var _variant := 0
var _rng := RandomNumberGenerator.new()
var _bursts: Array[Burst] = []
var _beat := 0
var _elapsed_beats := 0
var _spawn_queue: Array[Vector3] = []
var _next_walker := 0
var _paper_routes: RefCounted
var river_score_id := "alternate"
var _echo_pair := false

var _puppet: StaticBody3D
var _puppet_art: Sprite3D
var _loose_sleeve: Sprite3D
var _sweep_area: Sprite3D
var _gongs: Array[StaticBody3D] = []
var _gong_art: Array[Sprite3D] = []
var _side := 0
var _call_beat := -100
var _tangled_until := -100
var _puppet_hp := 3
var _puppet_alive := false

var _drum: StaticBody3D
var _drum_art: Sprite3D
var _rope: StaticBody3D
var _drum_seam: Sprite3D
var _slam_ring: Sprite3D
var _rim_embers: Node3D
var _drum_step := 0
var _rope_hp := 2
var _drum_pose := 0
var _stuck_until := -100
var _crack_x := 0.0
var _slam_point := Vector3.ZERO
var _drum_alive := false

func start(which: StringName, hero: CharacterBody3D, variant: int) -> void:
	room = which
	player = hero
	_variant = variant
	_rng.seed = variant
	active = true
	var hand := -1.0 if posmod(variant, 2) == 0 else 1.0
	match room:
		&"market":
			_make_lamp(Vector3(hand * (2.3 + 0.22 * posmod(variant, 3)), 2.55, -3.3), hand)
			_spawn_walker(Vector3(hand * 2.35, 0.04, _rng.randf_range(-4.2, -3.3)))
			_spawn_walker(Vector3(hand * _rng.randf_range(1.1, 2.5), 0.04, _rng.randf_range(-4.7, -3.9)))
			_show_lamps()
			cue.emit("等纸人走到灯下，瞄准纸灯点左键")
		&"wardrobe":
			_paper_routes = ROUTE.new()
			_paper_routes.build(get_tree().get_nodes_in_group(&"charge_obstacle"))
			_spawn_walker(Vector3(-2.2 * hand, 0.04, _rng.randf_range(-2.3, -1.6)))
			_spawn_queue = [Vector3(_rng.randf_range(1.9, 2.8) * hand, 0.04, -4.2), Vector3(_rng.randf_range(0.4, 1.7) * hand, 0.04, -5.7)]
			_next_walker = _rng.randi_range(2, 4)
			cue.emit("引它撞架，再回身打")
		&"riverside":
			for at: Vector3 in RiverDirector.lamp_positions(river_score_id, hand):
				_make_lamp(at, signf(at.x))
			_show_lamps()
			match river_score_id:
				"rest": cue.emit("瞄准两盏纸灯点左键，黑线亮起就侧移")
				"echo": cue.emit("左键打近灯，再踩拍打远灯")
				_: cue.emit("左键打落两盏纸灯，侧移躲开黑线")
		&"backstage":
			_setup_puppet()
			_spawn_walker(Vector3(hand * 2.05, 0.04, -4.5))
			cue.emit("数到三看袖尖　数到四，打它指的那面锣")
		&"drum":
			_setup_drum()
			cue.emit("双槌举高时，躲开地上的红圈")

func set_active(value: bool) -> void:
	active = value and not finished
	for walker in walkers:
		if is_instance_valid(walker):
			walker.set_active(active)

func _sprite(tex: Texture2D, at: Vector3, px: float, frames := 1, parent: Node3D = self) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = tex
	sprite.position = at
	sprite.pixel_size = px
	sprite.hframes = frames
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	parent.add_child(sprite)
	return sprite

func _floor_sprite(tex: Texture2D, at: Vector3, size: Vector2, frames := 1) -> Sprite3D:
	var sprite := _sprite(tex, at, 1.0, frames)
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.rotation.x = -PI / 2.0
	sprite.scale = Vector3(size.x / (tex.get_width() / float(frames)), size.y / tex.get_height(), 1.0)
	return sprite

func _shadow(at: Vector3, size: Vector2) -> void:
	_floor_sprite(SHADOW, at + Vector3.UP * 0.04, size)

func _animate(sprite: Sprite3D, lifetime: float, first := 0) -> void:
	var burst := Burst.new()
	burst.sprite = sprite
	burst.lifetime = lifetime
	burst.first = first
	sprite.frame = first
	_bursts.append(burst)

func _advance_bursts(delta: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var burst := _bursts[i]
		burst.age += delta
		if burst.age >= burst.lifetime:
			burst.sprite.queue_free()
			_bursts.remove_at(i)
		else:
			var count := burst.sprite.hframes - burst.first
			burst.sprite.frame = burst.first + floori(count * burst.age / burst.lifetime)

func _wood_impact(at: Vector3) -> void:
	_animate(_floor_sprite(IMPACT, Vector3(at.x, 0.088, at.z), Vector2(3.7, 3.7), 5), 0.47)
	_animate(_sprite(CHIPS, Vector3(at.x, 0.53, at.z), 0.047, 4), 0.36)

func _target(id: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := TARGET.new()
	body.name = id
	body.position = at
	add_child(body)
	body.fit(size)
	return body

func _spawn_walker(at: Vector3, guards_rack := false) -> void:
	var walker = WALKER.instantiate()
	walker.position = at
	walker.route_guide = _paper_routes
	walker.guards_rack = guards_rack
	add_child(walker)
	walkers.append(walker)
	walker.defeated.connect(_walker_defeated.bind(walker))
	walker.setup(player)
	if guards_rack:
		var knot := _sprite(KNOT, Vector3(0, 1.69, 0.055), 0.016, 1, walker)
		knot.position.y += 0.22
		create_tween().tween_property(knot, "position:y", 1.69, 0.26).set_trans(Tween.TRANS_SINE)
		walker.action.connect(_warden_action.bind(walker))
		vitality_changed.emit("守架纸将", walker.hp, 2)
		cue.emit("守架纸将亮红结　·　撞架或踩拍打")

func _warden_action(kind: String, walker: Node3D) -> void:
	match kind:
		"guard":
			cue.emit("红结护身　·　撞架、踩拍或用亮石")
		"crash":
			cue.emit("它撞歪了衣架　·　趁它站不稳，出手！")
		"wounded":
			vitality_changed.emit("守架纸将", walker.hp, 2)
		"interrupted":
			cue.emit("纸将露了破绽　·　再补一颗！")

func _walker_defeated(walker: Node3D) -> void:
	walkers.erase(walker)
	if walker.guards_rack:
		vitality_changed.emit("", 0, 0)
	_check_clear()

func _show_lamps() -> void:
	var standing := 0
	for rig in lamps:
		if not rig.spent:
			standing += 1
	var title := "灯市挑灯阵" if room == &"market" else "看棚双灯阵"
	vitality_changed.emit(title if standing > 0 else "", standing, lamps.size() if standing > 0 else 0)

func _make_lamp(at: Vector3, side: float) -> void:
	var rig := LanternRig.new()
	lamps.append(rig)
	rig.actor = _sprite(BEARER, at + Vector3(side * 0.93, 0.83, -0.13), 0.031, 2)
	rig.actor.flip_h = side > 0.0
	var mark := rig.actor.position.y
	rig.actor.position.y -= 0.25
	create_tween().tween_property(rig.actor, "position:y", mark, 0.25).set_trans(Tween.TRANS_SINE)
	rig.cord = _sprite(CORD, at + Vector3(-0.045 * side, 0.975, -0.05), 0.031)
	rig.lantern = _target("RaisedLantern%d" % lamps.size(), at, Vector3(1.00, 1.47, 0.37))
	_sprite(LANTERN, Vector3.ZERO, 0.031, 1, rig.lantern)
	rig.lantern.add_to_group(&"shootable_lamps")
	rig.lantern.struck.connect(_drop_lamp.bind(rig))
	rig.seam = _floor_sprite(SEAM, Vector3(0, 0.057, 0), Vector2(1.6, 17.0), 2)
	rig.seam.hide()

func _drop_lamp(on_beat: bool, charged: bool, rig: LanternRig) -> void:
	if not active or rig.dropping or rig.spent:
		return
	if river_score_id == "echo" and rig == lamps[1] and not (on_beat or charged):
		cue.emit("远灯没应　·　踩拍打它，或先装一颗亮石")
		return
	if room == &"riverside" and river_score_id == "echo" and rig == lamps[1]:
		_echo_pair = lamps[0].dropping or lamps[0].spent
	rig.dropping = true
	rig.cord.hide()
	rig.raised = false
	rig.lantern.collision_layer = 0
	rig.seam.hide()
	rig.actor.frame = 0
	if room == &"riverside" and river_score_id == "echo" and rig == lamps[0] and not lamps[1].spent:
		cue.emit("近灯脱钩　·　转身瞄远灯，踩拍出手")
	else:
		cue.emit("纸灯脱钩了")

func _land(rig: LanternRig) -> void:
	rig.dropping = false
	rig.spent = true
	ExitPose.play(rig.actor,self)
	rig.actor.hide()
	rig.lantern.hide()
	_show_lamps()
	sound_requested.emit("hit")
	var crushed := false
	for walker in walkers.duplicate():
		var distance: Vector3 = walker.position - rig.lantern.position
		if Vector2(distance.x, distance.z).length() <= 2.25:
			walker.hit(true, true)
			crushed = true
	if crushed and not finished:
		cue.emit("灯砸中了！对准剩下的纸人点左键")
	if room == &"riverside" and lamps.all(func(lamp): return lamp.spent):
		var state = get_node("/root/RunState")
		state.earn_achievement(&"river_lamp")
		if _echo_pair:
			state.earn_achievement(&"river_echo")
	_check_clear()

func _raise(rig: LanternRig) -> void:
	if rig.spent or rig.dropping:
		return
	rig.lane_x = clampf(player.position.x, -6.6, 6.6)
	rig.raised = true
	rig.actor.frame = 1
	rig.seam.position.x = rig.lane_x
	rig.seam.frame = 0
	rig.seam.show()
	if river_score_id == "rest":
		cue.emit("灯起　·　黑线两拍后扫来，侧移打灯")
	elif river_score_id == "echo" and rig == lamps[1]:
		cue.emit("远灯起　·　离开黑线，踩拍击灯")
	else:
		cue.emit("躲开黑线，瞄准抬起的纸灯点左键")

func _sweep(rig: LanternRig) -> void:
	if not rig.raised:
		return
	rig.raised = false
	rig.actor.frame = 0
	rig.seam.frame = 1
	rig.heat = 0.32
	sound_requested.emit("shot")
	if absf(player.position.x - rig.lane_x) < 0.72 and absf(player.position.z) < 8.5:
		player.take_hit(1)

func _setup_puppet() -> void:
	_puppet_alive = true
	vitality_changed.emit("长袖木偶", _puppet_hp, 3)
	var at := Vector3(0, 1.49, -3.4)
	_puppet = _target("SleevePuppet", at, Vector3(1.06, 2.68, 0.62))
	_puppet.struck.connect(_hit_puppet)
	_puppet_art = _sprite(PUPPET, Vector3.ZERO, 0.033, 3, _puppet)
	_shadow(Vector3(0, 0, at.z), Vector2(1.35, 0.74))
	_loose_sleeve = _sprite(SLEEVE, Vector3.ZERO, 0.034)
	_loose_sleeve.hide()
	_sweep_area = _floor_sprite(SWEEP, Vector3(0, 0.071, 1.15), Vector2(7.2, 13.3), 4)
	_sweep_area.hide()
	for i in 2:
		var x := -2.8 if i == 0 else 2.8
		var gong := _target("LeftGong" if i == 0 else "RightGong", Vector3(x, 1.53, -3.1), Vector3(1.30, 1.47, 0.43))
		gong.add_to_group(&"stage_gongs")
		_gongs.append(gong)
		_gong_art.append(_sprite(GONG, Vector3.DOWN * 0.06, 0.048, 2, gong))
		gong.struck.connect(_ring_side.bind(i))

func _puppet_calls(index: int) -> void:
	if not _puppet_alive:
		return
	if _beat < _tangled_until:
		return
	if _puppet_art.frame == 2:
		_puppet_art.frame = 0
		for gong in _gong_art:
			gong.frame = 0
	if index == _call_beat + 2:
		# The sleeve sweeps the indicated half of the boards; paper bodies can be caught there too
		var sign_x := -1.0 if _side == 0 else 1.0
		var flash := _floor_sprite(SWEEP, _sweep_area.position + Vector3.UP * 0.008, Vector2(7.2, 13.3), 4)
		flash.flip_h = _sweep_area.flip_h
		_animate(flash, 0.34, 1)
		_sweep_area.hide()
		if _in_sleeve_lane(player.position, sign_x):
			player.take_hit(1)
		for walker in walkers.duplicate():
			if _in_sleeve_lane(walker.position, sign_x):
				walker.hit(true, true)
		_loose_sleeve.hide()
		_puppet_art.frame = 0
	if posmod(index, 4) == 3:
		_call_beat = index
		_side = posmod(floori(index / 4.0) + _variant, 2)
		_puppet_art.frame = 1
		_puppet_art.flip_h = _side == 0
		_loose_sleeve.position = Vector3(-1.60 if _side == 0 else 1.60, 1.96, -3.2)
		_loose_sleeve.flip_h = _side == 0
		_loose_sleeve.show()
		_sweep_area.position.x = -3.38 if _side == 0 else 3.38
		_sweep_area.flip_h = _side == 1
		_sweep_area.show()
		cue.emit("飞袖锁锣 · 三　看白袖！")
	elif index == _call_beat + 1:
		cue.emit("四　敲左锣！" if _side == 0 else "四　敲右锣！")

func _in_sleeve_lane(at: Vector3, sign_x: float) -> bool:
	return at.x * sign_x >= -0.22 and at.z >= -5.5 and at.z <= 7.8

func _ring_side(_on_beat: bool, _charged: bool, idx: int) -> void:
	if not active or not _puppet_alive:
		return
	if _beat < _tangled_until:
		cue.emit("袖子已经缠住了　打木偶的身子")
		return
	var slot := _beat
	if is_instance_valid(player.beat_clock):
		slot = player.beat_clock.beat_slot()
	if idx != _side or (_beat != _call_beat + 1 and slot != _call_beat + 1):
		cue.emit("等第三拍看袖尖，第四拍再敲")
		return
	_gong_art[idx].frame = 1
	_puppet_art.frame = 2
	_loose_sleeve.hide()
	_sweep_area.hide()
	_tangled_until = _call_beat + 5
	sound_requested.emit("beat_hit")
	cue.emit("锣响了，袖子缠住了　打木偶！")

func _hit_puppet(_on_beat: bool, charged: bool) -> void:
	if not active or not _puppet_alive:
		return
	if _beat >= _tangled_until:
		cue.emit("白袖挡住了石子　第四拍敲它指的锣")
		return
	_puppet_hp = maxi(0, _puppet_hp - (2 if charged else 1))
	if _puppet_hp > 0:
		vitality_changed.emit("长袖木偶", _puppet_hp, 3)
	else:
		vitality_changed.emit("", 0, 0)
		_puppet_alive = false
		_puppet.collision_layer = 0
		ExitPose.play(_puppet_art,self)
		_puppet.hide()
		_loose_sleeve.hide()
		_sweep_area.hide()
		for gong in _gongs:
			gong.collision_layer = 0
		if not walkers.is_empty():
			cue.emit("木偶散架了　还有纸人")
		_check_clear()

func _setup_drum() -> void:
	_drum_alive = true
	vitality_changed.emit("双槌鼓腹", _rope_hp, 2)
	_drum = _target("DrumWarden", Vector3(0, 1.45, -3.3), Vector3(1.62, 2.65, 1.38))
	_drum.struck.connect(_hit_hide)
	_drum_art = _sprite(DRUM, Vector3.ZERO, 0.032, 6, _drum)
	_rope = _target("BackKnot", Vector3(0, 1.42, -4.17), Vector3(0.98, 0.84, 0.27))
	_sprite(KNOT, Vector3.ZERO, 0.031, 1, _rope)
	_rope.hide()
	_rope.collision_layer = 0
	_shadow(Vector3(0, 0, -3.3), Vector2(2.65, 1.4))
	_rope.struck.connect(_hit_rope)
	_slam_ring = _floor_sprite(RING, Vector3.ZERO, Vector2(3.1, 3.1))
	_slam_ring.hide()
	_rim_embers = Node3D.new()
	add_child(_rim_embers)
	for i in 8:
		var angle := TAU * i / 8.0
		_sprite(EMBERS, Vector3(cos(angle) * 1.47, 0.55, sin(angle) * 1.47), 0.042, 1, _rim_embers)
	_rim_embers.hide()
	_drum_seam = _floor_sprite(SEAM, Vector3(0, 0.06, 0), Vector2(1.9, 17.0), 2)
	_drum_seam.hide()

func _hit_hide(_on_beat: bool, _charged: bool) -> void:
	if active and _drum_alive:
		cue.emit("正面是鼓皮　等双槌卡住，绕到背后打绳结")

func _warn_crack(left: bool) -> void:
	_crack_x = clampf(player.position.x + (-0.47 if left else 0.47), -6.7, 6.7)
	_drum_seam.position.x = _crack_x
	_drum_seam.frame = 0
	_drum_seam.show()
	_drum_pose = 1 if left else 2
	cue.emit("双槌裂板 · 左　离开地上的裂纹" if left else "右槌抬起　再挪一步")

func _crack_lands() -> void:
	_animate(_floor_sprite(SEAM, Vector3(_crack_x, 0.074, 0), Vector2(1.9, 17.0), 2), 0.30, 1)
	_wood_impact(Vector3(_crack_x, 0, clampf(player.position.z - 1.2, -7, 6)))
	if absf(player.position.x - _crack_x) < 0.77 and absf(player.position.z) < 8.5:
		player.take_hit(1)
	sound_requested.emit("hit")

func _drum_phrase() -> void:
	if not _drum_alive or not active:
		return
	if _beat < _stuck_until:
		return
	match _drum_step:
		0:
			_rope.hide()
			_rope.collision_layer = 0
			_warn_crack(true)
		1:
			_crack_lands()
			_warn_crack(false)
		2:
			_crack_lands()
			_drum_seam.hide()
			_drum_pose = 3
			_slam_point = player.position
			_slam_ring.position = Vector3(_slam_point.x, 0.067, _slam_point.z)
			_slam_ring.show()
			_rim_embers.position = Vector3(_slam_point.x, 0, _slam_point.z)
			_rim_embers.show()
			cue.emit("双槌举高了！离开红圈，准备绕背")
		3:
			_slam_ring.hide()
			_rim_embers.hide()
			_wood_impact(_slam_point)
			var miss := Vector2(player.position.x - _slam_point.x, player.position.z - _slam_point.z).length() > 1.50
			var hp_before := int(player.hp)
			if not miss:
				player.take_hit(1)
				miss = player.hp == hp_before
			sound_requested.emit("hit")
			if miss:
				_drum_pose = 4
				_stuck_until = _beat + 7
				_rope.show()
				_rope.collision_layer = 4
				cue.emit("两把槌子都卡住了　绕到背后打红绳结！")
			else:
				_drum_pose = 0
				cue.emit("它会朝你刚才站的地方砸　看见红圈就闪")
	_drum_step = posmod(_drum_step + 1, 4)

func _hit_rope(_on_beat: bool, charged: bool) -> void:
	if not active or not _drum_alive or _beat >= _stuck_until:
		return
	if player.position.z > _drum.position.z - 0.40:
		cue.emit("转到它身后　红绳系在背面")
		return
	_rope_hp = maxi(0, _rope_hp - (2 if charged else 1))
	if _rope_hp <= 0:
		vitality_changed.emit("", 0, 0)
		_drum_alive = false
		_drum.collision_layer = 0
		_rope.collision_layer = 0
		_rope.hide()
		ExitPose.play(_drum_art,self)
		_drum.hide()
		_drum_seam.hide()
		_slam_ring.hide()
		_check_clear()
	else:
		vitality_changed.emit("双槌鼓腹", _rope_hp, 2)
		cue.emit("绳子松了　再来一颗！")

func on_beat(index: int) -> void:
	if not active:
		return
	_beat = index
	_elapsed_beats += 1
	if not _spawn_queue.is_empty() and _elapsed_beats >= _next_walker:
		var is_warden := room == &"wardrobe" and _spawn_queue.size() == 1
		_spawn_walker(_spawn_queue.pop_front(), is_warden)
		_next_walker += 3
	for walker in walkers:
		walker.on_beat(index)
	match room:
		&"market", &"riverside":
			var lead := 2 if river_score_id == "rest" else 1
			for i in lamps.size():
				var phase := posmod(index + 2 * lead * i, 4 * lead)
				if phase == 0:
					_raise(lamps[i])
				elif phase == lead:
					_sweep(lamps[i])
		&"backstage":
			_puppet_calls(index)
		&"drum":
			_drum_phrase()

func _physics_process(delta: float) -> void:
	if not active:
		return
	_advance_bursts(delta)
	for rig in lamps:
		if rig.dropping:
			rig.fall_speed += 21.0 * delta
			rig.lantern.position.y -= rig.fall_speed * delta
			if rig.lantern.position.y <= 0.27:
				_land(rig)
		elif rig.heat > 0.0:
			rig.heat -= delta
			if rig.heat <= 0.0:
				rig.seam.hide()
	if _drum_alive:
		var behind := player.position.z < _drum.position.z - 0.50
		_drum_art.frame = 5 if behind else _drum_pose

func _check_clear() -> void:
	if finished or not active or _drum_alive or _puppet_alive:
		return
	if not walkers.is_empty() or not _spawn_queue.is_empty():
		return
	for rig in lamps:
		if not rig.spent:
			return
	finished = true
	active = false
	for burst in _bursts:
		burst.sprite.queue_free()
	_bursts.clear()
	cleared.emit()
