extends AudioStreamPlayer
## Play above the performance so a skip can remove the picture while its cue fades.
signal silenced

const MUSIC := preload("res://audio/music/white_lake.ogg")
const SKIP_FADE := 0.16
var fade: Tween
var released := false

static func start_for(performance: Node, output_bus: StringName = &"Master"):
	var score = new()
	score.name = "OpeningScore"
	score.stream = MUSIC
	score.bus = output_bus
	performance.get_tree().root.add_child(score)
	performance.tree_exiting.connect(score.fade_out, CONNECT_ONE_SHOT)
	score.finished.connect(score._release, CONNECT_ONE_SHOT)
	score.play()
	return score

func fade_out(seconds: float = SKIP_FADE) -> void:
	if released: return
	if seconds <= 0.0 or not playing:
		_release()
	elif not fade:
		fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade.tween_property(self, "volume_db", -72.0, seconds)
		fade.tween_callback(_release)

func _release() -> void:
	if released: return
	released = true
	stop()
	silenced.emit()
	queue_free()
