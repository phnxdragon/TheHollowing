## Cloud conflict rule (Pass 11 §5): a conflict is shown to the player (both slots, by
## playtime and location), never resolved by silent overwrite. Pure.
## last_synced = the slot's save_counter at the last successful sync on THIS device
## (kept in the non-synced settings file).
class_name SaveConflict
extends RefCounted

enum Result { SAME, TAKE_LOCAL, TAKE_REMOTE, ASK_PLAYER }

static func classify(local_hdr: Dictionary, remote_hdr: Dictionary, last_synced: int) -> Result:
	if local_hdr.is_empty():
		return Result.TAKE_REMOTE
	if remote_hdr.is_empty():
		return Result.TAKE_LOCAL
	var lc := int(local_hdr.save_counter)
	var rc := int(remote_hdr.save_counter)
	if lc == rc and local_hdr.device_id == remote_hdr.device_id and local_hdr.utc_timestamp == remote_hdr.utc_timestamp:
		return Result.SAME
	var local_moved := lc > last_synced
	var remote_moved := rc > last_synced
	if local_moved and remote_moved:
		return Result.ASK_PLAYER   # both devices saved since the last sync
	if remote_moved:
		return Result.TAKE_REMOTE
	if local_moved:
		return Result.TAKE_LOCAL
	return Result.ASK_PLAYER       # same counter, different content: never guess
