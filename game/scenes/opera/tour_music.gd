extends "res://scenes/teahouse/tea_sound.gd"
## The stage manager changes the score with the actors; both players share one tempo grid.
const MUSIC := {
	&"river": RIVER_MUSIC,
	&"duet": preload("res://audio/music/butterfly_duet.ogg"),
	&"lake": preload("res://audio/music/white_lake.ogg"),
	&"tide": preload("res://audio/music/white_tide.ogg"),
	&"loom": preload("res://audio/music/loom_home.ogg"),
	&"march": preload("res://audio/music/mulan_march.ogg"),
}
var current_key: StringName
var lead: AudioStreamPlayer
var fade: Tween
var volume_fade: Tween
var context := "travel"
@onready var clock = get_parent().get_node("BeatClock")

func begin_room() -> void:
	waiting_for_beat = false

func _target_db() -> float:
	if context in ["dialogue","bill_intro","act_end","interlude","credits","epilogue"]:
		return -19.0
	return -15.0 if current_key == &"river" else -9.0

func _offset(stream: AudioStream) -> float:
	return fposmod(clock.elapsed - clock.period(), stream.get_length())

func score(key: StringName) -> void:
	if key == current_key:
		return
	current_key = key
	if fade: fade.kill()
	if volume_fade: volume_fade.kill()
	var previous := lead
	lead = battle if lead == quiet else quiet
	lead.stop()
	lead.stream = MUSIC[key]
	lead.volume_db = -45.0
	lead.play(_offset(lead.stream) if key != &"river" else 0.0)
	volume_fade = create_tween()
	volume_fade.tween_property(lead,"volume_db",_target_db(),0.32)
	if previous:
		fade = create_tween()
		fade.tween_property(previous,"volume_db",-48.0,0.30)
		fade.tween_callback(previous.stop)

func set_context(value: String, _combat: bool) -> void:
	var was := context
	context = value
	if not lead: return
	if value == "paused":
		quiet.stream_paused = true
		battle.stream_paused = true
		return
	quiet.stream_paused = false
	battle.stream_paused = false
	if value in ["failed","classroom"]:
		if fade: fade.kill()
		if volume_fade: volume_fade.kill()
		quiet.stop()
		battle.stop()
		return
	if value == "playing" and was != "playing" and current_key != &"river" and lead.playing:
		lead.seek(_offset(lead.stream))
	if volume_fade: volume_fade.kill()
	volume_fade = create_tween()
	volume_fade.tween_property(lead,"volume_db",_target_db(),0.22)

func play_beat(index: int) -> void:
	voices["downbeat" if index % 4 == 1 else "beat"].play()
