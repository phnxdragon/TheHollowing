## Autoload: the one seeded RNG per run (Pass 11 §7). Fixed-seed test mode via
## user arg `--seed=<int>`.
extends Node

var rng := Pcg32.new()
var seed_value: int = 0
var fixed_seed := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
			fixed_seed = true
	if not fixed_seed:
		seed_value = int(Time.get_unix_time_from_system()) ^ Time.get_ticks_usec()
	new_run(seed_value)

func new_run(s: int) -> void:
	seed_value = s
	rng.seed_with(s, 0x48_4F_4C_4C)  # stream "HOLL"
