extends Control
## Ahe reads the same line before and after discovering how a stage makes waves.
signal finished
signal entered_dream
signal flag_raised
signal echo

const CLASSROOM := preload("res://art/teahouse/opening/classroom.png")
const BEDSIDE := preload("res://art/teahouse/opening/bedside.png")
const SKY := preload("res://art/river_pavilion/twilight_sky.png")
const HILLS := preload("res://art/river_pavilion/distant_hills.png")
const WATER := preload("res://art/river_pavilion/river.png")
const STAGE := preload("res://art/river_pavilion/opera_stage.png")
const HOUSE := preload("res://art/river_pavilion/riverside_houses.png")
const FLAG := preload("res://art/opera/white_snake/water_flag_players.png")
const GIRL := preload("res://art/teahouse/actors/ribbon_girl.png")
const LAMP_UP := preload("res://art/teahouse/actors/ribbon_girl_beat.png")
const BOAT := preload("res://art/river_pavilion/awning_boat.png")
const FONT := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const OpeningScore := preload("res://scenes/teahouse/opening_score.gd")
const FIRST_HALF := "浪头追到了脚边，"
const LAST_HALF := "我的鞋还是干的。"
const VERSE := FIRST_HALF + LAST_HALF
const BED_TIME := 14.6
const DREAM_TIME := 19.0
const LIFT_TIME := 22.4
const OPEN_TIME := 22.9
const FOLD_TIME := 28.2
const QUAY_TIME := 27.1
const GIRL_TIME := 28.1
const POINT_TIME := 30.2
const DURATION := 36.0
const RETURN_DURATION := 17.5
const READING_TIME := 3.6
const BREATH_TIME := 5.1
const AUTO_FINISH_LINE := 7.2

# Start time, speaker and line. A line occupies the foot of the picture.
const OPENING := [
	[0.0,"老师","阿禾，把《看戏》这句读给小满听。让她也看见那阵浪。"],
	[4.0,"阿禾",VERSE],
	[7.2,"阿禾","字我都会念。可是浪追到脚边，这个人是怕，还是想笑？"],
	[11.5,"老师","把问号画在逗号旁边吧。明天再读给小满听。"],
	[BED_TIME,"当天晚上","阿禾用妈妈做的木匣压住书角，念着念着，睡着了。"],
	[DREAM_TIME,"阿禾","咦？书上那座戏棚，怎么亮灯了？"],
	[LIFT_TIME,"阿禾","哎呀，浪！……我怎么真把脚缩回来了？"],
	[25.4,"旗手","你看，台上只翻了一面水旗。"],
	[GIRL_TIME,"提灯姑娘","瞧，那是戏船！拿石子打散拦路的纸影，我带你去听三折。"],
	[32.3,"阿禾","等我！明天读到这儿，我也想让小满缩一下脚。"],
]

var returning := false
var knows_flags := false
var elapsed := 0.0
var answer_time := -1.0
var second_half_at := -1.0
var flag_pose := 0
var unfolded := false
var ended := false
var opening_score: OpeningScore

func _ready() -> void:
	name = "ClassroomReturn" if returning else "OpeningPerformance"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not returning:
		opening_score = OpeningScore.start_for(self)

func _process(delta: float) -> void:
	if ended: return
	var previous := elapsed
	elapsed += delta
	if elapsed >= (RETURN_DURATION if returning else DURATION):
		_finish()
		return
	if returning:
		if elapsed >= AUTO_FINISH_LINE and second_half_at < 0:
			second_half_at = AUTO_FINISH_LINE
	else:
		if previous < DREAM_TIME and elapsed >= DREAM_TIME: entered_dream.emit()
		if elapsed >= OPEN_TIME and elapsed < FOLD_TIME:
			flag_pose = 2
			if not unfolded:
				unfolded = true
				flag_raised.emit()
		elif (elapsed >= LIFT_TIME and elapsed < OPEN_TIME) or (elapsed >= FOLD_TIME and elapsed < FOLD_TIME+0.5):
			flag_pose = 1
		else:
			flag_pose = 0
	queue_redraw()

func _finish() -> void:
	if ended: return
	ended = true
	if is_instance_valid(opening_score) and opening_score.playing:
		opening_score.fade_out()
		await opening_score.silenced
	hide()
	finished.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if ended: return
	if event is InputEventKey and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo: return
		if returning:
			if elapsed >= BREATH_TIME and elapsed < AUTO_FINISH_LINE and second_half_at < 0:
				second_half_at = elapsed
		elif unfolded and elapsed < QUAY_TIME and answer_time < 0:
			answer_time = elapsed
			echo.emit()
		queue_redraw()
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		get_viewport().set_input_as_handled()
		_finish()

func _draw() -> void:
	var view := Vector2(480,270)
	var scale_px := minf(size.x/view.x,size.y/view.y)
	if scale_px <= 0: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#253c49"))
	draw_set_transform((size-view*scale_px)*0.5,0.0,Vector2.ONE*scale_px)
	if returning or elapsed < BED_TIME:
		draw_texture_rect(CLASSROOM,Rect2(Vector2.ZERO,view),false)
		# The same pencil mark on the same page survives the cut back to school.
		if returning and second_half_at >= 0:
			draw_line(Vector2(280,183),Vector2(284,175),Color("#8a5441"),2.0)
		elif returning or elapsed >= 11.5:
			draw_string(FONT,Vector2(278,185),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#8a5441"))
	elif elapsed < DREAM_TIME:
		draw_texture_rect(BEDSIDE,Rect2(Vector2.ZERO,view),false)
	elif elapsed < QUAY_TIME:
		_draw_stage(view)
	else:
		_draw_quay(view)
	if not returning and elapsed >= BED_TIME and absf(elapsed-DREAM_TIME) < 0.52:
		var shade := Color("#33354e")
		shade.a = 0.88 * (1.0-absf(elapsed-DREAM_TIME)/0.52)
		draw_rect(Rect2(Vector2.ZERO,view),shade)
	var place := "第二天 · 四年级教室" if returning else "四年级 · 语文课"
	if not returning and elapsed >= BED_TIME:
		place = "当天晚上 · 家里" if elapsed < DREAM_TIME else "梦里 · 河口戏棚"
		if elapsed >= QUAY_TIME: place = "梦里 · 戏船码头"
	_caption(place,Vector2(12,23))
	_caption("点击 / Enter 跳过",Vector2(330,23))
	var speaker: String
	var words: String
	if returning:
		if elapsed < READING_TIME:
			speaker = "老师"
			words = "小满，你闭上眼。阿禾，把昨天那句再读一遍。"
		elif elapsed < 10.3:
			speaker = "阿禾"
			var letters := clampi(1+floori((elapsed-READING_TIME)*9.0),1,FIRST_HALF.length())
			words = FIRST_HALF.left(letters)
			if second_half_at >= 0:
				words += LAST_HALF.left(1+floori(maxf(0.0,elapsed-second_half_at)*5.0))
			elif elapsed >= BREATH_TIME:
				_caption("歇一口气　空格接读",Vector2(12,209))
		elif elapsed < 14.5:
			speaker = "阿禾"
			words = "我认了两回水旗。浪扑过来时急，低头看鞋才放心。" if knows_flags else "水旗一翻，我吓得缩脚。低头看见鞋干了，我才想笑。"
		else:
			speaker = "同桌小满"
			words = "你读到「脚边」，我的脚就往桌底下缩了！"
	else:
		var line: Array = OPENING[0]
		for cue: Array in OPENING:
			if elapsed < float(cue[0]): break
			line = cue
		speaker = line[1]
		words = line[2]
		if elapsed >= QUAY_TIME and elapsed < GIRL_TIME:
			speaker = ""
			words = ""
		if words == VERSE:
			# The first reading runs straight through the comma at an even pace.
			words = VERSE.left(1+floori((elapsed-float(line[0]))*8.0))
		if unfolded and elapsed < QUAY_TIME:
			_caption("空格 应锣" if answer_time<0 else "锣已应声",Vector2(12,209))
	draw_rect(Rect2(0,219,480,51),Color("#253c49"))
	draw_rect(Rect2(0,219,480,2),Color("#c19a74"))
	draw_string(FONT,Vector2(11,239),speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#f7d490"))
	draw_string(FONT,Vector2(11,260),words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#fff0d1"))

func _draw_stage(view: Vector2) -> void:
	var ground := roundf(view.y*0.61)
	var middle := roundf(view.x*0.5)
	draw_texture_rect(SKY,Rect2(0,0,view.x,ground),false)
	draw_texture_rect(HILLS,Rect2(0,ground-72,view.x,59),false)
	draw_texture_rect(WATER,Rect2(0,ground-15,view.x,view.y-ground+15),false)
	draw_texture_rect(HOUSE,Rect2(5,ground-59,124,52),false)
	draw_texture_rect(HOUSE,Rect2(view.x-115,ground-52,118,50),false)
	draw_texture_rect(STAGE,Rect2(middle-148,ground-139,296,221),false)
	draw_texture_rect_region(FLAG,Rect2(middle-40,ground-78,84,78),Rect2(flag_pose*84,0,84,78))

func _draw_quay(view: Vector2) -> void:
	# Reverse to the near bank. The child and the boat she points to share one shot.
	draw_texture_rect(SKY,Rect2(0,0,view.x,131),false)
	draw_texture_rect(HILLS,Rect2(0,68,480,56),false)
	draw_texture_rect(WATER,Rect2(0,112,480,111),false)
	draw_texture_rect(HOUSE,Rect2(2,80,111,48),false)
	draw_texture_rect(STAGE,Rect2(212,75,66,50),false)
	draw_texture_rect(BOAT,Rect2(292,109,148,56),false)

	var dock := PackedVector2Array([Vector2(0,165),Vector2(206,163),Vector2(352,219),Vector2(0,219)])
	draw_colored_polygon(dock,Color("#b88969"))
	draw_line(Vector2(0,164),Vector2(206,162),Color("#edc895"),3.0)
	draw_line(Vector2(206,163),Vector2(352,219),Color("#825b50"),3.0)
	for i in 4:
		var start := Vector2(15+i*44,165)
		draw_line(start,start+Vector2(80,54),Color("#9a705a"),1.0)
	var plank := PackedVector2Array([Vector2(194,183),Vector2(222,191),Vector2(329,154),Vector2(315,151)])
	draw_colored_polygon(plank,Color("#d2a67a"))
	draw_line(Vector2(222,191),Vector2(329,154),Color("#805c50"),2.0)
	for i in 4:
		var left := Vector2(194,183).lerp(Vector2(315,151),0.2*i+0.12).round()
		var right := Vector2(222,191).lerp(Vector2(329,154),0.2*i+0.12).round()
		draw_line(left,right,Color("#ac815f"),1.0)

	var step := clampf((elapsed-QUAY_TIME)/0.60,0.0,1.0)
	var foot := Vector2(roundf(67.0+11.0*step),roundf(212.0-2.0*sin(PI*step)))
	draw_rect(Rect2(foot+Vector2(31,-4),Vector2(55,3)),Color("#977058"))
	var body := Rect2(foot+Vector2(0,-168),Vector2(136,168))
	if elapsed >= POINT_TIME:
		draw_texture_rect_region(GIRL,body,Rect2(136,0,68,84))
	elif elapsed >= GIRL_TIME-0.28:
		draw_texture_rect(LAMP_UP,body,false)
	else:
		draw_texture_rect_region(GIRL,body,Rect2(0,0,68,84))

func _caption(words: String, at: Vector2) -> void:
	draw_string_outline(FONT,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,Color("#283d4e"))
	draw_string(FONT,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#f7e4bd"))
