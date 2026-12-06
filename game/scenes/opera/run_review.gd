extends HTTPRequest
## One short review per settlement. Never block the curtain call on inference.
const Connection := preload("res://scenes/teahouse/model_connection.gd")

func generate(note: String, moment: String, complete: bool, previous: String) -> String:
	var config := Connection.read_config()
	if not Connection.validation_error(config).is_empty(): return ""
	var profile := Connection.active(config)
	if str(profile.endpoint).is_empty(): return ""
	timeout = 25
	max_redirects = 0
	body_size_limit = 32768
	var key := ""
	for word in ["船灯","妖铃","九妹","鸳鸯诗","平安信","号旗","水旗","英台","木兰","锣鼓"]:
		if word in moment or word in note:
			key = word
			break
	var guide := "把素材改写成两句第一人称中文日记，保留具体动作和戏曲细节。像给朋友说话，限60字。只输出日记。"
	var actor := ""
	for name_in_scene in ["传令兵","山伯","英台"]:
		if moment.begins_with(name_in_scene):
			actor = name_in_scene
			guide += "第一句以“我看见%s”开头，保留人物原有动作。" % actor
			break
	if not complete: guide += "这局没有通关，只写眼前的事。"
	var facts := moment + "。舞台上，" + note if not moment.is_empty() else note
	for attempt in 3:
		var messages := [
			{"role":"system","content":guide},
			{"role":"user","content":"替小姑娘点亮兔灯。舞台上，锣鼓给亮相打记号"},
			{"role":"assistant","content":"我刚给小姑娘点亮兔灯，就听见一声锣。原来演员亮相那一瞬，锣鼓也在帮他数拍子！"},
			{"role":"user","content":facts}]
		var payload := {"model":profile.model,"temperature":0.65 + attempt*0.1,"max_tokens":120,"messages":messages}
		if request(profile.endpoint,profile.headers,HTTPClient.METHOD_POST,JSON.stringify(payload)) != OK: return ""
		var reply: Array = await request_completed
		if reply[0] != RESULT_SUCCESS or reply[1] != 200: return ""
		var words := extract(reply[3])
		words = words.trim_prefix("“").trim_suffix("”").trim_prefix('"').trim_suffix('"')
		# The second sentence comes from the same lesson as the curtain call.
		words = words.replace("！","。").replace("？","。").get_slice("。",0).strip_edges()
		if words.length() < 8 or words.length() > 36 or key not in words or "兔灯" in words or "象征" in words: continue
		if not actor.is_empty():
			var action := words.trim_prefix("我看见").trim_prefix("我看到").trim_prefix("我听见")
			if not action.begins_with(actor): continue
			if actor == "山伯" and "山伯的鸳鸯诗" in action: continue
		if not moment.is_empty():
			var extra := 0
			for ch in words:
				if ch not in moment and ch not in "我看见了把着的那在，刚又就帮一条": extra += 1
			if extra > 5: continue
		if "【" in words or "#" in words or "游戏经历：" in words or "看戏发现：" in words: continue
		if not complete and ("通关" in words or "全本收锣" in words): continue
		if words != previous.get_slice("。",0): return words + "。"
	return ""

static func extract(bytes: PackedByteArray) -> String:
	var obj: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not obj is Dictionary: return ""
	var choices: Variant = obj.get("choices")
	if not choices is Array or choices.is_empty() or not choices[0] is Dictionary: return ""
	var msg: Variant = choices[0].get("message")
	if not msg is Dictionary or not msg.get("content") is String: return ""
	return str(msg.content).strip_edges().replace("\n"," ").left(140)
