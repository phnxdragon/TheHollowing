## Autoload: save backend (Pass 11 §5). M0 STUB — interface only.
## M0 task 3 implements: unlimited manual slots, suspend save (written on quit /
## background / kill, deleted on load), versioned JSON + checksum, atomic writes
## (temp + rename), cloud-ready header, separate non-synced settings file,
## room for the PENDING mid-dungeon checkpoint (D-24).
extends Node

const FORMAT_VERSION := 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		write_suspend()

func write_suspend() -> void:
	pass  # TODO(M0-3)

func has_suspend() -> bool:
	return false  # TODO(M0-3)
