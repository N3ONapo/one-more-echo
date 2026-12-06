extends Node

signal line_requested(request_id: int, speaker: StringName, facts: Dictionary)
signal line_ready(text: String)
signal utterance_ready(speaker: StringName, text: String)
signal source_changed(label: String)

const Connection := preload("res://scenes/teahouse/model_connection.gd")
const DEFAULT_ENDPOINT := Connection.DEFAULT_ENDPOINT
const SYSTEM_TEXT := "为《又一声》润色当前角色的底稿，让角色亲口说一两句短话。从头到尾改写，开头的意思和末尾的托付都要说到。照底稿的人称、意图和事实说，线索原词必须保留。玩家说过的话是上句，待选答复还没发生。仅用此场提供的事实，不续写戏曲典故。只输出角色对白，不加姓名、引号和说明"
const VOICES := {
	&"ribbon_girl": "举兔子灯的小姑娘，说起她爹很亲昵",
	&"old_drummer": "渡口老鼓师，说话带着敲鼓的停顿，像跟熟客闲谈",
	&"liang": "书生梁山伯，温厚诚恳，先把对方的话听清楚",
	&"zhu": "祝英台，心思细，说起自己的打算很有主意",
	&"bai": "白素贞，语气沉静，愿意亲自担事",
	&"qing": "小青，说话明快，常常先问一句再拿主意",
	&"xu": "许仙，语气温和，问药、问人都细致",
	&"mulan": "花木兰，说话爽利，说到家人时会放轻声音",
	&"hua_father": "木兰的父亲，说话朴实，惦记家人的平安",
	&"flute":"韩湘子，用箫声和梨园拍子说话",
	&"fire_wheels":"哪吒，说话干脆，喜欢看人踏准往前冲的那一步",
	&"brocade":"织女，记得织物每一处磨损，说话温和",
	&"thunder":"雷公，嗓音响，格外留意锣鼓收在第几拍",
}
const STORY_TERMS := [
	"兔子灯", "红穗", "梁山伯", "祝英台", "白素贞", "小青", "许仙", "法海", "马文才",
	"梁兄", "祝贤弟", "白娘子", "雷峰塔", "断桥", "金山寺", "书院", "十八相送",
	"木兰", "花将军", "军帖", "军籍", "书签", "油纸伞", "织布梭", "木梭", "青竹灯", "杏花灯",
]
const CLUES := ["第三排", "红穗", "两颗", "书签", "油纸伞", "织布梭", "军帖", "青竹灯",
	"杏花灯", "两阵", "三阵", "四阵", "淹两道", "淹一道", "不伤气血", "数三拍", "亮两拍", "只睁一拍",
	"梁兄", "许官人", "小青", "英台", "官人", "白衣娘子"]
const INTENT := {
	"ask_for_father":"小姑娘请玩家去找她爹", "greet_again":"小姑娘认出玩家，问对方是不是也去戏台",
	"greet_after_reunion":"团聚以后再次碰见玩家", "show_mended_lantern":"小姑娘给玩家看修好的灯",
	"recognize_tassel_player_is_showing":"认出玩家拿给她看的穗子", "tie_tassel_back_on":"系好穗子，请玩家带话",
	"offer_lesson":"老鼓师想陪玩家练两拍", "offer_duet":"鼓师发出合奏邀请，等玩家答应",
	"offer_tassel":"鼓师问玩家愿不愿意捎红穗，还没交出去", "take_tassel":"玩家答应，鼓师此时把穗子交给玩家",
	"report":"鼓师此刻听玩家当面说已归还红穗",
}
var _sequence := 0
var _pending := 0
var _speaker: StringName
var _intent := ""
var _fallback := ""
var _clues := PackedStringArray()
var _player_options := PackedStringArray()
var _known_facts := ""
var _conversation := ""
var _last_choice := ""
var _heard := {}
var _endpoint := DEFAULT_ENDPOINT
var _model := Connection.DEFAULT_MODEL
var _request_headers := PackedStringArray()
var _profile_revision := -1
var _request: HTTPRequest
var _retry_after := 0

func _ready() -> void:
	_read_profile()

func _read_profile() -> void:
	var profile := Connection.active(Connection.read_config())
	_endpoint = profile.endpoint
	_model = profile.model
	_request_headers = profile.headers
	_profile_revision = Connection.revision
	_retry_after = 0

func request_line(speaker: StringName, facts: Dictionary, local_line: String) -> void:
	cancel()
	if _profile_revision != Connection.revision:
		_read_profile()
	_sequence += 1
	_pending = _sequence
	_speaker = speaker
	_intent = str(facts.get("story_intent", ""))
	_fallback = local_line
	var play := str(facts.get("play", facts.get("opera", "")))
	_conversation = play + "/" + String(speaker) if not play.is_empty() else ""
	_last_choice = str(facts.get("player_line", ""))
	_player_options = PackedStringArray(facts.get("choices", []))
	_clues = PackedStringArray(facts.get("required_clues", []))
	for clue in CLUES:
		if local_line.contains(clue) and not _clues.has(clue):
			_clues.append(clue)
	var context := PackedStringArray(["说话人：" + str(VOICES.get(speaker, speaker))])
	if facts.has("act"):
		context.append("本局第几折：" + str(facts.act))
	if not play.is_empty():
		context.append("当前戏名：" + play)
	if facts.has("place"):
		context.append("所在地点：" + str(facts.place))
	if facts.has("shown_stamp"):
		context.append("玩家摊开的戏簿记着：" + str(facts.shown_stamp))
	if not _intent.is_empty():
		context.append("这句的用意：" + str(INTENT.get(_intent, _intent)))
	for event in facts.get("memories", []):
		if event is Dictionary:
			if event.has("witnesses") and String(speaker) not in event.witnesses:
				continue
			if event.has("fact"):
				context.append("角色记得：" + str(event.fact))
		elif event is String:
			context.append("角色记得：" + event)
	for remembered: String in _heard.get(_conversation, []):
		context.append("本场此前：" + remembered)
	if not _last_choice.is_empty():
		context.append("玩家刚说或选择：" + _last_choice)
	_known_facts = "\n".join(context) + "\n" + local_line
	if not _clues.is_empty():
		context.append("要说出的线索原词：" + "、".join(_clues))
	context.append("底稿：" + local_line.replace("\n", "　"))
	var reunion := bool(facts.get("reunion", false))
	# A custom provider, including a board adapter, can implement the same port
	if line_requested.has_connections():
		line_ready.emit("…")
		line_requested.emit(_pending, speaker, facts.duplicate(true))
		if _pending:
			get_tree().create_timer(8.5 if reunion else 6.0).timeout.connect(_use_local.bind(_pending))
		return
	if _endpoint.is_empty() or Time.get_ticks_msec() < _retry_after:
		_use_local(_pending)
		return
	_request = HTTPRequest.new()
	add_child(_request)
	# A reunion already displays its written line. Give a cold local model time to
	# phrase it while the player is reading; leaving the conversation cancels it.
	_request.timeout = 8.5 if reunion else 3.5
	_request.body_size_limit = 32768
	_request.max_redirects = 0
	_request.request_completed.connect(_received.bind(_pending), CONNECT_ONE_SHOT)
	var directions := SYSTEM_TEXT
	if not _player_options.is_empty():
		directions += "\n界面将在角色说完后显示玩家按钮 " + JSON.stringify(_player_options) + "。请勿朗读这些按钮"
	var body := {"model":_model, "messages":[{"role":"system", "content":directions},
		{"role":"user", "content":"说话人：守门人\n玩家刚说：什么时候能进门？\n要说出的线索原词：铃\n底稿：等我听见铃响，我会给你开门　到时请把那盏灯留下来"},
		{"role":"assistant", "content":"等铃一响，我就给你开门，记得把灯留下呀"},
		{"role":"user", "content":"\n".join(context)}], "temperature":0.35, "max_tokens":80, "stream":false}
	line_ready.emit("…")
	var err := _request.request(_endpoint, _request_headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_failed(_pending)

func _received(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray, token: int) -> void:
	if token != _pending:
		return
	if result != HTTPRequest.RESULT_SUCCESS or status < 200 or status >= 300:
		_failed(token)
		return
	var parsed: Variant = JSON.parse_string(data.get_string_from_utf8())
	if parsed is Dictionary:
		var choices: Variant = parsed.get("choices")
		if choices is Array and not choices.is_empty() and choices[0] is Dictionary:
			var message: Variant = choices[0].get("message")
			if message is Dictionary and message.get("content") is String:
				if submit_line(token, message.content):
					return
	_use_local(token)

func _failed(token: int) -> void:
	_retry_after = Time.get_ticks_msec() + 3000
	_use_local(token)

func _use_local(token: int) -> void:
	if token == _pending and token != 0:
		_deliver(_fallback, "戏本原词")

func submit_line(token: int, text: String) -> bool:
	if token != _pending or token == 0:
		return false
	var answer := text.strip_edges().trim_prefix("“").trim_suffix("”").strip_edges()
	if answer.is_empty() or answer.length() > 72 or answer.contains("<") or answer.contains("【") or answer.contains("```") or answer.contains("："):
		return false
	for term in STORY_TERMS:
		if answer.contains(term) and not _known_facts.contains(term):
			return false
		if _fallback.count(term) == 1 and answer.count(term) > 1:
			return false
	for option in _player_options:
		var words := option.trim_suffix("？").trim_suffix("！")
		if words.length() >= 4 and answer.contains(words) and not _fallback.contains(words):
			return false
	if _fallback.contains("替我") or _fallback.contains("帮我") or _fallback.contains("劳你"):
		if not (answer.contains("帮") or answer.contains("替") or answer.contains("劳") or answer.contains("捎") or answer.contains("带") or answer.contains("托") or answer.contains("请")):
			return false
	if _speaker == &"ribbon_girl" and (answer.contains("我也去戏台吗") or answer.contains("我能帮你") or answer.contains("你爹")):
		return false
	if _intent == "ask_for_father" and not (answer.contains("爹") or answer.contains("爸爸")):
		return false
	if _fallback.contains("兔子灯") and answer.contains("举") and not answer.contains("灯"):
		return false
	if _fallback.contains("腾只手躲一下") and not (answer.contains("躲") or answer.contains("闪") or answer.contains("让开")):
		return false
	for clue in _clues:
		if not answer.contains(clue) or answer.count(clue) > maxi(1,_fallback.count(clue)):
			return false
	# Reject empty reasoning-only responses and untranslated output
	var has_chinese := false
	for i in answer.length():
		var c := answer.unicode_at(i)
		if c >= 0x3400 and c <= 0x9fff:
			has_chinese = true
			break
	answer = answer.replace("。", "\n").replace(".", "").strip_edges()
	if not has_chinese or answer.count("\n") > 1:
		return false
	var source := "本地 AI" if Connection.is_loopback(_endpoint) else "API 模型"
	_deliver(answer, "外接对白" if line_requested.has_connections() else source)
	return true

func _deliver(text: String, source: String) -> void:
	var speaker := _speaker
	if not _conversation.is_empty():
		var turns: Array = _heard.get(_conversation, [])
		var line := "我说过“" + text.replace("\n", "，") + "”"
		if not _last_choice.is_empty():
			line = "玩家当时选了“" + _last_choice + "”，" + line
		if not turns.has(line):
			turns.append(line)
			if turns.size() > 3:
				turns.pop_front()
		_heard[_conversation] = turns
	cancel()
	line_ready.emit(text)
	source_changed.emit(source)
	utterance_ready.emit(speaker, text)
	get_tree().call_group("npc_voice_outputs", "speak_npc_line", speaker, text)

func cancel() -> void:
	_pending = 0
	source_changed.emit("")
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.queue_free()
		_request = null
