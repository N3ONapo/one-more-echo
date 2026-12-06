extends RefCounted
const Stamps := preload("res://scenes/campaign/troupe_achievements.gd")
## Original dialogue for the ferry troupe. Canonical opera roles keep their own eyewitness accounts.
const PATRONS := {&"flute":"韩湘子",&"fire_wheels":"哪吒",&"brocade":"织女",&"thunder":"雷公"}
const HELLO := {&"flute":"给箫声留一格", &"fire_wheels":"脚下生风，走！", &"brocade":"这道云锦，系紧了", &"thunder":"末石出手，听我的"}
const AGAIN := {&"flute":"上回那颗亮石，还记得么", &"fire_wheels":"又见面了，上回那一步真快", &"brocade":"上回那一击，锦上还有印", &"thunder":"我还记得你那颗失拍的末石"}
const FEEDBACK := {"flute_bonus":&"flute","wind_step":&"fire_wheels","brocade_guard":&"brocade","thunder_hit":&"thunder"}
const COURIER_ESCORTED := "传令兵亲手把平安信送进了接应棚"
const FLAG_FELLED := "东沟的号旗被击落，伤兵乘隙撤出了旗台"
# A player can show a stamp to someone who wasn't present. That character
# learns the fact from the book, without acquiring another actor's memories.
const STAMP_LINES := {
	"water_flag":{
		&"qing":"你认得水旗啦！下回锣一响，先看谁把浪掀起来。",
		&"bai":"你看懂了水旗。我们在台上翻一回旗，台下就能看见江上起浪。",
		&"xu":"原来那片浪是水旗演的。我盯着船，你倒看清了举旗人的手。",
		&"zhu":"这枚印讲的是水旗？一面旗能让人看见江水，我也想去听这折。",
		&"liang":"水旗演的是浪啊。下回看金山这出戏，我也要留心旗手。",
		&"mulan":"水旗一动，你就认出了浪。我领兵看令旗，你看戏也有好眼力。",
		&"hua_father":"小小一面水旗能演出大浪。来，指给我看看，是怎样起势的？",
		&"old_drummer":"认得水旗，就知道锣鼓催的是哪阵浪。下回坐近些，我敲给你听。",
		&"ribbon_girl":"水旗一翻就有浪？下次爹带我看戏，我也找找举旗的人。",
	},
	"fog_escort":{
		&"xu":"你替船家点亮了三盏船灯，若药船也遇上雾，我就照这法子领航。",
		&"bai":"这三盏船灯到你手里，成了船家认回家路的记号。",
		&"qing":"你把三盏船灯都点亮了！雾再浓，顺着灯也能靠岸。",
		&"liang":"三盏船灯一路引到岸边，送人走路，也得看看对方到家没有。",
	},
	"river_echo":{
		&"old_drummer":"近灯先落，远灯应声。你这手接拍，我敢让你领一回锣！",
		&"mulan":"近灯先落，远灯才应。打军鼓也讲究这一下先后！",
		&"liang":"近灯一句，远灯一句。原来你把两岸的灯打成了对句。",
		&"zhu":"近灯才问，远灯就答。这一来一往，倒像我同梁兄唱对句。",
		&"qing":"先收近灯，再等远灯开口。手倒挺稳，下次来和我对一拍！",
	},
	"river_lamp":{
		&"liang":"戏簿上有两盏吊灯。你清开了路，我们送行就能走远一点。",
		&"zhu":"你放下两盏吊灯才打开路？梁兄爱看风景，走这条路可得跟紧我。",
		&"bai":"你替戏班清开了吊灯下的路，今晚大家能平安过棚了。",
		&"qing":"两盏吊灯都落了！给我说说，你先敲的是哪一盏？",
		&"xu":"吊灯下的路通了，我这筐药材就能送过河去。",
		&"mulan":"你敢站到吊灯下替人开路，护送军信也用得上这份胆量。",
		&"hua_father":"你清开了吊灯下的路，孩子们这趟归家，我便放了心。",
		&"old_drummer":"戏簿上这对吊灯我认得。路通了，今晚戏班能按时上场！",
		&"ribbon_girl":"原来是你把吊灯放下来的！我提着兔子灯也能从棚下过啦。",
	}
}
const STAMP_CLUES := {"water_flag":["水旗"], "fog_escort":["船灯"], "river_echo":["近灯","远灯"], "river_lamp":["吊灯"]}

static func stamp_for(speaker: StringName, earned: PackedStringArray, after := "") -> String:
	var seen := after.is_empty()
	for id: String in STAMP_LINES:
		if seen and id in earned and STAMP_LINES[id].has(speaker):
			return id
		if id == after: seen = true
	return ""
const FIRST := {
	&"flute":"你听，我用箫起个板。下回装石时，给这一声留一格",
	&"fire_wheels":"这匣子四个格，你可别只顾低头数。来，试试我的脚程",
	&"brocade":"你袖口的线都磨开了。让我替你缝一道，登台好挡一下",
	&"thunder":"带着四格木匣的就是你？好，最后那颗石头交给我听",
}
const USED := {
	&"flute":"记得上回吗？你合拍装石，我替你多添了一颗亮石",
	&"fire_wheels":"上次你迎头闪开，我的风火轮替你提早转回来了",
	&"brocade":"上回我那道云锦替你挡过一击。看，线头还在这儿",
	&"thunder":"你那回末石出了拍，我替你接住了。今天还敢敲么",
}
const EPILOGUE := {
	&"liang_zhu": ["山伯把合读的诗抄了两份。长亭的石几上，给英台留着一份","英台把当面读过的信折回袖中。山伯这回亲口约她再会"],
	&"white_snake":["小青在渡口挂起三盏船灯。从此起雾，船家也认得回去的路","许仙收起两枚哑铃，挂在药铺门边。风再起时，他先去看船家"],
	&"mulan":["落队的传令兵敲响花家门环。花父添了一双筷子，请他讲归途","木兰把解围的军报放在织机旁。花父一听那两下，认出了女儿"],
}

static func greeting_from_memory(speaker: StringName, fact: String) -> String:
	if speaker == &"mulan":
		match fact:
			COURIER_ESCORTED: return "上回你一路护着传令兵，他才把那封平安信送进接应棚"
			FLAG_FELLED: return "上回你打落东沟的号旗，我看着伤兵趁机撤了下来"
	return "我记得上回，" + fact

static func patron_line(id: StringName, used: int, visits: int) -> String:
	if used > 0: return USED[id]
	if visits > 1: return "上回你也抽过我的签。这次上场，再听一遍这招"
	return FIRST[id]

static func epilogue(bill) -> String:
	var lines := PackedStringArray()
	for id in bill.order:
		var key := String(id)
		var branch := str(bill.cadences.get(key,""))
		if bill.witness_ids.get(key,PackedStringArray()).is_empty() or branch.is_empty(): continue
		lines.append(EPILOGUE[id][0 if branch == "together" else 1])
	return "\n".join(lines) if not lines.is_empty() else "姑娘提起兔子灯，陪最后一位看客走过跳板"
