## Boot scene. M0: shows the 256x224 test pattern through the custom whole-number
## display (src/display/game_display.gd, Pass 11 §2).
## `-- --boot-check` prints display config + measured fps and quits (CI + Windows
## smoke test). Optional: `--boot-report=<path>` also writes the report to a file,
## `--screenshot=<path>` saves a PNG of the window (skipped when headless).
extends Node

var _check := false
var _frames := 0
var _t0 := 0
var _report := ""
var _shot := ""
var _world_shot := ""
var _demo: Node
var session: PlaySession
var force_map := ""    # playtests set this before add_child to skip naming

@onready var display: GameDisplay = $Display

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_check = "--boot-check" in args
	if "--dusk-palette-check" in args:
		_run_dusk_palette_check()
		return
	for a in args:
		if a.begins_with("--boot-report="):
			_report = a.trim_prefix("--boot-report=")
		elif a.begins_with("--screenshot="):
			_shot = a.trim_prefix("--screenshot=")
		elif a.begins_with("--world-shot="):
			_world_shot = a.trim_prefix("--world-shot=")
		elif a.begins_with("--demo="):
			_start_demo(a.trim_prefix("--demo="))
	_t0 = Time.get_ticks_usec()
	# Touch layer: always on mobile and phone browsers (web_android / web_ios); on PC with
	# `--touch-ui[=field|menu|text]` (mouse = touch).
	var touch_arg := ""
	for a in args:
		if a.begins_with("--touch-ui"):
			touch_arg = a
	if touch_arg != "" or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		var t := TouchLayer.new()
		t.name = "TouchLayer"
		display.add_child(t)
		t.attach(display)
		var m := touch_arg.trim_prefix("--touch-ui").trim_prefix("=")
		if m == "menu":
			t.set_mode(TouchLayer.Mode.MENU)
			t.set_items(PackedStringArray(["FIGHT", "SPELL", "CALL", "ITEM", "RUN"]))
		elif m == "text":
			t.set_mode(TouchLayer.Mode.TEXT)
	# First playable (default unless a dev demo or `--test-pattern` is asked for).
	if _demo == null and not ("--test-pattern" in args):
		var tp := display.world.get_node_or_null("TestPattern")
		if tp:
			tp.queue_free()
		session = PlaySession.new()
		session.name = "Session"
		add_child(session)
		var map_id := force_map
		if map_id == "":
			for a in args:
				if a.begins_with("--map="):
					map_id = a.trim_prefix("--map=")
		# --map= / force_map / --boot-check skip the SG-26 boot order (they must
		# not load a leftover shrine slot). A bare boot follows SG-26.
		if map_id != "" or _check:
			session.skip_boot_order = true
		if _check:
			var gs := get_node_or_null("/root/GameSave")
			if gs and gs.has_method("isolate_backend"):
				gs.isolate_backend("user://test_tmp/boot_check")
		session.start(display.world, display.get_node_or_null("TouchLayer"), 0, map_id)
	_emit("BOOT world=%s window=%s %s stretch=%d engine=%s os=%s renderer=%s" % [
		display.world.size, get_window().size, display.layout, get_window().content_scale_mode,
		Engine.get_version_info().string, OS.get_name(),
		RenderingServer.get_current_rendering_driver_name()])

func _process(_d: float) -> void:
	if not _check:
		return
	_frames += 1
	if _frames == 180:
		var secs := float(Time.get_ticks_usec() - _t0) / 1_000_000.0
		_emit("BOOT_CHECK frames=180 secs=%.2f fps=%.1f logic_frames=%d window=%s scale=x%d game_rect=%s max_fps=%d physics_ticks=%d" % [
			secs, 180.0 / secs, GameClock.frame, get_window().size, display.layout.scale,
			display.layout.game_rect, Engine.max_fps, Engine.physics_ticks_per_second])
		if _shot != "" and DisplayServer.get_name() != "headless":
			var img := get_viewport().get_texture().get_image()
			var err := img.save_png(_shot)
			_emit("BOOT_SCREENSHOT %s err=%d size=%s" % [_shot, err, img.get_size()])
		if _world_shot != "" and DisplayServer.get_name() != "headless":
			var wimg := display.world.get_texture().get_image()
			_emit("BOOT_WORLD_SHOT %s err=%d size=%s" % [_world_shot, wimg.save_png(_world_shot), wimg.get_size()])
		get_tree().quit(0)

## Exported-pck check (QC-053): load Tamar at dusk from the pack and confirm the
## remapped wall slot is dusty rose (160,112,120). Quits 0 on OK.
func _run_dusk_palette_check() -> void:
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend("user://test_tmp/dusk_palette_check")
	var path := "res://assets/art/palettes/kesh/tamar_town_dusk.hex"
	var err := FieldView.palette_hex_error(path)
	var sha := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	var rose := 0
	var pal_id := ""
	if err == "":
		var map := FieldMap.load_map("TAMAR_DEV")
		var m := FieldModel.new(map)
		m.flags = {"ch1_dusk": 1}
		var v := FieldView.new()
		add_child(v)
		v.setup(m)
		pal_id = v.tile_palette_id
		var src: TileSetAtlasSource = v.ground.tile_set.get_source(0) as TileSetAtlasSource
		var img := src.texture.get_image() if src and src.texture else null
		if img:
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a < 0.5:
						continue
					if int(round(c.r * 255.0)) == 160 and int(round(c.g * 255.0)) == 112 and int(round(c.b * 255.0)) == 120:
						rose += 1
	var want: String = String(FieldView.LOCKED_HEX.get(path, ""))
	var ok := err == "" and pal_id == "tamar_town_dusk" and rose > 0 and sha == want
	print("PCK_PALETTE_RENDER %s palette_id=%s sha=%s rose_pixels=%d err=%s" % ["OK" if ok else "FAIL", pal_id, sha, rose, err])
	get_tree().quit(0 if ok else 1)

## Dev demos (not gameplay): `--demo=text:<scene>[,<scene>...]` plays strings_en scenes in the
## text box; `--demo=naming` shows the naming grid.
func _start_demo(spec: String) -> void:
	if spec == "naming":
		var v := NamingView.new()
		v.model = NamingModel.new()
		display.world.add_child(v)
		_demo = v
	elif spec.begins_with("text:"):
		var r := TextRunner.new()
		display.world.add_child(r)
		r.play(TextBoxModel.scene_rows(Array(spec.trim_prefix("text:").split(","))), "EDRIC")
		r.model.shown = r.model.full_text().length()
		_demo = r

func _emit(line: String) -> void:
	print(line)
	if _report != "":
		var f := FileAccess.open(_report, FileAccess.READ_WRITE if FileAccess.file_exists(_report) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line(line)
