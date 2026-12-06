extends Node3D
## The matchmaker tries to bind a letter that the two classmates have already chosen.
signal cue(text: String, icon: StringName)
signal progress(title: String, remaining: int, total: int)
signal retired

enum Gesture { ENTRANCE, SHOW_SEAL, FAN_SWEEP, FOLD, CAST, DUET, BOW }
const Target := preload("res://scenes/campaign/road_target.gd")
const Face := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Master := preload("res://art/opera/elites/matchmaker_master.png")
const Letters := preload("res://art/opera/elites/wedding_letters.png")
const Rustle := preload("res://audio/sfx/throw_swish.wav")
const Clack := preload("res://audio/sfx/box_close.wav")
const Chime := preload("res://audio/sfx/bright_chime.wav")
var hero: CharacterBody3D
var tier := 0
var direct_letter := false
var gesture := Gesture.ENTRANCE
var active := false
var exposed := false
var defeated := false
var flying := false
var remaining := 3
var next_target := 0
var target_order: Array[int] = []
var targets: Array[StaticBody3D] = []
var paper_target: StaticBody3D
var age := 0.0
var beats := 0
var last_hit_beat := -10000
var toss_origin := Vector3.ZERO
var toss_end := Vector3.ZERO
var toss_seconds := 1.25
var sweep_side := -1
var body := Sprite3D.new()
var nameplate := Label3D.new()
var cards: Array[Sprite3D] = []
var dots: Array[Label3D] = []
var paper := Sprite3D.new()
var seal_on_fan := Sprite3D.new()
var strips: Array[MeshInstance3D] = []
var sweep := MeshInstance3D.new()
var voice := AudioStreamPlayer.new()
var thread_material: StandardMaterial3D
var pattern: int

func start(player: CharacterBody3D, where: Vector3, grade: int, signed: bool, variant: int) -> void:
	hero = player
	tier = grade
	direct_letter = signed
	position = where
	next_target = 2 if signed else 0
	target_order.assign([2,1] if signed else [0,2])
	if variant%2==1:
		target_order.assign([1,0] if signed else [2,1])
	pattern = 4 if signed else 2
	toss_seconds = 1.30-0.10*tier
	_paint(body,Master,6,0.041,Vector3(0,1.54,0))
	_label(nameplate,"合帖纸媒",Vector3(0,3.65,0),0.017,Color("#ffe4ae"))
	_paint(seal_on_fan,Letters,6,0.024,Vector3(-0.54,1.72,0.28))
	seal_on_fan.hide()
	for i in 3:
		var t := Target.new()
		add_child(t)
		t.position = Vector3((i-1)*1.33,1.60 if i!=1 else 1.24,0.42 if i!=1 else 0.49)
		t.fit(Vector3(0.88,1.03,0.45))
		t.struck.connect(_strike.bind(i))
		targets.append(t)
		var card := Sprite3D.new()
		_paint(card,Letters,6,0.034,Vector3.ZERO,t)
		cards.append(card)
		var order_mark := Label3D.new()
		_label(order_mark,"",Vector3(0,-0.67,0.04),0.016,Color("#ffeab2"),t)
		dots.append(order_mark)
		t.hide()
		t.collision_layer = 0
	thread_material = _color_material(Color("#ab525d"))
	for sign in [-1,1]:
		var cord := MeshInstance3D.new()
		cord.mesh = BoxMesh.new()
		cord.mesh.material = thread_material
		add_child(cord)
		cord.position = Vector3(sign*0.86,1.78,0.22)
		cord.scale = Vector3(0.97,0.055,0.04)
		cord.rotation.z = -sign*0.26
		strips.append(cord)
	var lane := BoxMesh.new()
	lane.size = Vector3(6.45,0.025,12.6)
	lane.material = _color_material(Color(0.91,0.39,0.39,0.47))
	sweep.mesh = lane
	add_child(sweep)
	sweep.hide()
	paper_target = Target.new()
	add_child(paper_target)
	paper_target.fit(Vector3(1.12,1.00,0.57))
	paper_target.struck.connect(_cut_paper)
	_paint(paper,Letters,6,0.047,Vector3.ZERO,paper_target)
	paper.frame = 5
	paper_target.hide()
	paper_target.collision_layer = 0
	add_child(voice)
	voice.volume_db = -13
	set_active(true)
	_report("辨印")
	cue.emit("纸媒扣住戏签，红印是真，灰印是假",&"letter")
	_sound(Clack,0.82)

func _paint(pic: Sprite3D, tex: Texture2D, frames: int, pitch: float, at: Vector3, holder: Node3D = self) -> void:
	pic.texture=tex
	pic.hframes=frames
	pic.pixel_size=pitch
	pic.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	pic.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	pic.position=at
	holder.add_child(pic)

func _label(label: Label3D, words: String, at: Vector3, pitch: float, tint: Color, holder: Node3D=self) -> void:
	label.font=Face
	label.font_size=16
	label.text=words
	label.pixel_size=pitch
	label.modulate=tint
	label.outline_size=3
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position=at
	holder.add_child(label)

func _color_material(tint: Color) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=tint
	if tint.a<1: mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _sound(stream: AudioStream, pitch: float) -> void:
	voice.stream=stream
	voice.pitch_scale=pitch
	voice.play()

func _report(part: String) -> void:
	progress.emit("合帖纸媒·"+part,remaining,3)

func set_active(value: bool) -> void:
	active=value and not defeated
	set_process(active)
	if voice.is_inside_tree(): voice.stream_paused=not active

func _change(which: Gesture) -> void:
	gesture=which
	age=0.0
	beats=0
	exposed=which in [Gesture.SHOW_SEAL,Gesture.DUET]
	for t in targets:
		t.collision_layer=4 if exposed and t.visible else 0
	sweep.visible=which==Gesture.FAN_SWEEP

func _show_seal() -> void:
	for i in 3:
		targets[i].visible = i!=1
		cards[i].frame=0 if i==next_target else 1
		dots[i].text=""
	_change(Gesture.SHOW_SEAL)
	body.frame=1 if next_target==0 else 2
	cue.emit("看两张婚帖　·　打朱红双结印",&"letter")
	_sound(Clack,1.16)

func _sweep() -> void:
	sweep_side = -1 if next_target==0 else 1
	sweep.position = Vector3(sweep_side*3.15,0.055,4.2)
	_change(Gesture.FAN_SWEEP)
	body.frame=1 if sweep_side<0 else 2
	for c in cards: c.frame=5
	cue.emit("媒扇扫%s半亭　·　让开红绸" % ("左" if sweep_side<0 else "右"),&"dodge")
	_sound(Rustle,0.90)

func _fold() -> void:
	_change(Gesture.FOLD)
	body.frame=0
	for t in targets: t.hide()
	for cord in strips: cord.hide()
	seal_on_fan.frame=pattern
	seal_on_fan.show()
	_report("抛帖")
	cue.emit("她换了%s印　·　看飞帖，侧让或打落" % _motif(),&"dodge")
	_sound(Chime,0.80)

func _motif() -> String:
	return "杏花" if direct_letter else "青竹"

func _throw() -> void:
	_change(Gesture.CAST)
	body.frame=3
	paper_target.show()
	paper_target.collision_layer=4
	toss_origin=Vector3(-0.62,2.32,0.32)
	toss_end=to_local(hero.global_position)+Vector3.UP*1.12
	toss_seconds=clampf(toss_origin.distance_to(toss_end)/(5.8+tier*0.55),1.05,2.1)
	paper_target.position=toss_origin
	flying=true
	cue.emit("红帖飞来　·　侧让、躲绣屏或打落",&"dodge")
	_sound(Rustle,1.12)

func _cut_paper(_timed: bool, _bright: bool) -> void:
	if active and flying: _finish_throw(true)

func _finish_throw(evaded: bool) -> void:
	flying=false
	paper_target.collision_layer=0
	paper_target.hide()
	if evaded:
		_duet()
	else:
		hero.take_hit(1)
		if hero.hp<=0 or not active: return
		_fold()
		cue.emit("红帖撞上了，侧让或打落下一张",&"dodge")

func _duet() -> void:
	next_target = target_order[2-remaining]
	for i in 3:
		var note := target_order.find(i)
		var correct := note>=0
		targets[i].visible = not (remaining==1 and i==target_order[0])
		cards[i].frame = pattern if correct else (2 if direct_letter else 4)
		dots[i].text = (["一印","二印"][note] if correct else "虚帖")
	_change(Gesture.DUET)
	body.frame=4
	_report("对句" if remaining==2 else "追板")
	_open_hint()
	_sound(Clack,1.17 if remaining==2 else 1.37)

func _open_hint() -> void:
	var which := "一" if remaining==2 else "二"
	cue.emit("找%s印「%s」　·　跟拍应句，亮石也可" % [_motif(),which],&"lantern")

func repeat_hint() -> void:
	match gesture:
		Gesture.ENTRANCE, Gesture.SHOW_SEAL: cue.emit("辨朱红双结印，灰印是虚招",&"letter")
		Gesture.FAN_SWEEP: cue.emit("侧让红绸，等纸媒重新翻帖",&"dodge")
		Gesture.FOLD,Gesture.CAST: cue.emit("飞帖追起手的位置，可以打落",&"dodge")
		Gesture.DUET: _open_hint()

func _strike(timed: bool, bright: bool, i: int) -> void:
	if not active or not exposed: return
	if i!=next_target:
		if gesture==Gesture.SHOW_SEAL: _sweep()
		else: cue.emit("别跟错帖，找%s的第%s印" % [_motif(),"一" if remaining==2 else "二"],&"letter")
		return
	if gesture==Gesture.SHOW_SEAL:
		remaining=2
		_fold()
		return
	var slot: int=hero.beat_clock.beat_slot()
	if slot==last_hit_beat or not (timed or bright):
		_open_hint()
		return
	last_hit_beat=slot
	remaining-=1
	if remaining:
		_duet()
	else:
		_change(Gesture.BOW)
		for t in targets: t.hide()
		body.frame=5
		seal_on_fan.frame=5
		_report("收袖")
		cue.emit("两印合帖，纸媒松了红线",&"letter")
		_sound(Chime,1.25)

func on_beat() -> void:
	if not active: return
	beats+=1
	match gesture:
		Gesture.ENTRANCE:
			if beats>=2: _show_seal()
		Gesture.SHOW_SEAL:
			if beats>=5: _sweep()
		Gesture.FAN_SWEEP:
			if beats>=2:
				var local:=to_local(hero.global_position)
				if absf(local.x-sweep.position.x)<3.22 and absf(local.z-sweep.position.z)<6.3:
					hero.take_hit(1)
				if active and hero.hp>0: _show_seal()
		Gesture.FOLD:
			if beats>=3: _throw()
		Gesture.DUET:
			var limit := (5 if remaining==1 else 7) + int(tier==0)
			if beats>=limit:
				for t in targets: t.hide()
				_throw()

func _process(delta: float) -> void:
	age+=delta
	match gesture:
		Gesture.ENTRANCE: body.position.x=lerpf(-1.45,0.0,smoothstep(0,0.68,age))
		Gesture.SHOW_SEAL:
			body.position.x=0
			for i in [0,2]: cards[i].rotation.z=(1 if i==0 else -1)*0.10*sin(age*4)
		Gesture.FAN_SWEEP:
			body.position.x=sweep_side*0.26*sin(minf(age*4,PI))
			sweep.scale.x=0.92+0.08*absf(sin(age*9))
		Gesture.FOLD: body.position.x=0
		Gesture.CAST:
			if flying:
				var t:=minf(age/toss_seconds,1)
				var previous := paper_target.global_position
				paper_target.position=toss_origin.lerp(toss_end,t)+Vector3.UP*(sin(PI*t)*0.38)
				paper.rotation.z=sin(PI*t)*0.46
				var path := PhysicsRayQueryParameters3D.create(previous,paper_target.global_position,1,[hero.get_rid()])
				var stop := get_world_3d().direct_space_state.intersect_ray(path)
				if not stop.is_empty() and stop.collider.is_in_group(&"wedding_paper_screen"):
					_finish_throw(true)
					cue.emit("绣屏挡帖　·　跟%s一印应拍" % _motif(),&"lantern")
					return
				if t>=1:
					var chest:=hero.global_position+Vector3.UP*1.12
					_finish_throw(chest.distance_to(paper_target.global_position)>0.8)
		Gesture.DUET:
			seal_on_fan.rotation.z=sin(age*4)*0.08
		Gesture.BOW:
			seal_on_fan.position=Vector3(-0.54,1.72,0.28).lerp(Vector3(0.05,1.42,0.42),smoothstep(0,0.42,age))
			body.rotation.z=-0.06*sin(minf(age*4.0,PI))
			if age>=0.85:
				defeated=true
				set_active(false)
				hide()
				progress.emit("",0,0)
				retired.emit()
