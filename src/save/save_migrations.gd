## Save-format migrations (Pass 11 §5, risk 4). Every bump adds a step here AND a golden
## fixture tests/fixtures/golden_save_v<N>.json; test_save.gd fails otherwise.
## A step takes a decoded {"header","data"} at version N and returns it at N+1.
class_name SaveMigrations
extends RefCounted

## from_version -> Callable(Dictionary) -> Dictionary
static func steps() -> Dictionary:
	return {
		1: _from_v1,
	}

## v2: Pass 11 §5 (13:20 PT) adds facing alongside position and map.
static func _from_v1(s: Dictionary) -> Dictionary:
	if not s.data.has("facing") or String(s.data.facing) == "":
		s.data["facing"] = "down"
	s.header["format_version"] = 2
	return s

static func migrate(save: Dictionary) -> Dictionary:
	var v := int(save.header.get("format_version", 0))
	# SG-20: a newer format than this build reads is unreadable, not current.
	if v > SaveCodec.FORMAT_VERSION:
		return {}
	var st := steps()
	while v < SaveCodec.FORMAT_VERSION:
		if not st.has(v):
			push_error("no save migration from v%d" % v)
			return {}
		save = (st[v] as Callable).call(save)
		v = int(save.header.format_version)
	return save
