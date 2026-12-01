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
	if "--shrine-lineage-check" in args:
		_run_shrine_lineage_check()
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

## Exported-pck check (M1-35): save at the shrine with ch1_warden_won set, reboot
## from that slot, confirm the flag is on disk and [9,10] stays inert.
func _run_shrine_lineage_check() -> void:
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend("user://test_tmp/shrine_lineage")
	var world := Node2D.new()
	add_child(world)
	var s := PlaySession.new()
	s.audio_on = false
	s.suppress_quit = true
	world.add_child(s)
	s.start(world, null, 7, "night_road")
	s.event_flags["ch1_warden_won"] = 1
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_warden_down"] = 1
	_close_all_text(s)
	# Fire the shrine column as if Edric stepped onto x 40.
	var trig := {}
	if s.field_model != null:
		trig = s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags)
	if trig.is_empty():
		print("SHRINE_LINEAGE_CHECK FAIL no shrine trigger")
		get_tree().quit(1)
		return
	s._on_trigger(trig)
	_close_all_text(s)
	if s.text != null and s.text.model != null and s.text.is_modal():
		# First-save YES.
		if s.text.model.has_method("_pick"):
			s.text.model.choice_cursor = 0
			s.text.model._pick()
		s._on_text_done(s.text.model.choices)
	_close_all_text(s)
	var slot := ""
	var flags := {}
	var tokens = null
	var key_items = null
	if gs and gs.has_method("newest_manual_slot"):
		slot = String(gs.newest_manual_slot())
		if slot != "":
			var r: Dictionary = gs.read(slot) if gs.has_method("read") else gs.load_manual(slot)
			var data: Dictionary = r.get("data", {})
			if data.is_empty() and r.get("ok", false):
				data = r.get("data", {})
			flags = data.get("event_flags", {}) if data.get("event_flags") is Dictionary else {}
			tokens = data.get("tokens", null)
			key_items = data.get("key_items", null)
	var won := int(flags.get("ch1_warden_won", 0))
	var has_tamar := false
	if tokens is Array:
		for e in tokens:
			if e is Dictionary and SaveState.is_tamar_token(e):
				has_tamar = true
				break
	var keys_empty := false
	if key_items is Array:
		keys_empty = (key_items as Array).is_empty()
	if slot == "" or won != 1 or not has_tamar or not keys_empty:
		print("SHRINE_LINEAGE_CHECK FAIL slot=%s won=%s tamar=%s key_items=%s flags=%s" % [slot, won, has_tamar, key_items, flags])
		get_tree().quit(1)
		return
	var east_after_save := _night_road_east_solid(s)
	# Reboot from the slot (SG-26 step 2).
	s.queue_free()
	s = PlaySession.new()
	s.audio_on = false
	s.suppress_quit = true
	world.add_child(s)
	s.start(world, null, 7, "")
	var boot_won := int(s.event_flags.get("ch1_warden_won", 0))
	var map_id := s.field_model.map.id if s.field_model else ""
	var east_after_boot := _night_road_east_solid(s)
	# Inert [9,10] after the shrine load, including if we return to Tamar dusk.
	s._load_field("TAMAR_DEV", Vector2i(8, 10), "right")
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_warden_won"] = 1
	s.event_flags["ch1_warden_down"] = 1
	if s.field_model:
		s.field_model.flags = s.event_flags
	var inert: Dictionary = s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags) if s.field_model else {"missing": 1}
	var ok := boot_won == 1 and inert.is_empty() and east_after_save and east_after_boot
	print("SHRINE_LINEAGE_CHECK %s slot=%s boot_won=%d map=%s inert=%s east_solid_save=%s east_solid_boot=%s tamar=%s key_items_empty=%s" % [
		"OK" if ok else "FAIL", slot, boot_won, map_id, inert.is_empty(), east_after_save, east_after_boot, has_tamar, keys_empty])
	get_tree().quit(0 if ok else 1)

func _night_road_east_solid(s: PlaySession) -> bool:
	if s == null or s.field_model == null or s.field_model.map == null:
		return false
	if s.field_model.map.id != "night_road":
		return false
	for y in range(6, 10):
		if not s.field_model.map.blocked(Vector2i(47, y), s.event_flags):
			return false
	return true

func _close_all_text(s: PlaySession, limit: int = 32) -> void:
	var n := 0
	while n < limit and s.text != null and s.text.model != null and s.text.is_modal():
		var mode := String(s.text.model.current().get("mode", ""))
		if mode == "choice":
			break
		# Walk remaining boxes so box_shown fires (SG-41 TAMAR TOKEN grant).
		var m: TextBoxModel = s.text.model
		var steps := 0
		while m.active() and String(m.current().get("mode", "")) != "choice" and steps < 64:
			m._next()
			steps += 1
		if m.phase != TextBoxModel.Phase.DONE:
			m.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})
		n += 1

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
