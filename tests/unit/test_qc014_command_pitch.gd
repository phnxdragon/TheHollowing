extends TestCase
## QC-014: FIGHT / SPELL / CALL / ITEM / RUN each get their own line and cursor
## in the 28×3 command box. No bible or battle.md in-image y values exist for a
## 5-row list (LINE_TOPS is the 3-line dialogue lock), so the pitch is PLACEHOLDER.

func _cmds(formation: String) -> Array:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	return BattleModel.new(formation, rng).commands()

func test_placeholder_pitch_is_five_unique_rows() -> void:
	eq(BattleView.CMD_LINE_YS.size(), 5)
	eq(BattleView.CMD_LINE_YS[0], BoxLayout.TEXT.position.y, "starts at the text band")
	var seen := {}
	for i in BattleView.CMD_LINE_YS.size():
		var y: int = BattleView.command_line_y(i)
		eq(y, BattleView.CMD_LINE_YS[i])
		check(not seen.has(y), "row %d y=%d is unique" % [i, y])
		seen[y] = true
		# Stay inside the locked 28×3 box.
		check(y >= BoxLayout.TEXT.position.y, "row %d y" % i)
		check(y + 8 <= BoxLayout.TEXT.position.y + BoxLayout.TEXT.size.y, "row %d fits" % i)

func test_road_and_warden_commands_each_have_their_own_line() -> void:
	for form in ["ROAD_TUTORIAL", "WARDEN_FIGHT"]:
		var cmds := _cmds(form)
		eq(cmds.size(), 5, form)
		eq(String(cmds[0].id), "FIGHT", form)
		eq(String(cmds[1].id), "SPELL", form)
		eq(String(cmds[2].id), "CALL", form)
		eq(String(cmds[3].id), "ITEM", form)
		eq(String(cmds[4].id), "RUN", form)
		var ys := {}
		for i in cmds.size():
			var y: int = BattleView.command_line_y(i)
			check(not ys.has(y), "%s cmd %s y=%d unique" % [form, cmds[i].id, y])
			ys[y] = cmds[i].id
