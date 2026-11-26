## Boot scene. M0: shows the 256x224 test pattern so the exit check (256x224,
## whole-number scale, 60 fps) can be verified. `-- --boot-check` prints the
## display config + measured fps and quits (used by CI and manual checks).
extends Node2D

var _check := false
var _frames := 0
var _t0 := 0

func _ready() -> void:
	_check = "--boot-check" in OS.get_cmdline_user_args()
	_t0 = Time.get_ticks_usec()
	var w := get_window()
	print("BOOT viewport=%s stretch=%s scale_mode=%s window=%s engine=%s" % [
		get_viewport().get_visible_rect().size, w.content_scale_mode,
		w.content_scale_stretch, w.size, Engine.get_version_info().string])

func _process(_d: float) -> void:
	if not _check:
		return
	_frames += 1
	if _frames == 180:
		var secs := float(Time.get_ticks_usec() - _t0) / 1_000_000.0
		var w := get_window()
		var scale_x := float(w.size.x) / 256.0
		print("BOOT_CHECK frames=180 secs=%.2f fps=%.1f logic_frames=%d window=%s scale=%.2f max_fps=%d physics_ticks=%d" % [
			secs, 180.0 / secs, GameClock.frame, w.size, scale_x, Engine.max_fps,
			Engine.physics_ticks_per_second])
		get_tree().quit(0)
