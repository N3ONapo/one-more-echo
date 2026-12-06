extends Node3D
const CastName := preload("res://scenes/teahouse/cast_name.gd")

signal cleared
signal final_gong
signal cue(text: String)
signal reunited
signal vitality_changed(title: String, current: int, total: int)

const HitTarget := preload("res://scenes/campaign/stage_hit_target.gd")
const MASTER := preload("res://art/campaign/finale/embroidered_master.png")
const GONG := preload("res://art/campaign/finale/three_gongs.png")
const ROPE := preload("res://art/campaign/finale/red_rope.png")
const WINDOW := preload("res://art/campaign/finale/trick_window.png")
const BOARD := preload("res://art/campaign/finale/tipped_board.png")
const AUDIENCE := preload("res://art/campaign/finale/opera_spectators.png")
const CAST_SILKS := preload("res://art/campaign/finale/opera_silks.png")
const CREST := preload("res://art/campaign/finale/echo_crest.png")
const WAVE_TELEGRAPH := preload("res://art/campaign/finale/wave_telegraph.png")
const GONG_RACK := preload("res://art/campaign/finale/gong_rack.png")
const BEARER := preload("res://art/campaign/road/lantern_bearer.png")
const WAVE := preload("res://art/campaign/finale/silk_wave.png")
const SAFE_MARKER := preload("res://art/campaign/finale/safe_step_marker.png")
const FOOTING := preload("res://art/campaign/finale/safe_footing.png")
const RIPPLE := preload("res://art/campaign/finale/gong_ripple.png")
const FATHER := preload("res://art/campaign/finale/father.png")
const FLOOR_WARNING := preload("res://art/campaign/finale/warning_weave.png")
const GIRL := preload("res://art/teahouse/actors/ribbon_girl.png")
const QUEST := preload("res://art/teahouse/actors/quest_question.png")
const LANTERN := preload("res://art/river_pavilion/paper_lantern_large.png")
const FONT := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const FAMILY_SPOT := Vector3(-9.6, 0, 1)
const GONG_NAMES := ["左边双穗锣", "中间圆锣", "右边缺角锣"]
const MAX_STITCHES := 9

enum Phase { SLEEVES, WINDOWS, TIMBER, ENCORE }
enum Pose { REST, LEFT, MIDDLE, RIGHT, UP, BOW }
enum Gesture { NONE, ENTER, BEHIND_SCREEN, SHED_ROBE, BOW_OUT }
const MASTER_MARK := Vector3(0,1.41,-4.9)
const GESTURE_LENGTH := 0.95

var phase := Phase.SLEEVES
var stitches := MAX_STITCHES
var player: CharacterBody3D
var _active := false
var _gesture := Gesture.NONE
var _gesture_time := 0.0
# 满台还声 uses its own clock so a new phase always gives the full first warning
enum Crescendo { IDLE, WINDUP, WAVE, RECOVER }
const LANE_EDGES := [-13.5, -2.25, 2.25, 13.5]
const WAVE_FROM := -10.45
const WAVE_TO := 14.65
const WAVE_LENGTH := WAVE_TO-WAVE_FROM
const WAVE_CENTER := (WAVE_TO+WAVE_FROM)*0.5
const LANE_NAMES := ["左", "中", "右"]
var _crescendo := Crescendo.IDLE
var _crescendo_wave := 0
var _safe_lane := 1
var _crescendo_time := 0.0
var _wave_z := WAVE_FROM
var _windup_needed := 0.0
var _sleeve_x := 0.0
var _wave_touched := false
var _timber_cycles := 0
var _has_cast := false
var _wave_fronts: Array[Sprite3D] = []
var _wave_signals: Array[Sprite3D] = []
var _safe_strip: Sprite3D
var _safe_beacon: Sprite3D
var _rims: Array[Sprite3D] = []
var _silks: Sprite3D
var _crests: Array[Sprite3D] = []
var _bearer: Sprite3D
var _started := false
var _finished := false
var _family_seen := false
var _seed := 0
var _count := 0
var _turn := 0
var _aim_gong := 0
var _real_window := 0
var _knot_beats := 0
var _open_beat := -100
var _beat_index := 0
var _poses_clock := 0.0
var _locked_spot := Vector3.ZERO
var _lantern_lane := 0.0
var _lantern_out := false
var _family_linger := 0.0
var _master: Sprite3D
var _master_body: StaticBody3D
var _rope: Sprite3D
var _rope_body: StaticBody3D
var _gongs: Array[StaticBody3D] = []
var _gong_pictures: Array[Sprite3D] = []
var _windows: Array[Node3D] = []
var _window_bodies: Array[StaticBody3D] = []
var _planks: Array[Sprite3D] = []
var _audience: Array[Sprite3D] = []
var _lantern: Sprite3D
var _lantern_body: StaticBody3D
var _slam_cue: Sprite3D
var _slam_echo: Sprite3D
var _strike: Sprite3D
var _strike_tween: Tween
var _warning: Sprite3D
var _family: Node3D
var _family_bubble: Label3D
var _family_marker: Sprite3D
var _step_sound: AudioStreamPlayer3D
var _gong_sound: AudioStreamPlayer3D

func start(_room: StringName, actor: CharacterBody3D, variant: int) -> void:
	if _started:
		return
	_started = true
	player = actor
	_seed = posmod(variant, 6)
	_build_stage()
	_change_phase(Phase.SLEEVES)
	_begin_gesture(Gesture.ENTER)
	set_active(true)

func set_active(value: bool) -> void:
	_active = value and not _finished
	set_process(_active)
	set_physics_process(_active)
	if not _active and is_instance_valid(_gong_sound):
		_gong_sound.stop()
		_step_sound.stop()

func _sprite(parent: Node3D, tex: Texture2D, at: Vector3, density: float, columns := 1, rows := 1) -> Sprite3D:
	var pic := Sprite3D.new()
	pic.texture = tex
	pic.hframes = columns
	pic.vframes = rows
	pic.pixel_size = density
	pic.position = at
	pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pic)
	return pic

func _target(title: StringName, at: Vector3, extent: Vector3) -> StaticBody3D:
	var target := HitTarget.new()
	target.name = title
	target.collision_layer = 4
	target.collision_mask = 0
	target.position = at
	var box := BoxShape3D.new()
	box.size = extent
	var collider := CollisionShape3D.new()
	collider.shape = box
	target.add_child(collider)
	add_child(target)
	target.struck.connect(_on_struck)
	return target

func _build_stage() -> void:
	_master = _sprite(self, MASTER, MASTER_MARK, .032, 6, 2)
	_master_body = _target(&"TroupeMaster", Vector3(0, 1.30, -4.9), Vector3(1.01, 2.45, .46))
	_rope = _sprite(self, ROPE, Vector3(0, 1.24, -4.56), .033)
	_rope_body = _target(&"NeckKnot", _rope.position, Vector3(.85, .91, .42))
	_rope_body.add_to_group(&"stage_knots")
	var spots := [Vector3(-3.5, 1.65, -2.8), Vector3(0, 3.40, -5.4), Vector3(3.5, 1.65, -2.8)]
	for i in 3:
		var at: Vector3 = spots[i]
		if i != 1:
			var rack := _sprite(self, GONG_RACK, Vector3(at.x,1.30,at.z-.13), .0393)
			rack.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			var support := StaticBody3D.new()
			support.collision_layer = CastName.FOOTPRINT_LAYER
			support.collision_mask = 0
			rack.add_child(support)
			var timber := BoxShape3D.new()
			timber.size = Vector3(0.18,2.52,0.20)
			for side: float in [-1.0,1.0]:
				var upright := CollisionShape3D.new()
				upright.shape = timber
				upright.position.x = side*1.03
				support.add_child(upright)
		var pic := _sprite(self, GONG, at, .030, 3)
		pic.frame = i
		var body := _target(StringName("Gong%d" % i), at, Vector3(1.12, 1.27, .42))
		body.set_meta(&"gong", i)
		body.add_to_group(&"stage_gongs")
		_gong_pictures.append(pic)
		_gongs.append(body)
	for i in 3:
		var window := Node3D.new()
		window.position = Vector3((i-1)*2.65, 0, -4.9)
		add_child(window)
		var frame := _sprite(window, WINDOW, Vector3(0,1.5,-.09), .0465)
		frame.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var shadow := _sprite(window, MASTER, Vector3(0,1.48,.01), .026, 6, 2)
		shadow.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		shadow.modulate = Color("#777398")
		var plank := _sprite(window, BOARD, Vector3(0,.24,.12), .044)
		plank.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var body := _target(StringName("Window%d" % i), window.position + Vector3(0,1.38,0), Vector3(1.56,2.54,.38))
		body.set_meta(&"window", i)
		_windows.append(window)
		_planks.append(plank)
		_window_bodies.append(body)
	_bearer = _sprite(self, BEARER, Vector3(4.72,2.23,-5.05), .028, 2)
	_bearer.flip_h = true
	_lantern = _sprite(self, LANTERN, Vector3(4.1,3.0,-4.8), 1.30 / LANTERN.get_height())
	_lantern_body = _target(&"SideLantern", _lantern.position, Vector3(.94,1.4,.6))
	_warning = _sprite(self, FLOOR_WARNING, Vector3.ZERO, 1.0)
	_warning.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_warning.rotation.x = -PI/2
	_warning.visible = false
	_strike = _floor_art(WAVE)
	# At eye height the locked circle falls below the camera. Repeat its rim
	# above the floor, inheriting the footprint and lifetime of each sprite.
	_slam_cue = _sprite(_warning, RIPPLE, Vector3(0,0,0.91), 32.0 / RIPPLE.get_width())
	_slam_echo = _sprite(_strike, RIPPLE, Vector3.ZERO, 1.0)
	for rim: Sprite3D in [_slam_cue, _slam_echo]:
		rim.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		rim.hide()
	_slam_cue.modulate = Color("#ff956a")
	_build_audience()
	_build_family()
	_build_crescendo_art()
	_step_sound = _instrument(false)
	_gong_sound = _instrument(true)

func _build_audience() -> void:
	# Leave a spare place beside the boatman. The child and costumer share a bench.
	var benches := [[6, 1], [2, 4, 7], [0, 5, 3], [6, 2], [1, 7], [3, 5, 0]]
	for index in benches.size():
		var row := floori(index / 2.0)
		var side := -1.0 if index % 2 == 0 else 1.0
		var guests: Array = benches[index]
		for seat in guests.size():
			var offset := (float(seat) - (guests.size() - 1) * 0.5) * 0.77
			var at := Vector3(side * 11.45 + offset, 0.756, [-2.6, -0.25, 2.1][row] + 0.12)
			var spectator := _sprite(self, AUDIENCE, at, 0.028, 8, 2)
			spectator.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			spectator.flip_h = side > 0.0
			spectator.rotation.y = -side * (0.22 + 0.08 * (seat % 2))
			spectator.modulate = Color("#c2bcc8") if row == 0 else Color("#d5cbd0")
			spectator.frame = guests[seat]
			_audience.append(spectator)

func _build_family() -> void:
	_family = Node3D.new()
	_family.name = &"ThirdRowFamily"
	_family.position = FAMILY_SPOT
	add_child(_family)
	var father := _sprite(_family, FATHER, Vector3(-.54,.82,0), .026)
	CastName.above(father,&"girl_father",Vector3(-0.12,0.04,0))
	CastName.add_footprint(father,.82,.29)
	var girl := _sprite(_family, GIRL, Vector3(.30,.625,.12), 1.25 / GIRL.get_height(), 3)
	girl.flip_h = true
	CastName.above(girl,&"ribbon_girl",Vector3(0.12,0,0))
	CastName.add_footprint(girl,.625,.24)
	_family_marker = _sprite(_family, QUEST, Vector3(.30,1.85,.12), .016, 2)
	_family_bubble = Label3D.new()
	_family_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_family_bubble.font = FONT
	_family_bubble.font_size = 16
	_family_bubble.outline_size = 4
	_family_bubble.pixel_size = .012
	_family_bubble.position = Vector3(.10,2.29,.12)
	_family_bubble.modulate = Color("#fff2bc")
	_family_bubble.outline_modulate = Color("#453654")
	_family_bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_family.add_child(_family_bubble)
	_family_bubble.visible = false
	_family.visible = false

func _instrument(metal: bool) -> AudioStreamPlayer3D:
	var rate := 22050
	var length := int(rate * (1.3 if metal else .45))
	var data := PackedByteArray()
	data.resize(length*2)
	for i in length:
		var t := float(i)/rate
		var sound: float
		if metal:
			sound = (.43*sin(TAU*173*t) + .27*sin(TAU*279*t)+.16*sin(TAU*391*t)+.09*sin(TAU*649*t))*exp(-4*t)
		else:
			sound = (.66*sin(TAU*(65*t + .4*(1-exp(-24*t)))) + .15*sin(TAU*154*t))*exp(-9*t)
		data.encode_s16(i*2, roundi(26000 * sound * minf(1.0, t*300)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var source := AudioStreamPlayer3D.new()
	source.stream = stream
	source.unit_size = 9
	source.max_distance = 35
	source.volume_db = -9 if metal else -6
	add_child(source)
	return source

func _set_knot(visible_now: bool) -> void:
	_rope.visible = visible_now
	_rope_body.enable_target(visible_now)

func _show_windows(enabled: bool) -> void:
	for i in 3:
		_windows[i].visible = enabled
		_window_bodies[i].enable_target(enabled)
		_planks[i].visible = enabled and i == _real_window

func _set_lamp(enabled: bool) -> void:
	_bearer.visible = enabled
	_lantern.visible = enabled
	_lantern_body.enable_target(enabled)

func _set_pose(pose: Pose) -> void:
	_master.frame = int(pose) + (6 if phase == Phase.TIMBER else 0)

func _report_vitality() -> void:
	if phase == Phase.ENCORE:
		vitality_changed.emit("", 0, 0)
	else:
		var names := ["白袖", "影窗", "木架"]
		vitality_changed.emit("班主　·　" + str(names[phase]), stitches, MAX_STITCHES)

func _begin_gesture(which: Gesture) -> void:
	_gesture = which
	_gesture_time = 0
	_count = 0
	_open_beat = -100
	_knot_beats = 0
	_set_knot(false)
	_show_windows(false)
	_set_lamp(false)
	_warning.hide()
	_master.show()
	_master.position = MASTER_MARK
	_master_body.enable_target(false)
	_set_pose(Pose.BOW if which==Gesture.ENTER else Pose.UP)
	if which == Gesture.BOW_OUT:
		vitality_changed.emit("",0,0)
	elif which == Gesture.BEHIND_SCREEN or which == Gesture.SHED_ROBE:
		vitality_changed.emit("班主",stitches,MAX_STITCHES)
	else:
		_report_vitality()
	match which:
		Gesture.ENTER: cue.emit("班主亮相 · E 略过")
		Gesture.BEHIND_SCREEN: cue.emit("班主退入影窗")
		Gesture.SHED_ROBE: cue.emit("戏袍脱落")
		Gesture.BOW_OUT: cue.emit("班主收袖谢台")

func _gesture_step(delta: float) -> void:
	var before := _gesture_time
	_gesture_time += delta
	var t := minf(_gesture_time / GESTURE_LENGTH,1.0)
	var accent := before < 0.32 and _gesture_time >= 0.32
	match _gesture:
		Gesture.ENTER:
			_master.position.y = MASTER_MARK.y - 0.22 * (1.0 - smoothstep(0.0,0.55,t))
			if accent:
				_set_pose(Pose.LEFT)
				_warn_lane(-1)
				_step_sound.position = Vector3(-3.5,1.1,-4.9)
				_step_sound.play()
				cue.emit("白袖指左 · 让开左道")
		Gesture.BEHIND_SCREEN:
			var next_window := posmod(_seed + 2*_turn,3)
			_master.position.x = _windows[next_window].position.x * smoothstep(0.15,0.9,t)
			_master.position.y = MASTER_MARK.y - 0.32 * t
			if accent:
				_set_pose(Pose.BOW)
				_step_sound.position = _windows[next_window].position
				_step_sound.play()
		Gesture.SHED_ROBE:
			_master.position.y = MASTER_MARK.y + 0.15 * sin(t*PI)
			if accent:
				_master.frame = 6 + Pose.UP
				_step_sound.position = MASTER_MARK
				_step_sound.play()
		Gesture.BOW_OUT:
			_master.position.y = MASTER_MARK.y - 0.24 * smoothstep(0.15,0.65,t)
			if accent:
				_set_pose(Pose.BOW)
				_gong_sound.position = MASTER_MARK
				_gong_sound.pitch_scale = 0.78
				_gong_sound.play()
	if t >= 1.0: skip_gesture()

func skip_gesture() -> bool:
	if _gesture == Gesture.NONE: return false
	var finished_gesture := _gesture
	_gesture = Gesture.NONE
	_master.position = MASTER_MARK
	match finished_gesture:
		Gesture.ENTER:
			_master_body.enable_target(true)
			_set_pose(Pose.LEFT)
			_warn_lane(-1)
			cue.emit("白袖指左 · 让开左道")
		Gesture.BEHIND_SCREEN: _change_phase(Phase.WINDOWS)
		Gesture.SHED_ROBE: _change_phase(Phase.TIMBER)
		Gesture.BOW_OUT: _change_phase(Phase.ENCORE)
	return true

func _change_phase(next: Phase) -> void:
	phase = next
	_report_vitality()
	_count = 0
	_knot_beats = 0
	_open_beat = -100
	_warning.hide()
	_set_knot(false)
	_show_windows(phase == Phase.WINDOWS)
	_set_lamp(phase == Phase.WINDOWS and not _lantern_out)
	_master.visible = phase == Phase.SLEEVES or phase == Phase.TIMBER
	_master_body.enable_target(_master.visible)
	_set_pose(Pose.REST)
	_silks.hide()
	match phase:
		Phase.SLEEVES:
			cue.emit("班主登台　看白袖指哪面锣")
		Phase.WINDOWS:
			_pick_window()
			cue.emit("三扇影窗　谁脚下的木板翘了？")
		Phase.TIMBER:
			for i in range(0,_audience.size(),2):
				_audience[i].frame = _audience[i].frame % 8 + 8
			if not _has_cast:
				_begin_crescendo()
			else:
				_warn_lane(-1)
				cue.emit("戏袍只剩木架　先躲左扫")
		Phase.ENCORE:
			for spectator in _audience:
				spectator.frame = spectator.frame % 8 + 8
			_family.show()
			cleared.emit()
			cue.emit("第三排的兔灯亮了　准备好时敲任意一面锣")

func _pick_window() -> void:
	_real_window = posmod(_seed + 2*_turn,3)
	_turn += 1
	_show_windows(true)
	_master.hide()
	_master_body.enable_target(false)

func _warn_rect(x: float, z: float, width: float, depth: float) -> void:
	_slam_cue.hide()
	_warning.position = Vector3(x,.035,z)
	_warning.scale = Vector3(width/32,depth/32,1)
	_warning.show()

func _warn_lane(side: int) -> void:
	_sleeve_x = clampf(player.global_position.x*side,3.0,11.3)*side
	_warn_rect(_sleeve_x,WAVE_CENTER,4.4,WAVE_LENGTH)

func _warn_slam() -> void:
	_locked_spot = player.global_position
	_warn_rect(_locked_spot.x, _locked_spot.z, 2.70, 2.70)
	_slam_cue.show()
	_set_pose(Pose.UP)

func _impact(tex: Texture2D, center: Vector3, area: Vector2, start_fraction: Vector2) -> void:
	if _strike_tween: _strike_tween.kill()
	_slam_echo.visible = tex == RIPPLE
	_slam_echo.position.z = 0.52
	_strike.texture = tex
	_strike.position = Vector3(center.x, 0.085, center.z)
	var extent := Vector3(area.x / tex.get_width(), area.y / tex.get_height(), 1.0)
	_strike.scale = extent * Vector3(start_fraction.x, start_fraction.y, 1.0)
	_strike.show()
	_strike_tween = create_tween()
	_strike_tween.tween_property(_strike, "scale", extent, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _slam_echo.visible:
		_strike_tween.parallel().tween_property(_slam_echo, "position:z", 1.09, 0.16)
	_strike_tween.tween_interval(0.14)
	_strike_tween.tween_callback(_strike.hide)

func _sweep(side: int) -> void:
	_impact(WAVE, Vector3(_sleeve_x, 0, WAVE_CENTER), Vector2(4.4, WAVE_LENGTH), Vector2(0.18, 1))
	if signf(_sleeve_x)==side and absf(player.global_position.x-_sleeve_x)<2.2:
		player.call("take_hit",1)

func _slam() -> void:
	_impact(RIPPLE, _locked_spot, Vector2(2.7, 2.7), Vector2(0.18, 0.18))
	if Vector2(player.global_position.x-_locked_spot.x, player.global_position.z-_locked_spot.z).length() < 1.35:
		player.call("take_hit",1)

func _point() -> void:
	_aim_gong = posmod(_seed + _turn*2,3)
	_turn += 1
	_open_beat = _beat_index+1
	_set_pose([Pose.LEFT,Pose.MIDDLE,Pose.RIGHT][_aim_gong])
	cue.emit("三　袖尖指%s　下一拍敲" % GONG_NAMES[_aim_gong])

func _ring(i: int) -> void:
	_gong_sound.position = _gongs[i].position
	_gong_sound.pitch_scale = [1.10,.94,1.19][i]
	_gong_sound.play()
	_gong_pictures[i].rotate_z(.12)

func on_beat(index: int) -> void:
	if not _active or _gesture != Gesture.NONE or phase == Phase.ENCORE or not is_instance_valid(player):
		return
	_beat_index = index
	if _crescendo != Crescendo.IDLE:
		return
	if phase == Phase.TIMBER and _count == 8 and _timber_cycles >= 2:
		_begin_crescendo()
		return
	if _knot_beats > 0:
		_knot_beats -= 1
		if _knot_beats == 0:
			_change_phase(phase)
		return
	_count = _count % 8 + 1
	if phase == Phase.WINDOWS:
		_window_beat()
		return
	if phase == Phase.SLEEVES:
		match _count:
			1:
				_warn_lane(-1)
				_set_pose(Pose.LEFT)
				cue.emit("左边要扫了　往中间让")
			2:
				_sweep(-1)
				_warning.hide()
				_set_pose(Pose.REST)
			3:
				_warn_slam()
				cue.emit("抬槌了　离开亮框")
			4:
				_slam()
				_warning.hide()
				_set_pose(Pose.REST)
	else:
		match _count:
			1:
				_sweep(-1)
				_set_pose(Pose.RIGHT)
				_warn_lane(1)
				cue.emit("右扫　回中间")
			2:
				_sweep(1)
				_set_pose(Pose.REST)
				_warning.hide()
			3:
				_warn_slam()
				cue.emit("举槌　离开亮框")
			4:
				_slam()
				_warning.hide()
				_set_pose(Pose.BOW)
	match _count:
		5:
			_set_pose(Pose.REST)
			cue.emit("一　缺石就按 R")
		6:
			cue.emit("二　留一颗打绳结")
		7:
			_point()
		8:
			cue.emit("四　敲%s" % GONG_NAMES[_aim_gong])
			if phase == Phase.TIMBER:
				_timber_cycles += 1
				_warn_lane(-1)

func _window_beat() -> void:
	match _count:
		1, 5:
			_step_sound.position = _windows[_real_window].position
			_step_sound.play()
			if not _lantern_out:
				_lantern_lane = player.global_position.x
				_warn_rect(_lantern_lane,WAVE_CENTER,1.35,WAVE_LENGTH)
				cue.emit("灯火要扫过来了　横着挪一步")
			else:
				cue.emit("听脚步　打翘起的木板上那个人影")
		3, 7:
			if not _lantern_out and absf(player.global_position.x - _lantern_lane) < .675:
				player.call("take_hit",1)
			_warning.hide()
			cue.emit("看三扇窗的下沿　哪块木板被踩翘了？")

func _open_knot() -> void:
	_show_windows(false)
	_warning.hide()
	_master.show()
	_master_body.enable_target(false)
	_set_pose(Pose.BOW)
	_set_knot(true)
	_open_beat = -100
	_knot_beats = 4
	cue.emit("绳结露出来了　打那团红金绳")

func _on_struck(source: StaticBody3D, _on_time: bool, _charged: bool) -> void:
	if not _active or _finished:
		return
	if _gesture != Gesture.NONE:
		if _gesture == Gesture.BOW_OUT and source.has_meta(&"gong"):
			skip_gesture()
		else:
			return
	if source.has_meta(&"gong"):
		var i := int(source.get_meta(&"gong"))
		_ring(i)
		if phase == Phase.ENCORE:
			_end_performance()
		elif _crescendo != Crescendo.IDLE:
			cue.emit("满台还声　跟着青色脚印走")
		elif _knot_beats == 0 and phase != Phase.WINDOWS:
			# Allow a musically early fourth beat inside the rhythm clock's timing window
			var early: bool = _beat_index+1 == _open_beat and is_instance_valid(player.get("beat_clock")) and int(player.beat_clock.beat_slot()) == _open_beat
			if i == _aim_gong and (_beat_index == _open_beat or early):
				_open_knot()
			else:
				cue.emit("听到第四拍　敲白袖指的锣")
	elif source == _rope_body and _knot_beats > 0:
		stitches -= 1
		match stitches:
			6: _begin_gesture(Gesture.BEHIND_SCREEN)
			3: _begin_gesture(Gesture.SHED_ROBE)
			0: _begin_gesture(Gesture.BOW_OUT)
			_:
				_report_vitality()
				cue.emit("绳结松了一股　还露着")
	elif source == _lantern_body and phase == Phase.WINDOWS:
		_lantern_out = true
		_set_lamp(false)
		_warning.hide()
		cue.emit("灯灭了　找那块翘起来的木板")
	elif source.has_meta(&"window") and phase == Phase.WINDOWS:
		if int(source.get_meta(&"window")) == _real_window:
			_open_knot()
		else:
			cue.emit("打中的是影子　再看一眼脚底")
	elif source == _master_body:
		cue.emit("戏袍挡住了石子　看他的白袖")

func _process(delta: float) -> void:
	if not _active or not _started:
		return
	if _gesture != Gesture.NONE:
		_gesture_step(delta)
		return
	_poses_clock = fmod(_poses_clock+delta,120)
	for gong in _gong_pictures:
		gong.rotation.z = move_toward(gong.rotation.z, 0.0, delta*.7)
	_rope.scale = Vector3.ONE * (1+.05*sin(_poses_clock*7))
	if phase == Phase.ENCORE:
		_family_marker.position.y = 1.85+.03*sin(_poses_clock*3)
		if not _family_seen and _near_family(player.global_position):
			_meet_family()
		if _family_seen and _family_linger > 0:
			_family_linger -= delta
			if _family_linger <= 0:
				_family_bubble.text = "来，爹牵着你"

func _near_family(at: Vector3) -> bool:
	return Vector2(at.x-FAMILY_SPOT.x,at.z-FAMILY_SPOT.z).length() < 2.15

func _meet_family() -> void:
	if _family_seen:
		return
	_family_seen = true
	_family_linger = 2.5
	_family_marker.hide()
	_family_bubble.text = "爹！"
	_family_bubble.show()
	reunited.emit()
	cue.emit("小姑娘抓住了爹的袖口")

func interact(at: Vector3) -> bool:
	if not _active or _finished or phase != Phase.ENCORE:
		return false
	if not _family_seen and _near_family(at):
		_meet_family()
		return true
	for i in _gongs.size():
		var gong := _gongs[i].position
		if Vector2(at.x-gong.x,at.z-gong.z).length() < 2.05:
			_ring(i)
			_end_performance()
			return true
	return false

func _end_performance() -> void:
	if _finished:
		return
	_finished = true
	set_physics_process(false)
	set_process(false)
	final_gong.emit()

func _floor_art(tex: Texture2D) -> Sprite3D:
	var pic := _sprite(self, tex, Vector3.ZERO, 1.0)
	pic.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	pic.rotation.x = -PI/2
	pic.hide()
	return pic

func _build_crescendo_art() -> void:
	for i in 3:
		var rim := _sprite(self, RIPPLE, _gongs[i].position + Vector3(0,0,.10), .032)
		rim.hide()
		_rims.append(rim)
		var x: float = (LANE_EDGES[i] + LANE_EDGES[i+1])*.5
		var width: float = LANE_EDGES[i+1]-LANE_EDGES[i]
		var front := _floor_art(WAVE)
		front.position = Vector3(x,.13,WAVE_FROM)
		front.scale = Vector3(width/WAVE.get_width(),1.6/WAVE.get_height(),1)
		_wave_fronts.append(front)
		var crest := _sprite(self, CREST, Vector3(x,.59,WAVE_FROM), 1.0, 4)
		crest.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		crest.scale = Vector3(width/96,1.23/36,1)
		crest.hide()
		_crests.append(crest)
		var warning := _floor_art(WAVE_TELEGRAPH)
		warning.position = Vector3(x,.04,WAVE_CENTER)
		warning.scale = Vector3(width/WAVE_TELEGRAPH.get_width(),WAVE_LENGTH/WAVE_TELEGRAPH.get_height(),1)
		_wave_signals.append(warning)
	_silks = _sprite(self, CAST_SILKS, Vector3(0,2.17,-5.12), .034, 4)
	_silks.hide()
	_safe_beacon = _sprite(self, SAFE_MARKER, Vector3(0,.96,-1.0), .036)
	_safe_beacon.hide()
	_safe_strip = _floor_art(FOOTING)
	_safe_strip.position = Vector3(0,.065,WAVE_CENTER)
	_safe_strip.scale = Vector3(3.42/FOOTING.get_width(),WAVE_LENGTH/FOOTING.get_height(),1)

func _beat_duration() -> float:
	if is_instance_valid(player.get("beat_clock")):
		return float(player.beat_clock.period())
	return .6

func _begin_crescendo() -> void:
	_has_cast = true
	_timber_cycles = 0
	_crescendo_wave = 0
	_warning.hide()
	_open_beat = -100
	_start_windup()

func _start_windup() -> void:
	_crescendo = Crescendo.WINDUP
	_crescendo_time = 0
	_safe_lane = _crescendo_wave if _seed%2 == 0 else 2-_crescendo_wave
	var lane_min: float = LANE_EDGES[_safe_lane]
	var lane_max: float = LANE_EDGES[_safe_lane+1]
	var nearest_safe := clampf(player.global_position.x,lane_min+0.45,lane_max-0.45)
	_windup_needed = maxf(3.0*_beat_duration(),absf(nearest_safe-player.global_position.x)/3.8+0.45)
	_safe_strip.position.x = (lane_min+lane_max)*0.5
	_safe_strip.scale.x = (lane_max-lane_min)/FOOTING.get_width()
	_safe_strip.show()
	_safe_beacon.position.x = 3.10*(_safe_lane-1)
	_safe_beacon.show()
	_silks.show()
	for i in 3:
		_wave_signals[i].visible = i != _safe_lane
		_wave_fronts[i].hide()
		_crests[i].hide()
		_rims[i].visible = i == _safe_lane
		_rims[i].scale = Vector3.ONE * .75
	_set_pose([Pose.LEFT,Pose.MIDDLE,Pose.RIGHT][_safe_lane])
	_ring(_safe_lane)
	cue.emit("满台还声　往%s道青脚印走" % LANE_NAMES[_safe_lane])

func _start_wave() -> void:
	_crescendo = Crescendo.WAVE
	_crescendo_time = 0
	_wave_z = WAVE_FROM
	_wave_touched = false
	for i in 3:
		_wave_fronts[i].position.z = _wave_z
		_wave_fronts[i].visible = i != _safe_lane
		_crests[i].position.z = _wave_z
		_crests[i].visible = i != _safe_lane
		_rims[i].hide()
	_set_pose(Pose.UP)
	_ring(_safe_lane)
	_gong_sound.pitch_scale *= .78
	cue.emit("第%s声　留在%s道" % [["一","二","三"][_crescendo_wave], LANE_NAMES[_safe_lane]])

func _physics_process(delta: float) -> void:
	if not _active or _crescendo == Crescendo.IDLE or not is_instance_valid(player):
		return
	_crescendo_time += delta
	_silks.frame = floori(_crescendo_time*8)%4
	var beat := _beat_duration()
	match _crescendo:
		Crescendo.WINDUP:
			_rims[_safe_lane].scale = Vector3.ONE * (1.05 + .22 * sin(TAU * _crescendo_time/beat))
			if _crescendo_time >= _windup_needed:
				_start_wave()
		Crescendo.WAVE:
			var old_z := _wave_z
			_wave_z = lerpf(WAVE_FROM,WAVE_TO,minf(1, _crescendo_time/(3.4*beat)))
			for front in _wave_fronts:
				front.position.z = _wave_z
			for crest in _crests:
				crest.position.z = _wave_z
				crest.frame = _silks.frame
			var here := player.global_position
			var lane := 0 if here.x < LANE_EDGES[1] else (2 if here.x > LANE_EDGES[2] else 1)
			if not _wave_touched and lane != _safe_lane and here.z >= old_z-.45 and here.z <= _wave_z+.45:
				_wave_touched = true
				player.call("take_hit",1)
			if _wave_z >= WAVE_TO-0.01:
				_crescendo_wave += 1
				if _crescendo_wave < 3:
					_start_windup()
				else:
					for front in _wave_fronts:
						front.hide()
					for crest in _crests:
						crest.hide()
					_silks.hide()
					for warning in _wave_signals:
						warning.hide()
					_safe_strip.hide()
					_safe_beacon.hide()
					_set_pose(Pose.BOW)
					_crescendo = Crescendo.RECOVER
					_crescendo_time = 0
					cue.emit("三声都过了　趁他收袖装石子")
		Crescendo.RECOVER:
			if _crescendo_time >= 2*beat:
				_crescendo = Crescendo.IDLE
				_count = 0
				_set_pose(Pose.LEFT)
				_warn_lane(-1)
				cue.emit("班主又要左扫　准备看袖尖")
