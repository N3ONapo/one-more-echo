extends Node3D
## Two flag bearers play the waves. The river creature and its tide pearl are
## the only shot targets. A counterstroke can be stopped before the water lands.
signal cue(text: String, icon: StringName)
signal progress(title: String, remaining: int, total: int)
signal retired

enum Moment { ENTER, CALL, SCALE, TURN, ANSWER, CREST_BROKEN, LEAVE }
const Arena := preload("res://scenes/opera/bridge_water_stage.gd")
const Target := preload("res://scenes/campaign/road_target.gd")
const FlagCall := preload("res://scenes/opera/water_flag_call.gd")
const Carp := preload("res://art/opera/white_snake/tide_carp.png")
const Marks := preload("res://art/opera/elites/weak_points.png")
const Pearl := preload("res://art/opera/white_snake/wave_open.png")
const Foam := preload("res://art/opera/white_snake/wave_closed.png")
const Ripples := preload("res://art/opera/white_snake/floor_ripples.png")
const Face := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Swish := preload("res://audio/sfx/throw_swish.wav")
const Chime := preload("res://audio/sfx/bright_chime.wav")
const NAME := "断桥雾蛟"
const BANK_X := 5.4
const DOCK_Z := 7.0
# Local z measured from the creature toward the spectators. Each main wave
# reaches the opposite boundary of its lane and leaves a walkable refuge.
const FORWARD := Vector2(1.1,14.8)
const RETURNING := Vector2(5.3,18.7)
const TOTAL := 3

var hero: CharacterBody3D
var targets: Array[StaticBody3D] = []
var next_target := 0
var exposed := false
var defeated := false
var remaining := TOTAL
var phase := 1
var moment := Moment.ENTER
var wave_side := 0 # 0 = west/left, 1 = east/right when facing the river.
var active := true
var warning_beats := 3
var answer_beats := 4
var scale_beats := 5
var beats := 0
var turn := 0
var age := 0.0
var body: Sprite3D
var flags := FlagCall.new()
var scale_mark: Sprite3D
var pearl_mark: Sprite3D
var stripe: Sprite3D
var foamy_crest: Sprite3D
var plate := Label3D.new()
var voice := AudioStreamPlayer3D.new()

func start(player: CharacterBody3D, where: Vector3, difficulty: int, seed_value: int) -> void:
	hero = player
	position = where
	var tier := clampi(difficulty, 0, 2)
	warning_beats = [4, 3, 2][tier]
	answer_beats = [5, 4, 3][tier]
	scale_beats = [7, 6, 5][tier]
	wave_side = posmod(seed_value, 2)
	body = _picture(self, Carp, 0.079, Vector3(0, 1.45, 0))
	body.hframes = 5
	add_child(flags)
	# A bank at either end of the same stage, with the dock between them.
	flags.operators[0].position.x = -Arena.FLAG_X
	flags.operators[1].position.x = Arena.FLAG_X
	flags.position.z = 0.8
	flags.show()
	for i in 2:
		var target := Target.new()
		target.position = Vector3(0, 1.47, 0.59)
		add_child(target)
		target.fit(Vector3(1.35, 1.38, 0.55) if i == 0 else Vector3(1.27, 1.25, 0.60))
		target.struck.connect(_hit.bind(i))
		targets.append(target)
	scale_mark = _picture(targets[0], Marks, 0.040, Vector3.ZERO)
	scale_mark.hframes = 3
	scale_mark.frame = 1
	pearl_mark = _picture(targets[1], Pearl, 0.030, Vector3.ZERO)
	pearl_mark.hide()
	stripe = _picture(self, Ripples, 1.0, Vector3(0, 0.053, DOCK_Z))
	stripe.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	stripe.scale = Vector3(BANK_X * 2.0 / Ripples.get_width(), 1.0, 1.0)
	stripe.rotation.x = -PI/2
	stripe.hide()
	foamy_crest = _picture(self, Foam, 0.044, Vector3.ZERO)
	foamy_crest.hide()
	plate.text = NAME
	plate.font = Face
	plate.font_size = 16
	plate.pixel_size = 0.022
	plate.outline_size = 3
	plate.modulate = Color("#ffebb3")
	plate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	plate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plate.position.y = 3.57
	add_child(plate)
	voice.unit_size = 7.0
	voice.max_distance = 20.0
	voice.volume_db = -7.0
	add_child(voice)
	_display_targets()
	progress.emit("雾蛟 · 单岸起浪", remaining, TOTAL)
	cue.emit("双岸水台 · 看旗避浪，浪过打金鳞", &"wave")

func _picture(holder: Node3D, art: Texture2D, size_px: float, at: Vector3) -> Sprite3D:
	var image := Sprite3D.new()
	image.texture = art
	image.pixel_size = size_px
	image.position = at
	image.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	image.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	image.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(image)
	return image

func set_active(value: bool) -> void:
	active = value and not defeated
	set_process(active)
	voice.stream_paused = not active
	_display_targets()

func _display_targets() -> void:
	if targets.size() != 2: return
	for i in targets.size():
		targets[i].collision_layer = 4 if active and moment not in [Moment.ENTER, Moment.LEAVE] and (i == 0 or pearl_mark.visible) else 0
	scale_mark.visible = exposed and next_target == 0

func _move_to(next: Moment) -> void:
	moment = next
	beats = 0
	age = 0.0
	exposed = next in [Moment.SCALE, Moment.ANSWER, Moment.CREST_BROKEN]
	next_target = int(next == Moment.ANSWER)
	pearl_mark.visible = next == Moment.ANSWER
	stripe.visible = next in [Moment.CALL, Moment.ANSWER]
	foamy_crest.hide()
	for flag in flags.operators: flag.frame = 0
	_display_targets()

func _note(sample: AudioStream, x: float, pitch: float) -> void:
	voice.position = Vector3(x, 1.3, 0.55)
	voice.stream = sample
	voice.pitch_scale = pitch
	voice.play()

func _call(counter: bool = false) -> void:
	turn += 1
	if counter or turn > 1: wave_side = 1 - wave_side
	_move_to(Moment.ANSWER if counter else Moment.CALL)
	var x := -BANK_X if wave_side == 0 else BANK_X
	targets[1].position = Vector3(x * 0.49, 1.80, 0.92)
	var reach := RETURNING if counter else FORWARD
	stripe.position = Vector3(x, 0.056, (reach.x + reach.y) * 0.5)
	stripe.scale.y = (reach.y - reach.x) / Ripples.get_height()
	flags.operators[wave_side].frame = 1
	body.flip_h = wave_side == 0
	body.frame = 3 if counter else 2
	_note(Chime if counter else Swish, x, 1.18 if counter else 0.78)
	if counter:
		cue.emit("对岸回旗 · 打浪珠截回潮", &"wave")
	elif phase == 2:
		cue.emit("双岸应潮 · 先让开头浪", &"dodge")
	else:
		cue.emit("抖旗这岸要起浪 · 横移或退后", &"wave")

func _sweep() -> bool:
	var at := to_local(hero.global_position)
	var player_side := 0 if at.x < 0.0 else 1
	var reach := RETURNING if moment == Moment.ANSWER else FORWARD
	if absf(at.x) <= Arena.SIZE.x * 0.5 and at.z >= reach.x and at.z <= reach.y and player_side == wave_side:
		hero.take_hit(1)
	return active and hero.hp > 0

func _show_crest() -> void:
	var reach := RETURNING if moment == Moment.ANSWER else FORWARD
	foamy_crest.position = Vector3(stripe.position.x, 0.58, reach.x)
	foamy_crest.scale = Vector3(2.0, 0.95, 1.0)
	foamy_crest.show()

func _show_scale(interrupted: bool) -> void:
	_move_to(Moment.CREST_BROKEN if interrupted else Moment.SCALE)
	body.frame = 4
	_note(Chime, 0.0, 0.87)
	cue.emit("浪头断了！打金鳞" if interrupted else "浪过了 · 打金鳞", &"stone")

func on_beat() -> void:
	if not active or defeated or moment == Moment.LEAVE: return
	beats += 1
	match moment:
		Moment.ENTER:
			if beats >= 2: _call()
		Moment.CALL, Moment.ANSWER:
			var limit := warning_beats if moment == Moment.CALL else answer_beats
			if beats == limit - 1: _show_crest()
			if beats < limit: return
			if not _sweep(): return
			if moment == Moment.ANSWER:
				# Missed counter. The reverse wave lands and a new exchange begins.
				_move_to(Moment.TURN)
				cue.emit("回潮已落 · 等下次回旗截珠", &"wave")
			elif phase == 2: _call(true)
			else: _show_scale(false)
		Moment.SCALE:
			if beats >= scale_beats: _call()
		Moment.TURN:
			if beats >= 2: _call()

func _hit(_timed: bool, _bright: bool, i: int) -> void:
	if not active or defeated or moment == Moment.LEAVE: return
	if not exposed or i != next_target:
		cue.emit("金鳞收着 · 先打浪珠" if moment == Moment.ANSWER else "鳞还合着，先看旗", &"wave")
		return
	remaining -= 1
	if moment == Moment.ANSWER:
		progress.emit("雾蛟 · 回潮已截", remaining, TOTAL)
		_show_scale(true)
	elif phase == 1:
		phase = 2
		_move_to(Moment.TURN)
		body.frame = 3
		_note(Swish, 0.0, 0.62)
		progress.emit("雾蛟 · 双岸应潮", remaining, TOTAL)
		cue.emit("雾蛟翻身 · 看对岸接旗", &"wave")
	else:
		_move_to(Moment.LEAVE)
		body.frame = 3
		plate.hide()
		# With the scale extinguished, a low foam line hides the tail as it rolls under.
		foamy_crest.position = Vector3(0, 0.32, 0.65)
		foamy_crest.show()
		_note(Chime, 0.0, 0.64)
		progress.emit("雾蛟 · 收潮", 0, TOTAL)
		cue.emit("雾蛟收鳞 · 退入桥影", &"boat")

func repeat_hint() -> void:
	match moment:
		Moment.SCALE, Moment.CREST_BROKEN: cue.emit("金鳞已亮 · 朝蛟身投石", &"stone")
		Moment.ANSWER: cue.emit("向对岸的浪珠投石，截回潮", &"wave")
		Moment.LEAVE: pass
		_: cue.emit("看哪边抖旗，往另一边让开", &"dodge")

func _process(delta: float) -> void:
	if not active or not is_instance_valid(body): return
	age += delta
	match moment:
		Moment.ENTER:
			body.position.y = 1.45 - 1.18 * (1.0 - smoothstep(0.0, 0.76, age))
			body.frame = mini(2, int(age * 3.5))
		Moment.CALL, Moment.ANSWER:
			var flag := flags.operators[wave_side]
			flag.frame = FlagCall.POSES[floori(age * 5.5) % FlagCall.POSES.size()]
			body.position.y = 1.45 + 0.10 * sin(age * 8.0)
			if foamy_crest.visible and is_instance_valid(hero.beat_clock):
				var reach := RETURNING if moment == Moment.ANSWER else FORWARD
				foamy_crest.position.z = lerpf(reach.x, reach.y, hero.beat_clock.phase())
		Moment.TURN:
			body.frame = mini(4, 2 + int(age * 4.0))
			body.position.y = 1.45 - 0.35 * sin(minf(age, 0.8) * PI / 0.8)
		Moment.SCALE, Moment.CREST_BROKEN:
			body.position.y = 1.45 + 0.04 * sin(age * 5.0)
		Moment.LEAVE:
			var sink := smoothstep(0.0, 0.83, age)
			body.position = Vector3(0.80 * sink, 1.45 - 2.65 * sink, -0.55 * sink)
			body.frame = 2 if age < 0.32 else 0
			body.modulate = Color.WHITE.lerp(Color("#7999a6"), sink)
			body.visible = age < 0.78
			foamy_crest.scale = Vector3(1.0 + sink * 0.30, maxf(0.12, 0.72 - sink * 0.57), 1.0)
			if age >= 1.03:
				defeated = true
				set_active(false)
				hide()
				progress.emit("", 0, 0)
				retired.emit()
