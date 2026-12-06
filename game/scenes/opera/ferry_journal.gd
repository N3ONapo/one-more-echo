extends Control
## Each page draws only facts already present in this player's save.
const Tale := preload("res://scenes/opera/troupe_story.gd")
const Pic := preload("res://scenes/teahouse/card_illustration.gd")
const Tickets := preload("res://art/teahouse/hud/ticket_icons.png")
const PATRONS := preload("res://art/opera/patron_figures.png")
const TEMPLE := [&"flute",&"fire_wheels",&"brocade",&"thunder"]
const PAGES := [[&"old_drummer",&"ribbon_girl"],[&"liang",&"zhu",&"xu",&"bai",&"qing",&"mulan",&"hua_father"],TEMPLE]
const NAMES := {&"old_drummer":"老鼓师",&"ribbon_girl":"提灯姑娘",&"liang":"梁山伯",&"zhu":"祝英台",&"xu":"许仙",&"bai":"白素贞",&"qing":"小青",&"mulan":"花木兰",&"hua_father":"花父"}
const FIGURES := {
	&"old_drummer":[preload("res://art/campaign/ferry/old_drummer.png"),3,0],
	&"ribbon_girl":[preload("res://art/teahouse/actors/ribbon_girl.png"),3,0],
	&"liang":[Pic.TEXTURES[&"classmates"],2,0],&"zhu":[Pic.TEXTURES[&"classmates"],2,1],
	&"xu":[Pic.TEXTURES[&"lake_cast"],3,0],&"bai":[Pic.TEXTURES[&"lake_cast"],3,1],&"qing":[Pic.TEXTURES[&"lake_cast"],3,2],
	&"mulan":[Pic.TEXTURES[&"warrior"],1,0],&"hua_father":[preload("res://art/opera/mulan/hua_father.png"),1,0]}
const GOD_ACTIONS := {&"flute":"合拍装石时，多添了一颗亮纹石",&"fire_wheels":"闪避时，风火轮提前回转",&"brocade":"云锦替你挡下一击",&"thunder":"失拍的末石命中时，雷鼓替你接了拍"}
const TRINKET := {"overload":&"box","pair":&"gong","later_pair":&"gong","duet":&"gong","tassel_taken":&"tassel","tassel_returned":&"tassel","tassel_reported":&"tassel","reunion":&"lantern","met_girl":&"lantern","met_drummer":&"drum","lesson":&"stone"}
const PROP_TILES := {&"tassel":11,&"drum":15,&"lantern":5,&"wheel":13,&"silk":9}
var book
var state
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var selector := HBoxContainer.new()
var group_buttons: Array[Button]=[]
var people: Array[Button]=[]
var back: Button
var row_index := 0
var subject := 0
var record := 0
var title:Label
var tag:Label
var line:Label
var previous:Button
var following:Button
var figure := TextureRect.new()
var object_art := TextureRect.new()
var pictures := HBoxContainer.new()
var records:Array[Dictionary]=[]
var close_action:Callable

func setup(parent_book: Control, return_to_book: Callable) -> void:
	book=parent_book
	state=book.state
	close_action=return_to_book
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",book.panel.get_theme_stylebox("panel"))
	panel.add_child(body)
	var header:=Control.new()
	header.custom_minimum_size.y=37
	body.add_child(header)
	var heading:Label=book._label("渡口见闻",book.GOLD,32)
	header.add_child(heading)
	heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back=book._button("行装 ‹")
	header.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	back.offset_right=78;back.offset_top=-15;back.offset_bottom=15
	back.pressed.connect(return_to_book)
	var cats:=HBoxContainer.new()
	body.add_child(cats)
	for i in PAGES.size():
		var tab:Button=book._button(["河口人","戏中人","护场神"][i])
		tab.toggle_mode=true
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_group.bind(i))
		cats.add_child(tab);group_buttons.append(tab)
	body.add_child(selector)
	selector.alignment=BoxContainer.ALIGNMENT_CENTER
	selector.add_theme_constant_override("separation",3)
	for i in 7:
		var key:Button=book._button("")
		key.toggle_mode=true
		key.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		key.pressed.connect(_subject.bind(i))
		selector.add_child(key);people.append(key)
	title=book._label("",book.GOLD)
	body.add_child(title)
	pictures.alignment=BoxContainer.ALIGNMENT_CENTER
	pictures.add_theme_constant_override("separation",32)
	body.add_child(pictures)
	for pic in [figure,object_art]:
		pic.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pictures.add_child(pic)
	tag=book._label("",book.JADE);body.add_child(tag)
	line=book._label("",book.PAPER);body.add_child(line)
	var nav:=HBoxContainer.new()
	nav.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(nav)
	previous=book._button("‹ 前一条")
	following=book._button("后一条 ›")
	previous.pressed.connect(_turn.bind(-1))
	following.pressed.connect(_turn.bind(1))
	nav.add_child(previous);nav.add_child(following)
	resized.connect(_fit)
	panel.minimum_size_changed.connect(_fit.call_deferred)
	hide()

func present() -> void:
	show()
	_group(0)
	if _entries(PAGES[0][0]).is_empty() and not _entries(PAGES[0][1]).is_empty():_subject(1)
	_fit()
	group_buttons[0].grab_focus()

func _group(index:int) -> void:
	row_index=index
	var first:=0
	for i in PAGES[index].size():
		if not _entries(PAGES[index][i]).is_empty():
			first=i
			break
	_subject(first)

func _subject(index:int) -> void:
	subject=index
	record=0
	records=_entries(PAGES[row_index][subject])
	for i in group_buttons.size():group_buttons[i].set_pressed_no_signal(i==row_index)
	for i in people.size():
		people[i].visible=i<PAGES[row_index].size()
		if not people[i].visible:continue
		var id:StringName=PAGES[row_index][i]
		people[i].text=_name(id) if not _entries(id).is_empty() else "未识"
		people[i].set_pressed_no_signal(i==index)
	_update()

func _name(id:StringName) -> String:
	return NAMES[id] if NAMES.has(id) else Tale.PATRONS[id]

func _turn(offset:int) -> void:
	if records.size()>1:
		record=posmod(record+offset,records.size())
		_update()

func _entry(kind:String, detail:String, prop:StringName) -> Dictionary:
	return {"kind":kind,"detail":detail,"prop":prop}

func _entries(id:StringName) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var key:=String(id)
	if state.last_conductor==id:
		var ending := "姑娘举起兔子灯数拍，和全船人一起接板" if id==&"ribbon_girl" else "鼓师给你起板，等你亲手领最后一锣"
		result.append(_entry("亲见 · 末场",ending,&"gong"))
	if id in TEMPLE:
		var used:int=state.patron_uses.get(key,0)
		var visits:int=state.patron_visits.get(key,0)
		if used>0:
			result.append(_entry("亲见 · 护场 "+str(used)+" 次",GOD_ACTIONS[id],[&"stone",&"wheel",&"silk",&"gong"][TEMPLE.find(id)]))
		if visits>0:result.append(_entry("相逢 · "+str(visits)+" 回","你抽中过这位神仙的护场签",id))
		return result
	if id==&"old_drummer":
		var reported:Array=state.ship_memories.keys()
		if String(state.latest_report) in reported:
			reported.erase(String(state.latest_report));reported.push_front(String(state.latest_report))
		for play in reported:
			result.append(_entry("转告 · 戏船",str(state.ship_memories[play]),StringName(play)))
	if state.actor_memories.has(key):
		var play:=&"liang_zhu" if id in [&"liang",&"zhu"] else (&"mulan" if id in [&"mulan",&"hua_father"] else &"white_snake")
		result.append(_entry("亲见 · 最近一次",state.actor_memories[key],play))
	if id in PAGES[0]:
		var past:Array=state.memories_for(key,state.STORY.keys())
		past.reverse()
		for mem in past:
			var mediated:bool=mem.event=="tassel_reported"
			result.append(_entry("转告 · 渡口" if mediated else "亲见 · 河口",mem.fact,TRINKET.get(mem.event,&"boat")))
		if result.is_empty() and id==&"ribbon_girl" and state.met_girl:
			result.append(_entry("亲见 · 茶棚","在茶棚和你说过话",&"lantern"))
	return result

func _crop(tex:Texture2D,where:Rect2)->Texture2D:
	var atlas:=AtlasTexture.new()
	atlas.atlas=tex;atlas.region=where
	atlas.filter_clip=true
	return atlas

func _tile(i:int)->Texture2D:
	return _crop(Tickets,Rect2((i%4)*64,(i/4)*36,64,36))

func _portrait(id:StringName)->Texture2D:
	if id in TEMPLE:
		var w:=PATRONS.get_width()/4
		return _crop(PATRONS, Rect2(TEMPLE.find(id)*w,0,w,PATRONS.get_height()))
	var src:Array=FIGURES[id]
	var tex:Texture2D=src[0]
	var width:=tex.get_width()/int(src[1])
	# The cast page shows the eyes, headwear and hands at their drawn pixel scale.
	var height:=64 if id in PAGES[1] else tex.get_height()
	return _crop(tex,Rect2(width*int(src[2]),0,width,height))

func _prop(id:StringName)->Texture2D:
	if id in TEMPLE:return _tile(12+TEMPLE.find(id))
	if PROP_TILES.has(id):return _tile(PROP_TILES[id])
	var tex:Texture2D=Pic.TEXTURES.get(id,Pic.TEXTURES[&"boat"])
	return _crop(tex,Pic.REGIONS[id]) if Pic.REGIONS.has(id) else tex

func _update()->void:
	var known:=not records.is_empty()
	pictures.visible=known
	title.text=_name(PAGES[row_index][subject]) if known else "待发现"
	tag.visible=known
	line.visible=known
	if known:
		var entry:Dictionary=records[record]
		if PAGES[row_index][subject]==&"mulan" and entry.prop==&"mulan" and entry.detail.contains("传令兵"):
			object_art.texture=preload("res://art/opera/mulan/courier.png")
		else:object_art.texture=_prop(entry.prop)
		figure.texture=_portrait(PAGES[row_index][subject])
		tag.text=entry.kind + ("　%d / %d"%[record+1,records.size()] if records.size()>1 else "")
		line.text=entry.detail
	previous.visible=records.size()>1;following.visible=records.size()>1
	_fit()

func _fit()->void:
	if not is_instance_valid(back):return
	var unit:=maxf(1.0,floorf(size.y/700.0))
	var canvas:=size/unit
	var small:=canvas.y<440 or canvas.x<640
	body.add_theme_constant_override("separation",3 if small else 8)
	for pic in [figure,object_art]: pic.custom_minimum_size=Vector2(76,58) if small else Vector2(112,90)
	if row_index==1:
		figure.custom_minimum_size=Vector2(84,64) if small else Vector2(168,128)
	for btn in group_buttons+people+[previous,following]:btn.custom_minimum_size.y=26 if small else 32
	panel.scale=Vector2.ONE*unit
	panel.size=Vector2(minf(650,canvas.x-16),0)
	var fit:=minf(unit,(size.y-14)/maxf(1.0,panel.size.y))
	panel.scale=Vector2.ONE*fit
	panel.position=((size-panel.size*fit)*0.5).round()
