extends Control
## Draw on a 416×234 stage. The cast shares a foot line, with the scenery behind it.
signal ended
signal skip_requested
const Notes := preload("res://scenes/opera/curtain_notes.gd")
const Percussion := preload("res://scenes/opera/curtain_percussion.gd")
const FontFace := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const StageSky := preload("res://art/river_pavilion/twilight_sky.png")
const Hills := preload("res://art/river_pavilion/distant_hills.png")
const Lamp := preload("res://art/river_pavilion/paper_lantern_large.png")
const Pagoda := preload("res://art/opera/white_snake/jinshan.png")
const Flag := preload("res://art/opera/white_snake/water_flag_players.png")
const Bai := preload("res://art/opera/white_snake/players.png")
const Plum := preload("res://art/opera/white_snake/bridge_plum.png")
const School := preload("res://art/opera/liang_zhu/academy_terraces.png")
const Spring := preload("res://art/opera/liang_zhu/academy_spring_sky.png")
const Pavilion := preload("res://art/opera/liang_zhu/farewell_pavilion.png")
const Pair := preload("res://art/opera/liang_zhu/classmates.png")
const Butterflies := preload("res://art/opera/liang_zhu/bookmark_butterflies.png")
const Bamboo := preload("res://art/opera/liang_zhu/bamboo_grove.png")
const Ridge := preload("res://art/opera/mulan/garrison_ridge.png")
const Home := preload("res://art/opera/mulan/home_gate.png")
const Loom := preload("res://art/opera/mulan/loom.png")
const Father := preload("res://art/opera/mulan/hua_father.png")
const General := preload("res://art/opera/mulan/mulan.png")
const Courier := preload("res://art/opera/mulan/courier.png")
const Lantern := preload("res://art/river_pavilion/paper_lantern_small.png")
const TITLES := {&"white_snake":"京剧 · 白蛇传", &"liang_zhu":"越剧 · 十八相送", &"mulan":"豫剧 · 花木兰"}
const LINES := {
	&"white_snake":["台上没有真水，江浪从哪里来？","水旗上下翻飞，演的就是江浪"],
	&"liang_zhu":["英台指着水里成双的鸳鸯","她借景传情，说的是自己和山伯"],
	&"mulan":["军中一声令，木兰是将士","回家轻唤一声「爹」，语气里又是女儿"],
}
var plays: Array
var index := 0
var elapsed := 0.0
var duration := 5.0
var band := Percussion.new()
var skip := ""
var factor := 2.0
var origin := Vector2.ZERO
var single := false

func start(order: Array, action: String) -> void:
	plays = order.duplicate()
	single = plays.size()==1
	duration = 12.0 if single else 5.0
	skip = action
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(band)
	band.cue(plays[0],0.0)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		elapsed -= duration
		index += 1
		if index == plays.size():
			set_process(false)
			hide()
			ended.emit()
			return
	band.cue(plays[index],fmod(elapsed,5.0) if not single else elapsed*5.0/duration)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var at: Vector2 = (event.position-origin)/factor
		if at.y>208 and at.x>290:
			accept_event()
			skip_requested.emit()

func _r(x:float,y:float,w:float,h:float,c:String) -> void:
	draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),Color(c))

func _tex(tex:Texture2D,x:float,y:float,flip:=false,part:=Rect2(),k:=1.0) -> void:
	var src := Rect2(Vector2.ZERO,tex.get_size()) if not part.has_area() else part
	var extent := (src.size*k).round()
	var pos := Vector2(roundf(x-extent.x*0.5),roundf(y-extent.y))
	if flip: extent.x *= -1
	draw_texture_rect_region(tex,Rect2(pos,extent),src)

func _label(s:String,x:float,y:float,px:int,color:String) -> void:
	var width := FontFace.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_set_transform(origin,0,Vector2.ONE*factor/2)
	draw_string(FontFace,Vector2(roundf(x*2-width/2),roundf(y*2)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(color))
	draw_set_transform(origin,0,Vector2.ONE*factor)

func _draw() -> void:
	if index >= plays.size(): return
	draw_rect(Rect2(Vector2.ZERO,size),Color("211c35"))
	factor = minf(size.x/416.0,size.y/234.0)
	origin = ((size-Vector2(416,234)*factor)/2).round()
	draw_set_transform(origin,0,Vector2.ONE*factor)
	var id: StringName = plays[index]
	var t := elapsed*5.0/duration
	var step := floorf(t*12)/12
	_backdrop(id,step)
	_boards()
	match id:
		&"white_snake": _lake(step)
		&"liang_zhu": _farewell(step)
		&"mulan": _homecoming(step)
	var opening := minf(smoothstep(0.0,0.56,elapsed),smoothstep(0.0,0.43,duration-elapsed))
	_proscenium(opening,t)
	_label(TITLES[id],208,23,32,"ffe5a5")
	var part := mini(2,int(elapsed/4.0))
	var line: String = Notes.MOMENTS[id][part][1] if single else LINES[id][int(t>=2.48)]
	_label(line,208,207,32 if line.length()<=23 else 16,"fff1d3")
	_label("台口小戏   %d / 3" % (part+1) if single else "第%s折  /  共三折" % ["一","二","三"][index],57,225,16,"f4c980")
	_label(skip+"  [Enter]",356,225,16,"f8deab")
	for i in 3:
		_r(144+i*44,221,40,2,"685069")
		var progress := (elapsed/4 if single else index+elapsed/duration)-i
		if progress>0: _r(144+i*44,221,40*minf(1,progress),2,"ffcd76")

func _backdrop(id:StringName,t:float) -> void:
	_tex(StageSky,208,216,false,Rect2(),1.1)
	_tex(Hills,208,118,false,Rect2(),1.1)
	if id==&"white_snake":
		_r(0,110,416,51,"74b4bf")
		_tex(Pagoda,253,117)
		_tex(Plum,66,114)
		for i in 38:
			_r(40+fmod(i*53+t*12,335),114+i*13%34,3+i%13,1,"c5e1ca")
	elif id==&"liang_zhu":
		_tex(Spring,208,193,false,Rect2(),0.54)
		_tex(School,208,151,false,Rect2(),1.05)
		_tex(Pavilion,274,145)
		_tex(Bamboo,79,151)
		_tex(Bamboo,344,151,true)
	else:
		if t<2.5:
			_r(0,116,416,35,"c99979")
			_tex(Ridge,208,151,false,Rect2(),1.1)
		else:
			_tex(School,208,154,false,Rect2(),1.05)
			_tex(Home,263,149,false,Rect2(),1.23)
			_tex(Loom,108,158)
			_tex(Plum,77,137)
	for i in 13:
		var x := 46+fmod(i*47+17*t,322)
		var y := 33+fmod(i*29+18*t,110)
		_r(x,y,2+i%3,1,"ffe4a1" if id==&"mulan" else "ffd1c1")

func _boards() -> void:
	_r(0,149,416,41,"975a59")
	for j in 5:
		_r(0,149+j*8,416,7,["d69871","e6ac7e","d9996f","c78666","ac705d"][j])
		_r(0,149+j*8,416,1,"f4bf89")
		for i in 6: _r(i*82+39*(j%2),150+j*8,1,6,"91545a")
	for i in 22: _r(15+i*71%380,151+i*13%33,5+i%17,1,"b87661")

func _shadow(x:float,w:=58) -> void:
	_r(x-w/2.0,170,w,3,"8e5057")
	_r(x-w/2.0+7,169,w-14,5,"8e5057")

func _lake(t:float) -> void:
	var rise := smoothstep(0.2,1.4,t)
	var center := 208+roundf(6*sin(t*2))
	_shadow(center)
	_tex(Bai,center,171-absf(sin(t*3))*3,false,Rect2(81,0,83,102))
	for side in [-1,1]:
		var x:float = 208+side*(148-45*rise+8*sin(t*3))
		var pose: int = [1,2,1,3][(floori(t*5)+(1 if side>0 else 0))%4]
		_shadow(x)
		_tex(Flag,x,172-3*absf(sin(t*6)),side>0,Rect2(pose*84,0,84,76),1.18)
	for row in 2:
		for i in range(40,378,2):
			var y := 178+row*6-roundf((5+rise*7)*sin(i*0.061+t*5+row*2))-rise*4
			_r(i,y,2,191-y,"428398" if row else "5dabb2")
			_r(i,y,2,2,"c4f1dc" if row else "fff3ce")
			if sin(i*0.061+t*5+row*2)>0.95: _r(i+3,y-4-i%3,2,2,"ffefc7")

func _pivot(x:float,y:float,angle:float) -> void:
	draw_set_transform(origin+Vector2(x,y).round()*factor,angle,Vector2.ONE*factor)

func _reset_pose() -> void:
	draw_set_transform(origin,0,Vector2.ONE*factor)

func _farewell(t:float) -> void:
	var approach := smoothstep(0.2,1.8,t)
	var apart := smoothstep(3.55,4.85,t)
	var left := 98+63*approach-24*apart
	var right := 317-65*approach+34*apart
	var hop := absf(sin(t*8))*(1-approach+apart)*5
	var bow := sin(PI*smoothstep(1.68,2.9,t))
	_shadow(left)
	_shadow(right)
	# Separate the pointing sleeve from the body so it rises before the answering bow.
	_tex(Pair,left,171-hop,false,Rect2(0,68,82,34))
	_pivot(left-6,139-hop,0.18*bow)
	_tex(Pair,6,0,false,Rect2(0,0,82,70))
	_reset_pose()
	var hand := 7*sin(PI*smoothstep(1.0,3.5,t))
	_tex(Pair,right,171-hop,false,Rect2(86,68,80,34))
	_tex(Pair,right+16,137-hop,false,Rect2(118,0,48,68))
	_pivot(right-8,119-hop,hand*0.032)
	_tex(Pair,-16,18,false,Rect2(86,0,32,68))
	_reset_pose()
	_r(28,171,360,17,"47808e")
	_r(28,171,360,1,"a5d9c8")
	for j in 29: _r(40+fmod(j*61+t*17,330),174+j*7%14,4+j%10,1,"96cebd")
	for i in 2:
		var u := clampf((t-1.25-i*0.2)/3.3,0,1)
		var x := 199+u*92+sin(u*9+i*3)*19
		var y := 116-u*66+8*sin(u*14+i*2)
		if u>0: _tex(Butterflies,x,y,false,Rect2((floori(t*8)+i)%4*30,i*24,30,24),0.77)
		_duck(112+t*35+i*28,183+i%2*2+sin(t*5+i),i==0)

func _duck(x:float,y:float,male:bool) -> void:
	_r(x-11,y,23,1,"ffe7b3")
	_r(x-8,y-5,14,5,"794558")
	_r(x-5,y-4,11,4,"ffda99")
	_r(x+3,y-10,6,7,"406477" if male else "b57055")
	_r(x+8,y-7,4,2,"ffad47")
	_r(x+6,y-9,1,1,"fff3cb")
	_r(x-7,y-8,6,6,"db7142" if male else "b87b56")
	_r(x-8,y-9,2,4,"fbcc78")

func _homecoming(t:float) -> void:
	var turn := smoothstep(1.93,2.48,t)
	if t<2.5:
		var x := 95+82*smoothstep(0.1,1.35,t)+30*turn
		_shadow(x)
		var stride := sin(t*9)*(1-smoothstep(1.14,1.4,t)+turn)
		for leg in 2:
			var swing := stride*(1 if leg==0 else -1)
			_pivot(x-10+leg*22,143,swing*0.29)
			_tex(General,leg*25-12,28-maxf(0,swing*4),false,Rect2(leg*42,77,42,27),1.12)
			_reset_pose()
		_pivot(x,143,-0.11*sin(PI*smoothstep(1.28,1.94,t)))
		_tex(General,0,2-absf(stride)*2,false,Rect2(0,0,84,80),1.12)
		_reset_pose()
		_tex(Courier,315-48*smoothstep(0.0,1.45,t)+98*turn,171-absf(sin(t*10))*4,true)
	else:
		var u := smoothstep(2.53,3.82,t)
		var x := 149+25*u
		var bow := sin(PI*smoothstep(3.46,4.73,t))
		_shadow(x)
		_shadow(256)
		var dad := 272-16*u
		_tex(Father,dad,171,true,Rect2(0,73,84,29))
		_pivot(dad,144,-0.13*bow)
		_tex(Father,0,0,true,Rect2(0,0,84,75))
		_reset_pose()
		# Share the costume hem with the water-sleeve sprite. Keep the feet planted.
		_tex(Bai,x,171,false,Rect2(83,75,78,27))
		_pivot(x,146,bow*0.25)
		_tex(Bai,0,3,false,Rect2(83,31,78,49))
		_tex(General,2,-43,false,Rect2(26,4,31,32))
		_reset_pose()
		_tex(Lantern,314,79+sin(t*4)*2)
	if absf(t-2.5)<0.48:
		var sweep := (t-2.02)/0.96
		for i in range(0,416,2):
			var y := sweep*610-298+sin(i*0.025+t*6)*13
			_r(i,y,2,298,"ad3548")
			_r(i,y+9,2,3,"fac16d")
			_r(i,y+279,2,6,"ed9457")
			_r(i,y+290,2,2,"ffe195")

func _proscenium(opening:float,t:float) -> void:
	for side in [0,1]:
		var width := 209-170*opening
		for y in range(0,190,2):
			var w := width+opening*(13*cos(y*0.029)-5*sin(y*0.056))
			var start := 416-w if side else 0.0
			_r(start,y,w,2,"862b48")
			for j in range(0,ceili(w)-5,14):
				var x := 416-w+j if side else w-j-7
				_r(x,y,6,2,"ac394b")
				_r(x+1,y,2,2,"c95151")
			_r(416-w if side else w-3,y,3,2,"f5b861")
		var x := 396 if side else 20
		_r(x-6,0,12,190,"582841")
		_r(x-4,0,6,190,"d86148")
		_r(x-3,0,1,190,"ffa45c")
		for y in [35,41,149,156,180]: _r(x-8,y,16,3,"e5a353")
		_tex(Lamp,416-60 if side else 60,73+2*sin(t*3+side))
	for x in range(0,416,2):
		var edge := 20+roundf(12*absf(sin((x-208)*PI/137)))
		_r(x,0,2,edge,"8f2c40")
		_r(x,edge-6,2,4,"c75149")
		_r(x,edge,2,2,"ffc877")
		if x%6==0: _r(x,edge+2,2,3,"e19a51")
	_r(130,3,156,27,"47223a")
	_r(132,4,152,25,"f9be6c")
	_r(134,5,148,23,"254054")
	_r(136,6,144,21,"213448")
	for x in [138,277]:
		_r(x,14,3,5,"e39f65")
		_r(x-1,15,5,3,"ffe19c")
	_r(0,188,416,46,"22243b")
	_r(0,188,416,2,"df9255")
	_r(0,191,416,1,"f7d499")
	_r(0,214,416,1,"44374a")
