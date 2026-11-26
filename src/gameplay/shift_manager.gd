extends Node
## Owns the shift clock and emits state transitions. Rendering and HUD read
## `time_left`; the orchestrator decides what happens when the clock ends.

signal warning
signal finished

var duration := 240.0
var time_left := 0.0
var running := false
var _warned := false


func begin(seconds: float) -> void:
	duration = seconds
	time_left = seconds
	running = true
	_warned = false


func stop() -> void:
	running = false


func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left < 30.0 and not _warned:
		_warned = true
		warning.emit()
	if time_left <= 0.0:
		running = false
		finished.emit()
