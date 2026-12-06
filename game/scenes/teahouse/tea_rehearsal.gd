extends Node3D

signal completed

enum Step { HIT, DODGE, DONE }

var step := Step.HIT
var player
var _mark_beat := -1
var _dodged := false
var _tried := false
var action_icon: StringName
var missed_beat := false

func _ready() -> void:
	$Gong.struck.connect(_ring)

func instruction() -> String:
	match step:
		Step.HIT:
			if player.box_open and player.rounds.is_empty():
				return _tip(&"box","匣里正在补石，听见高音再敲锣")
			if missed_beat:
				return _tip(&"gong","听梆子响，跟着这一拍再敲锣")
			return _tip(&"gong","对准铜锣，兔灯举起时点左键")
		Step.DODGE:
			if $StrikeLane.visible:
				return _tip(&"dodge","按住 A 或 D，再按空格躲开裂纹")
			return _tip(&"dodge","再等一次地纹发亮" if _tried else "锣声要震到脚边了，留意地上的裂纹")
	return ""

func _tip(icon: StringName, line: String) -> String:
	action_icon = icon
	return line

func on_feedback(kind: String) -> void:
	if step == Step.DODGE and $StrikeLane.visible and kind == "dodge":
		_dodged = true

func _ring(on_beat: bool, _charged: bool) -> void:
	if step != Step.HIT: return
	missed_beat = not on_beat
	if on_beat:
		step = Step.DODGE
		$Gong.collision_layer = 0
		$Gong/Bronze.frame = 1

func on_beat(index: int) -> void:
	if step != Step.DODGE:
		return
	var lane: Node3D = $StrikeLane
	if lane.visible:
		if index < _mark_beat + 2:
			return
		var lateral := lane.to_local(player.global_position).x
		lane.hide()
		if _dodged and absf(lateral) >= 0.8:
			step = Step.DONE
			completed.emit()
		else:
			_tried = true
	elif _mark_beat < 0 or index >= _mark_beat + 4:
		_mark_beat = index
		_dodged = false
		lane.position = Vector3(player.position.x, 0.045, player.position.z)
		lane.rotation.y = player.rotation.y
		lane.show()
