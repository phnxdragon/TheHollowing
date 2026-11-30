## CH1_TUTORIAL_02–08 timing (Story Lead 10:38 PT, bible L4402).
## Boxes fire only at Edric's command prompt, never mid-targeting or mid-submenu.
## Flag ids are not named in the bible (same as ch1_tutorial_ko_done).
class_name BattleTutorials
extends RefCounted

const FORMATION := "ROAD_TUTORIAL"
const FLAG_FIGHT := "ch1_tutorial_fight_done"
const FLAG_RUN := "ch1_tutorial_run_done"
const FLAG_STONE := "ch1_tutorial_stone_done"
const FLAG_DRAUGHT := "ch1_tutorial_draught_done"
const FLAG_KO := "ch1_tutorial_ko_done"

const ALL_FLAGS := [FLAG_FIGHT, FLAG_RUN, FLAG_STONE, FLAG_DRAUGHT, FLAG_KO]

const KEYS := {
	"fight": ["CH1_TUTORIAL_02", "CH1_TUTORIAL_03"],
	"run": ["CH1_TUTORIAL_08"],
	"stone": ["CH1_TUTORIAL_04", "CH1_TUTORIAL_05"],
	"draught": ["CH1_TUTORIAL_06", "CH1_TUTORIAL_07"],
	"ko": ["CH1_TUTORIAL_KO_01"],
}

const FLAG_FOR := {
	"fight": FLAG_FIGHT,
	"run": FLAG_RUN,
	"stone": FLAG_STONE,
	"draught": FLAG_DRAUGHT,
	"ko": FLAG_KO,
}

static func _done(flags: Dictionary, flag: String) -> bool:
	return int(flags.get(flag, 0)) != 0

## HP is "under 50% of max" in integer math: 2 * hp < max_hp (L4402).
static func hp_under_half(hp: int, max_hp: int) -> bool:
	return hp * 2 < max_hp

## Command-prompt boxes for this turn (round_no is 0 at the first prompt), then KO if pending.
## Turn 1: FIGHT then RUN. Turn 2: STONE. DRAUGHT at the first under-50% prompt, else at turn 3.
## draughts: bag/battle count. 0 drops a due DRAUGHT box (SG-17) and marks it shown, the
## same as a box not shown by the fight's end. -1 (default) does not filter, for tests
## that only exercise the turn/HP trigger.
static func pending(formation: String, flags: Dictionary, round_no: int, hp: int, max_hp: int, first_ko: bool = false, draughts: int = -1) -> PackedStringArray:
	var out := PackedStringArray()
	if formation != FORMATION:
		return out
	var turn := round_no + 1
	if turn == 1:
		if not _done(flags, FLAG_FIGHT):
			out.append("fight")
		if not _done(flags, FLAG_RUN):
			out.append("run")
	if turn == 2 and not _done(flags, FLAG_STONE):
		out.append("stone")
	var draught_due := (hp_under_half(hp, max_hp) or turn >= 3) and not _done(flags, FLAG_DRAUGHT)
	if draught_due:
		if draughts == 0:
			flags[FLAG_DRAUGHT] = 1   # SG-17: dropped, will not repeat
		else:
			out.append("draught")
	if first_ko and not _done(flags, FLAG_KO):
		out.append("ko")
	return out

static func keys_for(kind: String) -> Array:
	return KEYS.get(kind, [])

static func flag_for(kind: String) -> String:
	return String(FLAG_FOR.get(kind, ""))

## After the fight ends, unshown boxes are dropped and must not repeat on a soft-loss retry.
static func drop_unshown(flags: Dictionary) -> void:
	for f in ALL_FLAGS:
		flags[f] = 1
