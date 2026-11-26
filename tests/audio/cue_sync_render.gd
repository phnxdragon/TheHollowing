## Movie-writer render of one cue through AudioStreamSynchronized (tools/audio/sync_test.sh).
## Args after "--": cue=<id> state=<state> mods=<a,b> stems_out=<path>. Writes the stem files
## that sound in this state to stems_out so the checker sums exactly what Godot played.
extends Node

func _ready() -> void:
	var a := {"cue": "M10", "state": "Fresh", "mods": "", "stems_out": ""}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	var c := MusicCue.load_cue(a.cue)
	var mods: Array = [] if a.mods == "" else Array(String(a.mods).split(","))
	var s := c.build()
	c.apply_state(s, a.state, mods)
	if a.stems_out != "":
		var f := FileAccess.open(a.stems_out, FileAccess.WRITE)
		for k in c.stems_on(a.state, mods):
			f.store_line(c.files[c.keys.find(k)])
		f.close()
	var p := AudioStreamPlayer.new()
	p.stream = s
	add_child(p)
	p.play()
