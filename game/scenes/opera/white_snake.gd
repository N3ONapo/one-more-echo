extends Node3D
const CastName := preload("res://scenes/teahouse/cast_name.gd")
## The travelling player carries Xu Xian's stage umbrella between the lake,
## Jinshan's water flags, and the reunion on Broken Bridge.

const Elite := preload("res://scenes/opera/white_bridge_boss.gd")
const BridgeStage := preload("res://scenes/opera/bridge_water_stage.gd")
const BOSS_ENTRY := BridgeStage.ENTRY
const BOSS_BOARD := BridgeStage.BOARD
var elite: Elite
var boss_stage: BridgeStage
signal cue(text: String)
signal vitality_changed(title: String, current: int, total: int)
signal story(speaker: StringName, intent: String, line: String)
signal cleared

enum Scene { QUAY, SHELTER, FORK, PASSAGE, WATER, SLUICE, FOG_FORK, FOG_RUN, BRIDGE, FERRY, DONE }
const ART := "res://art/opera/white_snake/"
const BANK := "res://art/river_pavilion/"
const TEA := "res://art/teahouse/world/"
const SET := "res://art/campaign/sets/"
const SURFACE := preload("res://art/teahouse/world/pixel_surface.gdshader")
const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const TARGET := preload("res://scenes/campaign/road_target.gd")
const SHADOW := preload("res://scenes/opera/water_shadow.gd")
const FOG := preload("res://scenes/opera/white_fog.gd")
const SLUICE := preload("res://scenes/opera/jinshan_sluice.gd")
const FLAG_CALL := preload("res://scenes/opera/water_flag_call.gd")
const XU := Vector3(2.15, 0, 1.55)
const BAI := Vector3(-2.80, 0, 0.20)
const BANK_GATE := Vector3(-3.35, 0, -2.5)
const TIDE_GATE := Vector3(3.35, 0, -2.5)
const ARENA_Z := -21.0
const RETURN := Vector3(-0.55, 0, -76.2)
const FERRY := Vector3(1.65, 0, -82.15)
const LANE := 3.24
const COUNT := ["零","一","两","三","四"]
const BEVEL := Color("#d6b783")

var difficulty := 1
var latest_icon: StringName = &"umbrella"
var player: CharacterBody3D
var fog
var sluice
var flag_call := FLAG_CALL.new()
var _report_beats := 0
var learned_flag_on_lower_stage := false
var recognized_water_flags := false
var arena_origin := Vector3(0,0,ARENA_Z)
var weather: Environment
var scene := Scene.QUAY
var active := true
var fast_tide := false
var waves_left := 0
var total_waves := 0
var turn := 0
var step := 0
var seed_value := 0
var open_eye := false
var danger: Array[int] = []
var xu: Sprite3D
var bai: Sprite3D
var qing: Sprite3D
var lake_hills: Sprite3D
var umbrella: Sprite3D
var lake: Node3D
var temple: Node3D
var reunion: Node3D
var forks: Node3D
var eye: StaticBody3D
var curl: Sprite3D
var markers: Array[Sprite3D] = []
var crests: Array[Sprite3D] = []
var chain: Node3D
var seal_gate: CollisionShape3D
var rear_gate: CollisionShape3D
var laid_decks: Array[Rect2] = []
var fork_bars: Array[MeshInstance3D] = []
var fork_gates: Array[CollisionShape3D] = []
var shadows: Array[StaticBody3D] = []
var swim_time := 0.0
var swim_lane := 0.0
var last_dry := Vector3(0,0.02,5)
var water_material: ShaderMaterial
var sky_material: PanoramaSkyMaterial
var rain: Sprite3D
var rain_time := 0.0
var crest_target_z := 0.0
var closed_texture: Texture2D
var open_texture: Texture2D
var tell_beats := 2
var eye_beats := 2

func set_difficulty(play_index: int) -> void:
	difficulty = clampi(play_index, 0, 2)

func _tell(icon: StringName, words: String) -> void:
	latest_icon = icon
	cue.emit(words)

func _count_waves(quick: bool) -> int:
	var standard := 2 if quick else 3
	return standard + int(difficulty == 2)

func map_label(marker: StringName) -> String:
	return str(_count_waves(marker == &"tide")) if marker in [&"bank", &"tide"] else ""

func _rehearsing() -> bool:
	return difficulty == 0 and waves_left == total_waves

func _show_waves() -> void:
	var title := "潮口" if fast_tide else "外堤"
	title += " · 试浪" if _rehearsing() else " · 余%d阵" % waves_left
	vitality_changed.emit(title, waves_left, total_waves)

func start(hero: CharacterBody3D, variant: int) -> void:
	player = hero
	seed_value = variant
	_build_set()
	add_child(flag_call)
	fog=FOG.new()
	add_child(fog)
	fog.setup(self,player,difficulty)
	fog.cue.connect(_tell)
	fog.finished.connect(_reunite_on_bridge)
	sluice=SLUICE.new()
	add_child(sluice)
	sluice.setup(self,player,difficulty)
	sluice.cue.connect(_tell)
	sluice.upper_reached.connect(_upper_water)
	player.in_combat = false
	_tell(&"umbrella","船边找许仙 · E 借伞")

func set_active(value: bool) -> void:
	active = value
	if is_instance_valid(fog): fog.set_active(value and scene == Scene.FOG_RUN)
	if is_instance_valid(elite): elite.set_active(value)
	if is_instance_valid(sluice): sluice.set_active(value and scene in [Scene.SLUICE,Scene.FOG_FORK])
	for shadow in shadows:
		shadow.active = value and scene == Scene.PASSAGE

func passage_exit() -> Vector3:
	return Vector3(3.35 if fast_tide else -3.35,0,-15.65)

func _at_arena(at: Vector3) -> bool:
	var point := to_local(at)
	return point.z < -14.95 and absf(point.x) < 5.1 and point.y >= -0.1

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(player):
		return
	if player.global_position.y < -1.6:
		player.global_position = to_global(last_dry)
		player.velocity = Vector3.ZERO
	if scene == Scene.PASSAGE and _at_arena(player.global_position):
		_start_tide(fast_tide)
	if scene == Scene.WATER and eye.visible:
		swim_time += delta
		var speed := 2.0 if fast_tide else 1.4
		var reach := 1.45 if fast_tide else 0.8
		eye.position = arena_origin + Vector3(swim_lane + sin(swim_time * speed) * 0.87,
			1.42 + sin(swim_time * 2.4) * 0.25, -3.8 + reach * sin(swim_time * speed * 0.85))

func get_exit_points() -> Dictionary:
	match scene:
		Scene.QUAY: return {&"xu": to_global(XU)}
		Scene.SHELTER: return {&"bai": to_global(BAI)}
		Scene.FORK: return {&"bank": to_global(BANK_GATE), &"tide": to_global(TIDE_GATE)}
		Scene.PASSAGE: return {&"jinshan": to_global(passage_exit())}
		Scene.WATER:
			if flag_call.visible:
				return {&"left_flag":flag_call.operators[0].global_position, &"right_flag":flag_call.operators[1].global_position}
			return {&"wave_eye": eye.global_position}
		Scene.SLUICE: return sluice.markers()
		Scene.FOG_FORK, Scene.FOG_RUN: return fog.markers()
		Scene.BRIDGE: return {&"bai": to_global(RETURN)}
		Scene.FERRY:
			if is_instance_valid(elite):
				return {&"ferry": to_global(BOSS_BOARD)} if elite.defeated else {&"wave_eye":elite.targets[elite.next_target].global_position}
			return {&"ferry": to_global(FERRY)}
	return {}

func _near(at: Vector3, point: Vector3) -> bool:
	var delta := to_local(at) - point
	return Vector2(delta.x, delta.z).length() <= 1.85

func interact(at: Vector3) -> void:
	if not active:
		return
	match scene:
		Scene.QUAY:
			if _near(at, XU):
				scene = Scene.SHELTER
				umbrella.hide()
				_tell(&"umbrella","走近白娘子　E 递伞")
				story.emit(&"xu", "borrow_umbrella", "你看，那位白衣娘子半边袖子都湿了\n劳你把我的油纸伞递过去，别让她淋着")
		Scene.SHELTER:
			if _near(at, BAI):
				scene = Scene.FORK
				var bank_spot := Vector3(-4.32,1.09,1.73)
				if Vector2(player.position.x-bank_spot.x,player.position.z-bank_spot.z).length()>0.80:
					bai.position = bank_spot
				umbrella.position = bai.position + Vector3(0.44,0.75,-0.09)
				umbrella.show()
				forks.show()
				_tell(&"fork","E 选路　外堤一影%s阵慢浪　潮口两影%s阵急浪" % [COUNT[_count_waves(false)], COUNT[_count_waves(true)]])
				story.emit(&"bai", "beneath_the_umbrella", "替我谢过许官人。小青，收好这把伞\n船家还在水上，咱们去金山看看浪势")
		Scene.FORK:
			if _near(at, BANK_GATE):
				_enter_passage(false)
			elif _near(at, TIDE_GATE):
				_enter_passage(true)
		Scene.PASSAGE:
			if _at_arena(at):
				_start_tide(fast_tide)
		Scene.WATER:
			if flag_call.awaiting_answer:
				_report_water_flag(at)
		Scene.SLUICE:
			sluice.activate_winch(at)
		Scene.FOG_FORK:
			var guide := _near(at,FOG.GUIDE_GATE)
			if guide or _near(at,FOG.BELL_GATE):
				scene=Scene.FOG_RUN
				sluice._retire()
				player.in_combat=true
				last_dry=(FOG.GUIDE_GATE if guide else FOG.BELL_GATE)+Vector3.UP*0.02
				fog.set_active(true)
				fog.choose(guide)
				var witness := qing if guide else xu
				witness.reparent(fog.skiff,false)
				witness.position=Vector3(0.28,1.24,-0.08)
				witness.show()
		Scene.FOG_RUN:
			fog.interact(at)
		Scene.BRIDGE:
			if _near(at, RETURN):
				scene = Scene.FERRY
				umbrella.position = RETURN + Vector3(0.50, 1.91, 0.12)
				_tell(&"boat","E 搭船去双岸水台")
				story.emit(&"bai", "broken_bridge", "官人，这伞你还认得么？\n咱们一起撑过断桥，再托人把伞带回河口")
		Scene.FERRY:
			if not is_instance_valid(elite):
				if _near(at, FERRY): _board_water_stage()
			elif not elite.defeated:
				if _near(at,BOSS_BOARD): elite.repeat_hint()
			elif _near(at, BOSS_BOARD):
				player.in_combat = false
				scene = Scene.DONE
				umbrella.hide()
				cleared.emit()

func minimap_focus_rect() -> Rect2:
	return Rect2(20.8,-111.4,22.4,23.8) if is_instance_valid(boss_stage) else Rect2()

func _board_water_stage() -> void:
	lake_hills.hide()
	boss_stage = BridgeStage.new()
	add_child(boss_stage)
	boss_stage.build(self)
	last_dry = BOSS_ENTRY
	player.global_position = to_global(BOSS_ENTRY)
	player.velocity = Vector3.ZERO
	player.set_move(Vector2.ZERO)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	elite = Elite.new()
	add_child(elite)
	elite.cue.connect(func(line: String, icon: StringName): _tell(icon,line))
	elite.progress.connect(func(title: String, left: int, total: int): vitality_changed.emit(title,left,total))
	elite.retired.connect(_ferry_arrives)
	player.in_combat = true
	elite.start(player,BridgeStage.BOSS,difficulty,seed_value)

func _ferry_arrives() -> void:
	boss_stage.open_dock()
	_tell(&"boat","身后栅门开了 · E 带伞登船")

func _enter_passage(quick: bool) -> void:
	scene = Scene.PASSAGE
	fast_tide = quick
	var lane := int(quick)
	fork_gates[lane].set_deferred("disabled",true)
	fork_bars[lane].hide()
	last_dry = (TIDE_GATE if quick else BANK_GATE) + Vector3.UP * 0.02
	rain.hide()
	player.in_combat = true
	var positions := [Vector3(3.35,0,-8.2), Vector3(3.35,0,-12.7)] if quick else [Vector3(-7.25,0,-10.4)]
	for point: Vector3 in positions:
		var shadow := SHADOW.new()
		add_child(shadow)
		shadow.setup(player,point,difficulty == 0)
		shadows.append(shadow)
	_tell(&"dodge","短栈桥直行 · 金眼扑来就闪" if quick else "沿柳堤向左绕过莲池")

func _start_tide(quick: bool) -> void:
	scene = Scene.WATER
	fast_tide = quick
	total_waves = _count_waves(quick)
	waves_left = total_waves
	tell_beats = 3 if difficulty == 0 else 2
	player.in_combat = true
	last_dry = Vector3(passage_exit().x,0.02,-17.4)
	for shadow in shadows:
		shadow.active = false
		shadow.collision_layer = 0
		shadow.hide()
	rear_gate.set_deferred("disabled",false)
	forks.hide()
	xu.hide()
	bai.hide()
	umbrella.hide()
	temple.show()
	qing.show()
	qing.position = Vector3(-4.45, 1.09, ARENA_Z-1.8)
	water_material.set_shader_parameter("pigment",Color("#8fb6c9"))
	sky_material.panorama = load(SET+"drum_twilight.png")
	sky_material.energy_multiplier = 0.81
	_show_waves()
	_stage_water_flags(false)
	var warning := "潮口有%s阵，一浪淹两道" % COUNT[total_waves] if quick else "外堤有%s阵，一浪淹一道" % COUNT[total_waves]
	if difficulty == 0:
		warning += "\n先试一阵，不伤气血。数三拍，金眼一睁就打"
	elif difficulty == 2 and quick:
		warning += "\n头阵看清浪眼，往后它只睁一拍"
	else:
		warning += "\n水纹亮两拍，趁早让开，等金眼露出来"
	story.emit(&"qing", "jinshan_water_tide", "京剧水斗里，演员把水旗舞成波涛。你看，是哪边起浪？\n"+warning)

func _stage_water_flags(upper: bool) -> void:
	var side := posmod(seed_value + int(upper), 2)
	flag_call.begin(arena_origin, side)
	eye.hide()
	eye.collision_layer = 0
	_report_beats = 0
	if upper:
		_tell(&"wave","哪边起浪？近前按 E")
	else:
		_tell(&"wave","水旗翻浪 · 找抖旗人按 E")

func _report_water_flag(at: Vector3) -> void:
	var side := flag_call.nearest_side(at)
	if side < 0:
		return
	if flag_call.report(side):
		_report_beats = 3
		if not sluice.arrived:
			learned_flag_on_lower_stage = true
		elif learned_flag_on_lower_stage:
			recognized_water_flags = true
			get_node("/root/RunState").earn_achievement(&"water_flag")
		_tell(&"wave","认出水旗！避开浪道")
	else:
		_tell(&"wave","旗还收着，再看一眼")

func _eye_at(lane_index: int) -> void:
	swim_lane = lane_index * LANE
	swim_time = 0.0
	eye.position = arena_origin+Vector3(swim_lane,1.42,-3.8)
	eye.show()
	curl.texture = closed_texture
	eye.collision_layer = 4
	open_eye = false

func _lane_of(x: float) -> int:
	return clampi(roundi((x-arena_origin.x) / LANE), -1, 1)

func _warn() -> void:
	turn += 1
	eye_beats = 3 if difficulty == 0 else 2
	if difficulty == 2 and fast_tide and waves_left < total_waves:
		eye_beats = 1
	var lane := _lane_of(to_local(player.global_position).x)
	if flag_call.visible:
		lane = flag_call.rising_lane()
	danger.clear()
	if fast_tide:
		# Always leave a safe lane reachable on foot during the two-beat tell.
		var safe := 0 if lane != 0 else (1 if posmod(seed_value + turn, 2) == 0 else -1)
		if flag_call.visible:
			safe = -lane
		for i in range(-1,2):
			if i != safe: danger.append(i)
	else:
		danger.append(lane)
	_eye_at(posmod(seed_value + turn, 3) - 1)
	for i in 3:
		markers[i].visible = danger.has(i-1)
		crests[i].visible = false
	var call := "试浪不伤气血" if _rehearsing() else "水纹亮了"
	_tell(&"dodge","%s　挪开，数%s拍" % [call, COUNT[tell_beats]])

func on_beat(_index: int) -> void:
	if is_instance_valid(elite): elite.on_beat()
	if active and scene==Scene.FOG_RUN:
		fog.on_beat()
		return
	if not active or scene != Scene.WATER:
		return
	if flag_call.awaiting_answer:
		return
	if _report_beats > 0:
		_report_beats -= 1
		if _report_beats > 0:
			return
	if step == 0:
		_warn()
	elif step == tell_beats - 1:
		crest_target_z = clampf(to_local(player.global_position).z, arena_origin.z-4.5, arena_origin.z+6.55)
		for i in 3:
			crests[i].position.z = arena_origin.z-5.05
			crests[i].visible = danger.has(i-1)
	elif step == tell_beats:
		flag_call.hide()
		for crest in crests:
			crest.hide()
		open_eye = true
		curl.texture = open_texture
		var clipped := danger.has(_lane_of(to_local(player.global_position).x))
		if clipped and not _rehearsing():
			player.take_hit(1)
			if player.hp <= 0:
				return
		_tell(&"wave","金眼睁%s拍　踩拍打，或发亮纹石" % COUNT[eye_beats])
	elif step == tell_beats + 1:
		for marker in markers:
			marker.hide()
	step = (step + 1) % (tell_beats + eye_beats)

func _process(delta: float) -> void:
	if not active or not is_instance_valid(rain):
		return
	if flag_call.visible:
		flag_call.animate(delta)
	if scene in [Scene.QUAY,Scene.SHELTER,Scene.FORK,Scene.PASSAGE]:
		rain_time += delta
		rain.frame = floori(rain_time * 6.0) % 2
	elif scene == Scene.WATER and step == tell_beats and is_instance_valid(player.beat_clock):
		var progress: float = player.beat_clock.phase()
		for crest in crests:
			crest.position.z = lerpf(arena_origin.z-5.05, crest_target_z, progress)

func _strike(on_beat: bool, charged: bool) -> void:
	if not active or scene != Scene.WATER or not open_eye:
		return
	if not on_beat and not charged:
		_tell(&"wave","踩拍打金眼，或发亮纹石")
		return
	open_eye = false
	eye.collision_layer = 0
	eye.hide()
	waves_left -= 1
	_show_waves()
	for sprite in markers + crests:
		sprite.hide()
	if waves_left > 0 and not sluice.begun:
		scene=Scene.SLUICE
		vitality_changed.emit("",0,0)
		last_dry=Vector3(3.35,0.02,ARENA_Z)
		sluice.start()
		return
	if waves_left > 0:
		_tell(&"box","浪退了，按 R 可提前补石")
		return
	scene = Scene.FOG_FORK
	player.in_combat = false
	vitality_changed.emit("",0,0)
	qing.position=Vector3(-1.8,1.09,ARENA_Z-4.5)
	qing.show()
	reunion.show()
	seal_gate.set_deferred("disabled",true)
	chain.hide()
	sluice.open_return()
	last_dry=arena_origin+Vector3(0,0.02,-2.0)
	qing.position=arena_origin+Vector3(-4.6,1.09,-3.3)
	weather.fog_enabled=true
	weather.fog_density=0.026
	weather.fog_light_color=Color("#b6bdce")
	_tell(&"fork","从西堤下断桥　左岸护灯，右岸破铃")
	story.emit(&"qing","fog_crossing","潮退了，船家却迷在雾里。左头三盏灯歪了，右边还有水精摇铃哄船")

func _upper_water() -> void:
	scene=Scene.WATER
	arena_origin=SLUICE.UPPER
	last_dry=arena_origin+Vector3(0,0.02,4.4)
	qing.position=arena_origin+Vector3(-4.55,1.09,-2.0)
	for i in 3:
		markers[i].position=arena_origin+Vector3((i-1)*LANE,0.025,0.2)
		crests[i].position=arena_origin+Vector3((i-1)*LANE,0.52,-4.9)
	danger.clear()
	step=0
	_show_waves()
	_stage_water_flags(true)

func stage_memory() -> String:
	if not is_instance_valid(fog) or not fog.resolved:return ""
	return "扶起三盏船灯，领船家穿过断桥雾" if fog.route==&"guide" else "打断两只水精的妖铃，替船家开了雾路"

func stage_witnesses() -> PackedStringArray:
	if not is_instance_valid(fog) or not fog.resolved: return PackedStringArray()
	return PackedStringArray(["qing"] if fog.route==&"guide" else ["xu"])

func stage_cadence() -> StringName:
	if not is_instance_valid(fog) or not fog.resolved: return &""
	return &"together" if fog.route==&"guide" else &"lead"

func _reunite_on_bridge() -> void:
	scene=Scene.BRIDGE
	if fog.resolved and fog.route == &"guide" and fog.lit == 3:
		get_node("/root/RunState").earn_achievement(&"fog_escort")
	player.in_combat=false
	last_dry=Vector3(0,0.02,-69.4)
	weather.fog_enabled=false
	if xu.get_parent()!=self: xu.reparent(self,false)
	xu.position = RETURN + Vector3(1.44, 1.09, -0.65)
	bai.position = RETURN + Vector3(-0.35, 1.09, 0.1)
	xu.show()
	bai.show()
	umbrella.position = RETURN + Vector3(-0.57, 0.76, 0.05)
	umbrella.show()
	water_material.set_shader_parameter("pigment",Color("#d9e7dd"))
	sky_material.panorama = load(SET+"stage_afterglow.png")
	sky_material.energy_multiplier = 1.08
	_tell(&"umbrella","过断桥找白娘子　E 还伞")

func _group(label_text: String) -> Node3D:
	var group := Node3D.new()
	group.name = label_text
	add_child(group)
	return group

func _solid(pos: Vector3, dims: Vector3) -> CollisionShape3D:
	var object := StaticBody3D.new()
	object.position = pos
	object.collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	hit.shape = box
	object.add_child(hit)
	add_child(object)
	return hit

func _box(holder: Node3D, pos: Vector3, dims: Vector3, tint: Color, pattern := "") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dims
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("pigment",tint)
	if not pattern.is_empty():
		material.set_shader_parameter("pattern",load(pattern))
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(item)
	return item

func _sprite(holder: Node3D, path: String, pos: Vector3, px: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(path)
	sprite.pixel_size = px
	sprite.position = pos
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sprite)
	return sprite

func _actor(role: int, feet: Vector3) -> Sprite3D:
	var sprite := _sprite(self, ART+"players.png", feet + Vector3.UP*1.09, 0.0218)
	sprite.hframes = 3
	sprite.frame = role
	CastName.mark_stage_actor(sprite,[&"xu",&"bai",&"qing"][role])
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	return sprite

func _sign(at: Vector3, words: String, tint: Color) -> void:
	_box(forks, at + Vector3.UP*0.58, Vector3(0.13,1.16,0.13), "#847274")
	_box(forks, at + Vector3.UP*1.43, Vector3(2.18,0.64,0.14), BEVEL)
	_box(forks, at + Vector3(0,1.43,0.07), Vector3(2.05,0.50,0.06), tint)
	var letters := Label3D.new()
	letters.font = FACE
	letters.font_size = 16
	letters.pixel_size = 0.023
	letters.outline_size = 0
	letters.modulate = Color("#ffedc9")
	letters.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	letters.text = words
	letters.position = at + Vector3(0,1.43,0.115)
	forks.add_child(letters)

func _deck(center: Vector3, span: Vector2, wood: bool) -> void:
	# Adjoining decks share a height. Give each patch of paving one top face.
	var footprint := Rect2(Vector2(center.x,center.z) - span * 0.5, span)
	var remaining: Array[Rect2] = [footprint]
	for laid in laid_decks:
		var pieces: Array[Rect2] = []
		for patch in remaining:
			var overlap := patch.intersection(laid)
			if not overlap.has_area():
				pieces.append(patch)
				continue
			var right := patch.end.x
			var bottom := patch.end.y
			for strip: Rect2 in [
				Rect2(patch.position, Vector2(patch.size.x, overlap.position.y-patch.position.y)),
				Rect2(patch.position.x, overlap.end.y, patch.size.x, bottom-overlap.end.y),
				Rect2(patch.position.x, overlap.position.y, overlap.position.x-patch.position.x, overlap.size.y),
				Rect2(overlap.end.x, overlap.position.y, right-overlap.end.x, overlap.size.y)]:
				if strip.size.x > 0.0001 and strip.size.y > 0.0001:
					pieces.append(strip)
		remaining = pieces
	laid_decks.append(footprint)
	for patch in remaining:
		var midpoint := patch.get_center()
		var pos := Vector3(midpoint.x, center.y-0.2, midpoint.y)
		var dims := Vector3(patch.size.x,0.4,patch.size.y)
		var slab := _box(self,pos,dims,Color("#e2c69b") if wood else Color("#d9e2d7"),SET+"set_planks.png" if wood else TEA+"teacourt_paving.png")
		slab.material_override.set_shader_parameter("pattern_offset", midpoint * 0.5)
		_solid(pos,dims)

func _rail(at: Vector3, span: Vector2) -> void:
	var dims := Vector3(span.x,0.1,span.y)
	_box(self,at+Vector3.UP*0.53,dims,"#c6b6a9")
	_solid(at+Vector3.UP*0.45,Vector3(span.x,0.9,span.y))
	var along := Vector3.RIGHT if span.x > span.y else Vector3.BACK
	var length := maxf(span.x,span.y)
	var intervals := maxi(1,ceili(length / 3.75))
	for i in range(intervals+1):
		var base := at + along * (float(i)/intervals-0.5) * (length-0.16)
		_box(self,base+Vector3.UP*0.34,Vector3(0.16,0.68,0.16),"#b3a6a0")

func _build_set() -> void:
	var env := Environment.new()
	weather=env
	var sky := Sky.new()
	sky_material = PanoramaSkyMaterial.new()
	sky_material.panorama = load(TEA+"river_dusk.png")
	sky_material.filter = false
	sky.sky_material = sky_material
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = env
	add_child(atmosphere)
	var water := _box(self,Vector3(0,-0.68,-37),Vector3(120,0.2,166),"#b2d9d8",TEA+"water_ripples.png")
	water_material = water.material_override
	# Start at a stone wharf. The willow bank turns twice around the lotus inlet.
	_deck(Vector3(0,0,1.55),Vector2(10.3,11.9),false)
	_deck(Vector3(-3.35,0,-5.25),Vector2(3.0,2.0),false)
	_deck(Vector3(-5.30,0,-6.7),Vector2(6.9,2.9),false)
	_deck(Vector3(-7.3,0,-10.2),Vector2(2.9,7.4),false)
	_deck(Vector3(-5.3,0,-14.10),Vector2(6.9,3.2),false)
	# The straight, shorter plank bridge is the exposed tide crossing.
	_deck(Vector3(3.35,0,-9.60),Vector2(3.0,10.6),true)
	_deck(Vector3(0,0,ARENA_Z+0.05),Vector2(10.4,13.0),false)
	_deck(Vector3(0,0,-31.15),Vector2(3.45,7.5),false)
	for side: float in [-1.0,1.0]:
		_rail(Vector3(side*5.12,0,1.55),Vector2(0.16,11.8))
		if side<0:
			_rail(Vector3(-5.12,0,ARENA_Z),Vector2(0.16,12.75))
		else:
			_rail(Vector3(5.12,0,-16.9),Vector2(0.16,4.9))
			_rail(Vector3(5.12,0,-25.05),Vector2(0.16,4.8))
		_rail(Vector3(side*1.67,0,-31.2),Vector2(0.13,7.45))
		_rail(Vector3(3.35+side*1.47,0,-9.6),Vector2(0.12,10.2))
		_rail(Vector3(-7.3+side*1.40,0,-10.2),Vector2(0.12,4.65))
	_rail(Vector3(0,0,7.42),Vector2(10.25,0.12))
	_rail(Vector3(0,0,-4.35),Vector2(3.80,0.14))
	for gate in [BANK_GATE,TIDE_GATE]:
		var across: Vector3 = gate + Vector3(0,0.72,-1.86)
		fork_bars.append(_box(self,across,Vector3(2.95,0.15,0.1),"#ad7973"))
		fork_gates.append(_solid(across,Vector3(3.0,1.6,0.18)))
	rear_gate = _solid(Vector3(0,0.60,-14.42),Vector3(10.25,1.20,0.14))
	rear_gate.disabled = true
	lake = _group("WestLake")
	temple = _group("Jinshan")
	reunion = _group("BrokenBridge")
	forks = _group("Banks")
	chain = _group("WaterLine")
	lake_hills = _sprite(self,BANK+"distant_hills.png",Vector3(-3.0,3.5,-108),0.22)
	_sprite(lake,BANK+"willow.png",Vector3(-8.3,3.15,-4),0.062)
	_sprite(lake,BANK+"flower_bank.png",Vector3(-6.26,0.42,3.18),0.037)
	_sprite(self,BANK+"lotus.png",Vector3(6.45,-0.27,1.38),0.053)
	_sprite(self,BANK+"riverside_houses.png",Vector3(-11.2,1.07,-17),0.096)
	_sprite(lake,BANK+"awning_boat.png",Vector3(6.4,0.46,-2.75),0.081)
	_sprite(lake,SET+"canal_bridge.png",Vector3(15.5,1.2,-12.0),0.071)
	_sprite(lake,BANK+"lotus.png",Vector3(-7.61,-0.24,-1.05),0.069)
	rain = _sprite(lake, ART+"lake_rain.png",Vector3(0,3,-7.9),0.15)
	rain.hframes = 2
	_sprite(lake,BANK+"willow.png",Vector3(-12.1,3.1,-11.7),0.062)
	_sprite(lake,BANK+"lotus.png",Vector3(-3.4,-0.30,-10.2),0.065)
	_sprite(lake,BANK+"lotus.png",Vector3(-1.8,-0.28,-8.8),0.049)
	_sprite(lake,BANK+"opera_flags.png",Vector3(5.5,1.75,-11.65),0.044)
	_sprite(temple,ART+"monastery_bluff.png",Vector3(-33.4,5.75,ARENA_Z-22),0.138)
	for edge in [-1,1]:
		_sprite(temple,ART+"flood_gauge.png",Vector3(edge*5.8,1.86,ARENA_Z-4.6),0.052)
	_sprite(temple,ART+"jinshan.png",Vector3(-10.9,4.56,ARENA_Z-8.6),0.122)
	_sprite(temple,BANK+"opera_flags.png",Vector3(6.57,1.79,ARENA_Z+1.7),0.043)
	_sprite(reunion,SET+"canal_bridge.png",Vector3(0,1.75,-90.2),0.083)
	_sprite(reunion,ART+"bridge_plum.png",Vector3(-3.15,2.19,-32.5),0.059)
	_sprite(reunion,ART+"bridge_plum.png",Vector3(4.75,1.79,-80.4),0.053).flip_h = true
	_sprite(reunion,BANK+"river_lamp.png",FERRY + Vector3.UP*0.63,0.044)
	_sprite(reunion,BANK+"awning_boat.png",FERRY + Vector3(0.9,0.38,-1.8),0.064)

	_box(chain,Vector3(0,0.59,-26.95),Vector3(9.8,0.09,0.10),"#97949e")
	seal_gate = _solid(Vector3(0,0.53,-26.95),Vector3(10.3,1.06,0.12))
	_sign(BANK_GATE,"外堤 · %s阵" % COUNT[_count_waves(false)],"#597e80")
	_sign(TIDE_GATE,"潮口 · %s阵" % COUNT[_count_waves(true)],"#986a70")
	xu = _actor(0,XU)
	bai = _actor(1,BAI)
	qing = _actor(2,BANK_GATE)
	umbrella = _sprite(self,ART+"paper_umbrella.png",XU+Vector3(0.60,1.74,-0.02),0.023)
	umbrella.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	qing.hide()
	forks.hide()
	closed_texture = load(ART+"wave_closed.png")
	open_texture = load(ART+"wave_open.png")
	eye = TARGET.new()
	eye.name = "WaveEye"
	add_child(eye)
	eye.fit(Vector3(2.0,1.55,0.48))
	eye.struck.connect(_strike)
	eye.collision_layer = 0
	eye.hide()
	curl = _sprite(eye,ART+"wave_closed.png",Vector3.ZERO,0.041)
	for i in range(-1,2):
		var decal := _sprite(self, ART+"floor_ripples.png", Vector3(i*LANE,0.025,ARENA_Z+0.2),1.0)
		decal.scale = Vector3(3.16/45.0,12.65/96.0,1.0)
		decal.rotation.x = -PI/2
		decal.hide()
		markers.append(decal)
		var crest := _sprite(self, ART+"wave_closed.png",Vector3(i*LANE,0.52,ARENA_Z-4.9),0.052)
		crest.hide()
		crests.append(crest)
