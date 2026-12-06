extends Node

const RIVER_MUSIC := preload("res://audio/music/loom_home.ogg")
const FIGHT_MUSIC := preload("res://audio/music/mulan_march.ogg")
const TITLE_MUSIC := preload("res://audio/music/butterfly_duet.ogg")
const SFX := {
	"box_open": preload("res://audio/sfx/box_open.wav"),
	"box_closed": preload("res://audio/sfx/box_close.wav"),
	"loaded": preload("res://audio/sfx/stone_load.wav"),
	"shot": preload("res://audio/sfx/throw_swish.wav"),
	"hit": preload("res://audio/sfx/stone_hit.wav"),
	"bright": preload("res://audio/sfx/bright_chime.wav"),
}
const FIGHT_BAR := 4.0 * 60.0 / 100.0
var voices := {}
var quiet := AudioStreamPlayer.new()
var title_theme := AudioStreamPlayer.new()
var title_fade: Tween
var battle := AudioStreamPlayer.new()
var waiting_for_beat := false
var next_bar := 0.0
var quiet_fade: Tween

func _ready() -> void:
	quiet.stream = RIVER_MUSIC
	quiet.volume_db = -15.0
	add_child(quiet)
	battle.stream = FIGHT_MUSIC
	battle.volume_db = -16.0
	add_child(battle)
	# 标题页自己的一首，循环；结尾已做淡出，接回开头不会有爆音
	title_theme.stream = TITLE_MUSIC
	title_theme.volume_db = -80.0
	add_child(title_theme)
	title_theme.finished.connect(func(): if title_theme.volume_db > -70.0: title_theme.play())
	var levels := {"box_open":-12, "box_closed":-10, "loaded":-8, "shot":-10, "hit":-9, "bright":-15}
	for key in SFX:
		var voice := AudioStreamPlayer.new()
		voice.stream = SFX[key]
		voice.volume_db = levels[key]
		voice.max_polyphony = 2
		add_child(voice)
		voices[key] = voice
	_add_tone("downbeat", 136, 0.20, 9.0, 0.35)
	_add_tone("beat", 460, 0.085, 15.0, 0.27)
	_add_tone("last_shot", 175, 0.21, 7.5, 0.33)
	_add_tone("reload_ready", 880, 0.25, 7.0, 0.29)
	_add_tone("hurt", 83, 0.20, 8.0, 0.25)
	_add_tone("bronze", 146.83, 1.1, 5.2, 0.19)

func _add_tone(key: String, hz: float, duration: float, decay: float, volume: float) -> void:
	const RATE := 22050
	var frames := roundi(RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / RATE
		var angle := TAU * hz * t
		var envelope := minf(t * 1400, 1) * exp(-decay * t / (duration * 5))
		envelope *= clampf((duration - t) / 0.012, 0, 1)
		var sample := (sin(angle) + sin(angle * 2.72) * 0.34 + sin(angle * 4.08) * 0.14) * envelope
		data.encode_s16(i * 2, roundi(sample * volume * 22000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.max_polyphony = 3
	add_child(voice)
	voices[key] = voice

func begin_room() -> void:
	# Rooms reset their beat clocks. Continue at a bar boundary of the same score
	if battle.playing:
		next_bar = fposmod(ceilf(battle.get_playback_position() / FIGHT_BAR) * FIGHT_BAR, battle.stream.get_length())
	battle.stop()
	waiting_for_beat = false

func finish_for_desktop() -> void:
	var had_playback := false
	for voice in get_children():
		if voice is AudioStreamPlayer and voice.has_stream_playback():
			voice.stream_paused = false
			voice.stop()
			had_playback = true
	if had_playback:
		# The mixer consumes the stop command, then releases the previous playback buffer.
		var next_mix := maxf(0.0,AudioServer.get_time_to_next_mix())
		var mix_period := next_mix + maxf(0.0,AudioServer.get_time_since_last_mix())
		await get_tree().create_timer(next_mix + mix_period,true,false,true).timeout

func set_context(mode: String, combat: bool) -> void:
	if mode == "paused":
		quiet.stream_paused = true
		battle.stream_paused = true
		title_theme.stream_paused = true
		return
	quiet.stream_paused = false
	battle.stream_paused = false
	title_theme.stream_paused = false
	if mode == "intro":
		quiet.stop()
		battle.stop()
		waiting_for_beat = false
		_fade_title_theme(true)
		return
	_fade_title_theme(false)
	if mode in ["curtain_wait", "complete", "failed", "opening", "classroom"]:
		quiet.stop()
		battle.stop()
		waiting_for_beat = false
		return
	if combat and mode == "playing":
		quiet.stop()
		waiting_for_beat = not battle.playing
		return
	battle.stop()
	waiting_for_beat = false
	var target := -22.0 if mode == "dialogue" else -15.0
	if quiet_fade:
		quiet_fade.kill()
	if not quiet.playing:
		quiet.volume_db = -38.0
		quiet.play()
	quiet_fade = create_tween()
	quiet_fade.tween_property(quiet, "volume_db", target, 0.28)

## 标题进入时淡入新曲，离开标题（选存档、开场演出）时淡出，不抢后面的音乐
func _fade_title_theme(on: bool) -> void:
	if title_fade:
		title_fade.kill()
	if on:
		if not title_theme.playing:
			title_theme.volume_db = -60.0
			title_theme.play()
		title_fade = create_tween()
		title_fade.tween_property(title_theme, "volume_db", -13.0, 2.4).set_trans(Tween.TRANS_SINE)
	elif title_theme.playing:
		title_fade = create_tween()
		title_fade.tween_property(title_theme, "volume_db", -60.0, 1.1)
		title_fade.tween_callback(func():
			title_theme.stop()
			title_theme.volume_db = -80.0)

func play_beat(index: int) -> void:
	var downbeat := index % 4 == 1
	if waiting_for_beat and downbeat:
		battle.play(next_bar)
		waiting_for_beat = false
	voices["downbeat" if downbeat else "beat"].play()

func play_feedback(kind: String) -> void:
	match kind:
		"beat_loaded":
			voices["loaded"].play()
			voices["bright"].play()
		"beat_hit":
			voices["hit"].play()
			voices["bright"].play()
		"complete", "water_step", "echo", "charm":
			voices["bright"].play()
		"curtain":
			voices["bronze"].play()
		_:
			if voices.has(kind):
				voices[kind].play()
