extends HTTPRequest
## The player carries one locked score from the lamp market to the riverside stage.
const Connection := preload("res://scenes/teahouse/model_connection.gd")
const TITLES := {"rest":"顺灯留拍", "alternate":"两岸轮灯", "echo":"隔岸应拍"}
const CODES := {"Rest":"rest", "Alternate":"alternate", "Echo":"echo"}
const PATH_CODES := {"Bridge":"bridge", "Walkway":"quay"}
const PATH_NAMES := {"bridge":"正中便桥", "quay":"右棚绕行"}
const DIRECTIONS := 'You are an adaptive game level designer. Pick the next stage from six combinations. Lamp practice: Rest for low aim/timing, Alternate for mixed, Echo for strong aim AND timing. Crossing: Bridge assists players who never dodged or took hits; Walkway for those who already dodged without harm. Choose lamp using aim/timing, and route using dodge/hit counts independently. Reply ONLY with JSON like {"lamp":"Rest","route":"Walkway"}.'
const EXAMPLES := [
	["Aim 29%, rhythm 21%. Movement: never dodged once, unhurt.", {"lamp":"Rest","route":"Bridge"}],
	["Aim 29%, rhythm 21%. Movement: practiced the combat dodge, unhurt.", {"lamp":"Rest","route":"Walkway"}],
	["Aim 75%, rhythm 50%. Movement: practiced the combat dodge, unhurt.", {"lamp":"Alternate","route":"Walkway"}],
	["Aim 75%, rhythm 50%. Movement: practiced the combat dodge, took damage.", {"lamp":"Alternate","route":"Bridge"}],
	["Aim 99%, rhythm 99%. Movement: never dodged once, unhurt.", {"lamp":"Echo","route":"Bridge"}],
	["Aim 99%, rhythm 99%. Movement: practiced the combat dodge, unhurt.", {"lamp":"Echo","route":"Walkway"}],
]

var endpoint := Connection.DEFAULT_ENDPOINT
var model := Connection.DEFAULT_MODEL
var request_headers := PackedStringArray()
var result := {}

func _ready() -> void:
	var profile := Connection.active(Connection.read_config())
	endpoint = profile.endpoint
	model = profile.model
	request_headers = profile.headers
	max_redirects = 0
	timeout = 5.0
	body_size_limit = 16384
	request_completed.connect(_received)

static func empty_stats() -> Dictionary:
	return {"shots":0, "timed_shots":0, "misses":0, "hurts":0, "bright_loads":0, "plain_loads":0, "dodges":0}

static func rule_score(stats: Dictionary) -> String:
	if stats.hurts > 0:
		return "rest"
	if stats.bright_loads >= 2 and stats.plain_loads == 0:
		return "echo"
	return "alternate"

static func rule_plan(stats: Dictionary) -> Dictionary:
	return {"id":rule_score(stats), "route":"bridge" if stats.hurts > 0 else "quay",
		"source":"rule", "route_source":"rule", "stats":stats.duplicate()}

static func lamp_positions(id: String, side: float) -> Array[Vector3]:
	var far_x := -2.25
	if id == "rest":
		far_x = 1.25
	elif id == "echo":
		far_x = -3.65
	return [Vector3(side * 2.55, 2.4, -2.7), Vector3(side * far_x, 2.6, -5.4)]

static func restored(record: Variant) -> Dictionary:
	if not record is Dictionary or not TITLES.has(record.get("id")) or record.get("source") not in ["model", "rule"]:
		return {}
	var stats := empty_stats()
	if record.get("stats") is Dictionary:
		for key: String in stats:
			if record.stats.get(key) is int:
				stats[key] = clampi(record.stats[key], 0, 100000)
	# Legacy performances already had the right-hand quay. Keep that saved geometry.
	var route: String = record.get("route", "quay") if PATH_NAMES.has(record.get("route")) else "quay"
	var route_source := "model" if record.get("route_source") == "model" and record.source == "model" and PATH_NAMES.has(record.get("route")) else "rule"
	return {"id":str(record.id), "route":route, "route_source":route_source, "source":str(record.source),
		"stats":stats, "local":record.get("local", false) == true}

static func market_note(stats: Dictionary) -> String:
	if stats.hurts > 0:
		return "灯市受伤 %d 次" % stats.hurts
	if stats.misses > 0:
		return "灯市脱靶 %d 次" % stats.misses
	if stats.shots > 0:
		return "灯市 %d/%d 发合拍" % [stats.timed_shots, stats.shots]
	return ""

func prepare(stats: Dictionary) -> void:
	cancel_request()
	result = rule_plan(stats)
	if endpoint.is_empty():
		return
	var denominator := maxi(1, stats.shots)
	var accuracy := roundi(100.0 * (stats.shots - stats.misses) / denominator)
	var timing := roundi(100.0 * stats.timed_shots / denominator)
	var movement := "never dodged once" if stats.get("dodges", 0) == 0 else "practiced the combat dodge"
	var damage := "took damage" if stats.hurts > 0 else "unhurt"
	var summary := "Aim %d%%, rhythm %d%%. Movement: %s, %s." % [accuracy, timing, movement, damage]
	var messages := [{"role":"system", "content":DIRECTIONS}]
	for example: Array in EXAMPLES:
		messages.append({"role":"user", "content":example[0]})
		messages.append({"role":"assistant", "content":JSON.stringify(example[1])})
	messages.append({"role":"user", "content":summary})
	var body := {"model":model, "messages":messages,
		"temperature":0, "max_tokens":30, "stream":false}
	request(endpoint, request_headers, HTTPClient.METHOD_POST, JSON.stringify(body))

func _received(status: int, http_code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	if result.is_empty() or status != RESULT_SUCCESS or http_code != 200:
		return
	var json := JSON.new()
	if json.parse(data.get_string_from_utf8()) != OK:
		return
	var document: Variant = json.data
	if not document is Dictionary or not document.get("choices") is Array or document.choices.is_empty():
		return
	var choice: Variant = document.choices[0]
	if not choice is Dictionary or not choice.get("message") is Dictionary or not choice.message.get("content") is String:
		return
	var pair := JSON.new()
	if pair.parse(choice.message.content.strip_edges()) != OK or not pair.data is Dictionary:
		return
	var lamp: Variant = pair.data.get("lamp")
	var path: Variant = pair.data.get("route")
	if CODES.has(lamp) and PATH_CODES.has(path):
		result.id = CODES[lamp]
		result.route = PATH_CODES[path]
		result.source = "model"
		result.route_source = "model"
		result.local = Connection.is_loopback(endpoint)

func take_score() -> Dictionary:
	var selected := result
	discard()
	if selected.is_empty():
		return rule_plan(empty_stats())
	return selected

func discard() -> void:
	result = {}
	cancel_request()
