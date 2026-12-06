extends Node3D
## A house lamp opens a separate floating drill ground. Its port and starboard flag stands change the return route.
signal cue(text: String, icon: StringName)
signal progress(title: String, remaining: int, total: int)
signal retired

enum Moment { ENTER, HOLD, WARNING, PASS, OPEN, LEAVE }
const Target := preload("res://scenes/campaign/road_target.gd")
const Rider := preload("res://art/opera/mulan/paper_rider.png")
const Marks := preload("res://art/opera/elites/weak_points.png")
const Face := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Hoof := preload("res://audio/sfx/stone_hit.wav")
const Cloth := preload("res://audio/sfx/throw_swish.wav")
const Bell := preload("res://audio/sfx/bright_chime.wav")
const TITLE := "渡口铁骑"
const DECK := Rect2(61.0,10.5,25.0,21.0)
const TOTAL := 3
const CHARGE_SECONDS := 0.89

var targets: Array[StaticBody3D] = []
var next_target := 0
var exposed := false
var defeated := false
var remaining := TOTAL
var lit := false
var active := false
var ring_at := Vector3(73,0.02,19.5)
var flank_at: Vector3
var entered := false
var moment := Moment.ENTER
var hero: CharacterBody3D
var tier := 0
var beats := 0
var age := 0.0
var lane_at := 0.0
var stamp_from: Vector3
var stamp_to: Vector3
var touched := false
var landed_hit := false
var mounted := Node3D.new()
var figure := Sprite3D.new()
var nameplate := Label3D.new()
var track := Node3D.new()
var voice := AudioStreamPlayer3D.new()
var marks: Array[Sprite3D] = []
var dropped_standard: Sprite3D
var standard_height := 0.0

func start(player: CharacterBody3D, where: Vector3, grade: int, escort: bool) -> void:
	hero = player
	tier = clampi(grade,0,2)
	global_position = where
	flank_at = Vector3(65.2 if escort else 82.6,0.02,20.0)
	add_child(mounted)
	figure.texture = Rider
	figure.hframes = 5
	figure.pixel_size = 0.088
	figure.position.y = 1.52
	_style(figure)
	mounted.add_child(figure)
	nameplate.font = Face
	nameplate.font_size = 16
	nameplate.pixel_size = 0.018
	nameplate.outline_size = 3
	nameplate.modulate = Color("#ffe3a0")
	nameplate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	nameplate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	nameplate.position.y = 3.48
	nameplate.text = TITLE
	mounted.add_child(nameplate)
	for i in TOTAL:
		var weak := Target.new()
		weak.name = ["LeadBanner","ReinKnot","RearStandard"][i]
		mounted.add_child(weak)
		weak.position = Vector3(0.42 if i != 1 else -0.38,2.54 if i != 1 else 1.68,-0.45)
		weak.fit(Vector3(0.97,1.13,0.52))
		weak.struck.connect(_strike.bind(i))
		targets.append(weak)
		var mark := Sprite3D.new()
		mark.texture = Marks
		mark.hframes = 3
		mark.frame = 0 if i==1 else 2
		mark.pixel_size = 0.043
		_style(mark)
		weak.add_child(mark)
		marks.append(mark)
	_make_hoof_track()
	voice.unit_size = 10
	voice.max_distance = 32
	add_child(voice)
	mounted.position.x = 3
	set_active(true)
	progress.emit(TITLE,remaining,TOTAL)
	cue.emit("渡口铁骑拦桥　·　到东船认家灯", &"lantern")

func _style(pic: Sprite3D) -> void:
	pic.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pic.shaded = false

func _wood_piece(dimensions: Vector3, color: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = color
	if color.a < 1:
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = ink
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	track.add_child(piece)

func _make_hoof_track() -> void:
	add_child(track)
	_wood_piece(Vector3(1.72,0.015,8.5), Color(0.62,0.18,0.12,0.45), Vector3.ZERO)
	for i in 7:
		for side: float in [-1,1]:
			_wood_piece(Vector3(0.14,0.021,0.25), Color("#ffce78"), Vector3(side*0.24,0.018,(i-3)*1.12+side*0.13))
	track.hide()

func _sound(sample: AudioStream, pitch: float, db: float) -> void:
	voice.stream = sample
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.play()

func set_active(value: bool) -> void:
	active = value and not defeated
	set_physics_process(active)
	voice.stream_paused = not active
	_sync_target()

func _near_deck() -> bool:
	return DECK.has_point(Vector2(hero.global_position.x,hero.global_position.z))

func _sync_target() -> void:
	exposed = active and lit and entered and _near_deck() and (moment==Moment.OPEN or (moment==Moment.WARNING and next_target==1))
	if next_target==2:
		exposed = exposed and _near_deck() and absf(hero.global_position.x-flank_at.x)<1.55
	for i in targets.size():
		var visible_mark := lit and entered and i==next_target and moment not in [Moment.ENTER,Moment.PASS,Moment.LEAVE]
		targets[i].visible = visible_mark
		targets[i].collision_layer = 4 if active and visible_mark else 0
		marks[i].modulate = Color("#fff2a5") if exposed else Color("#887785")

func light_standard() -> void:
	if not active or lit or defeated: return
	lit = true
	_sync_target()

func repeat_hint() -> void:
	if not lit:
		cue.emit("辨认家船灯　·　借灯光照出领旗", &"lantern")
	elif next_target==0:
		cue.emit("领旗露了　·　打马背上的金旗", &"stone")
	elif next_target==1:
		cue.emit("趁马抬头打红缰　·　冲前踩拍，冲空后补石", &"knot")
	else:
		var side := "青旗舷" if flank_at.x<73 else "朱旗舷"
		cue.emit("追到%s　·　让开横蹄印，扫过再打尾旗" % side, &"dodge")

func _rest_at() -> Vector3:
	return Vector3(flank_at.x if next_target==2 else global_position.x,0.0,28.70)

func _change(value: Moment) -> void:
	moment = value
	beats = 0
	age = 0.0

func _warn() -> void:
	_change(Moment.WARNING)
	var x := clampf(hero.global_position.x,61.5,85.5)
	var z := clampf(hero.global_position.z,11.05,30.95)
	if next_target==2:
		lane_at = z
		track.rotation.y = PI/2.0
		track.scale.z = 24.0/8.5
		track.global_position = Vector3(73.5,0.075,z)
		var from_left := flank_at.x<73.5
		stamp_from = Vector3(61.50 if from_left else 85.50,0,z)
		stamp_to = Vector3(85.50 if from_left else 61.50,0,z)
		cue.emit("铁骑横扫船面　·　沿船前后让开蹄印", &"dodge")
	else:
		lane_at = x
		track.rotation.y = 0
		track.scale.z = 20.0/8.5
		track.global_position = Vector3(x,0.075,21.0)
		stamp_from = Vector3(x,0,31.0)
		stamp_to = Vector3(x,0,11.0)
		cue.emit("铁骑直冲　·　横移或踩拍击红缰" if lit else "蹄印压直道　·　横移，再点家船灯", &"dodge")
	track.show()
	figure.frame = 2
	_sound(Hoof,0.72,-10)
	_sync_target()

func _window() -> void:
	_change(Moment.OPEN)
	track.hide()
	mounted.global_position = _rest_at()
	figure.frame = 3
	_sync_target()
	repeat_hint()

func on_beat() -> void:
	if not active or not entered or moment in [Moment.ENTER,Moment.LEAVE,Moment.PASS] or not _near_deck(): return
	beats += 1
	match moment:
		Moment.ENTER,Moment.HOLD:
			if beats>=2: _warn()
		Moment.WARNING:
			if beats >= 3-tier:
				_change(Moment.PASS)
				touched = false
				landed_hit = false
				mounted.global_position = stamp_from
				figure.flip_h = next_target==2 and stamp_from.x>stamp_to.x
				figure.frame = 1
				_sound(Cloth,0.75,-6)
				_sync_target()
			else:
				_sound(Hoof,0.84+0.07*beats,-9)
		Moment.OPEN:
			if (not lit or next_target!=0) and beats >= 8-tier: _warn()

func _strike(timed: bool, bright: bool, which: int) -> void:
	if not active or defeated or not _near_deck() or not exposed or which!=next_target: return
	if next_target==1 and moment==Moment.WARNING and not (timed or bright):
		cue.emit("冲势未断　·　踩拍打缰，或先横移躲冲", &"knot")
		return
	remaining -= 1
	progress.emit(TITLE,remaining,TOTAL)
	_sound(Bell,1.08 if remaining==0 else 1.36,-11)
	if remaining==0:
		_change(Moment.LEAVE)
		track.hide()
		figure.frame = 4
		dropped_standard = marks[2].duplicate()
		add_child(dropped_standard)
		dropped_standard.global_position = targets[2].global_position
		standard_height = dropped_standard.position.y
		cue.emit("尾旗落船板　·　铁骑让开归桥", &"boat")
	else:
		next_target += 1
		_change(Moment.HOLD)
		track.hide()
		mounted.global_position = _rest_at()
		nameplate.text = TITLE+" · "+("红缰" if next_target==1 else "尾旗")
		figure.frame = 2 if next_target==1 else 4
		if next_target==1:
			cue.emit("领旗落　·　看纵向蹄印，截它红缰", &"knot")
		else: repeat_hint()
	_sync_target()

func _physics_process(delta: float) -> void:
	if not entered:
		var distance := Vector2(hero.global_position.x-ring_at.x,hero.global_position.z-ring_at.z).length()
		if not lit or not _near_deck() or distance>5.5: return
		entered = true
		_change(Moment.ENTER)
		cue.emit("水军浮营　·　铁骑亮出领旗", &"stone")
		_sound(Hoof,0.70,-7)
	age += delta
	match moment:
		Moment.ENTER:
			mounted.position.x = 3.0*(1.0-smoothstep(0,0.58,age))
			figure.frame = int(age*7.0)%2
			if age>=0.62: _window()
		Moment.PASS:
			var before := mounted.global_position
			mounted.global_position = stamp_from.lerp(stamp_to,clampf(age/CHARGE_SECONDS,0,1))
			figure.frame = int(age*13.0)%2
			var p := hero.global_position
			var near := Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z), Vector2(before.x,before.z), Vector2(mounted.global_position.x,mounted.global_position.z))
			if not touched and _near_deck() and absf(p.y)<1.2 and near.distance_to(Vector2(p.x,p.z))<0.86:
				touched = true
				var before_hp := int(hero.hp)
				hero.take_hit(1)
				landed_hit = hero.hp < before_hp
			if active and age>=CHARGE_SECONDS:
				if next_target==1 and landed_hit:
					_change(Moment.HOLD)
					track.hide()
					mounted.global_position = _rest_at()
					cue.emit("红缰还绷着　·　下回横移，让它冲空", &"dodge")
					_sync_target()
				else: _window()
		Moment.WARNING:
			figure.position.y = 1.52+0.04*sin(age*8.0)
		Moment.OPEN:
			if next_target==2: _sync_target()
		Moment.LEAVE:
			mounted.position.x += delta*(8.0 if flank_at.x>73 else -8.0)
			dropped_standard.position.y = lerpf(standard_height,0.22,smoothstep(0,0.53,age))
			dropped_standard.rotation.z = 0.72*smoothstep(0,0.53,age)
			if age>=0.65:
				defeated = true
				set_active(false)
				dropped_standard.reparent(get_parent())
				hide()
				progress.emit("",0,0)
				retired.emit()
