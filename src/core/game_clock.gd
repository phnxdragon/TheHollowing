## Autoload: fixed 60 Hz logic clock. Logic runs in _physics_process (ticks=60).
## Stub for M0: counts logic frames; systems subscribe to `tick`.
extends Node

signal tick(frame: int)

var frame: int = 0

func _physics_process(_delta: float) -> void:
	frame += 1
	tick.emit(frame)
