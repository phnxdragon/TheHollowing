## Pure fixed-step accumulator (60 Hz, Pass 11 §2). Integer math only, no node deps.
## Accumulates microseconds scaled by tick rate so 1/60 s never rounds.
class_name FixedStep
extends RefCounted

const TICKS_PER_SECOND := 60
const USEC := 1_000_000

var _acc: int = 0
var frame: int = 0

## Feed elapsed real time; returns how many logic ticks to run now.
func advance_usec(elapsed_usec: int, max_ticks: int = 8) -> int:
	_acc += elapsed_usec * TICKS_PER_SECOND
	var ticks := _acc / USEC
	_acc -= ticks * USEC
	if ticks > max_ticks:
		ticks = max_ticks
		_acc = 0
	frame += ticks
	return ticks
