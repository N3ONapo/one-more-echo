extends Node

signal beat(index: int)

@export_range(50, 180) var bpm: int = 100
@export_range(0.03, 0.18) var timing_window: float = 0.105

var running := false
var elapsed := 0.0
var index := 0

func period() -> float:
	return 60.0 / bpm

func phase() -> float:
	return fposmod(elapsed, period()) / period()

func beat_slot() -> int:
	return roundi(elapsed / period())

func is_on_beat() -> bool:
	return absf(elapsed - beat_slot() * period()) <= timing_window

func _physics_process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	var next := floori(elapsed / period())
	if next != index:
		index = next
		beat.emit(index)
