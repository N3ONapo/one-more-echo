extends RefCounted
## Shared by the live curtain call and the take-home playbill.
const Bill := preload("res://scenes/opera/opera_bill.gd")
const MOMENTS := {
	&"practice": [[&"box", "合上木匣，先听姑娘敲的拍子"], [&"stone", "再用手接一拍：声音有了轻重，动作就有了起落"], [&"gong", "听戏时也试试：演员迈步，锣鼓怎样跟上？"]],
	&"liang_zhu": [[&"classmates", "英台指着水里的鸳鸯，偏不说自己"], [&"pavilion", "越剧《十八相送》里，她借眼前景物向山伯说心事"], [&"liang_zhu", "再听一遍：嘴上说的是谁，心里想的又是谁？"]],
	&"white_snake": [[&"white_snake", "台上没有真水，浪头从哪里来？"], [&"water_flag", "看执旗人的手：水旗一翻，金山就起了浪"], [&"white_snake", "京剧《白蛇传》用水旗演水势，看的不只是一面旗"]],
	&"mulan": [[&"warrior", "军报到了，木兰得赶路"], [&"loom", "回到家，再把那句「爹」轻轻叫一声"], [&"mulan", "这折豫剧《花木兰》，试着从同一个人的两种语气听出身份的变化"]],
	&"town": [[&"gong", "先别看台口，听这一声锣"], [&"gong", "戏曲锣鼓不只伴奏，也给台上的动作打记号"], [&"boat", "下一次亮相，留心脚步和锣点在哪一刻碰上"]],
}
const NOTES := {&"liang_zhu":"越剧《十八相送》：英台借景说心事", &"white_snake":"京剧《白蛇传》：水旗翻出金山浪", &"mulan":"豫剧《花木兰》：从语气听人物身份", &"town":"听锣鼓：一声锣也能给动作打记号"}

# Keep stagecraft separate from fictional route events, even while the model is offline.
const LESSONS := {
	&"white_snake": "京剧《白蛇传》里，演员翻动水旗，旗面一起一伏，就演出了江浪。",
	&"liang_zhu": "越剧《十八相送》里，英台唱的是成双的鸳鸯，暗指的却是自己和山伯。这叫借景传情。",
	&"mulan": "听豫剧《花木兰》，军中传令和回家喊爹，语气一变，就能听出将士和女儿两重身份。",
	&"town": "戏曲里，锣鼓能给动作提示。看演员亮相，留心那一声锣和定住的身段怎样合拍。",
}

static func tour(bill: Bill, won: bool, gain: int) -> String:
	var where := "全本收锣" if won else ("止步《%s》" % Bill.TITLES[bill.order[bill.done]] if bill.engaged else "戏船歇演")
	var lines := PackedStringArray(["《又一声》我的戏单 · " + where, "%s场｜收折 %d/3｜喝彩 +%d" % [Bill.DIFFICULTIES[bill.difficulty],bill.done,gain]])
	if bill.played_market: lines.append("序场 · 河口夜市已收锣")
	for i in bill.done:
		lines.append("第%d折　%s" % [i+1, NOTES[bill.order[i]]])
	if bill.done == 0: lines.append("看戏小记　" + str(NOTES[bill.order[0] if bill.engaged else &"town"]))
	return "\n".join(lines)
