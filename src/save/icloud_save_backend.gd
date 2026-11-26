## iCloud backend (cloud sync, iCloud first: Brad 2026-11-25). NOT IMPLEMENTED (M1+).
## Godot 4.7 has no built-in iCloud API; needs an iOS plugin (NSUbiquitousKeyValueStore is
## too small; use the ubiquity container / NSFileCoordinator) built on the Mac path, which
## is blocked on M0-07/M0-07b. Same interface as LocalSaveBackend; conflicts go through
## SaveConflict and the player picker, never silent overwrite.
class_name ICloudSaveBackend
extends SaveBackend

func available() -> bool:
	return false
