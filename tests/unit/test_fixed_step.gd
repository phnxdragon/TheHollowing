extends TestCase

func test_one_second_is_60_ticks() -> void:
	var c := FixedStep.new()
	var total := 0
	for i in 1000:
		total += c.advance_usec(1000)
	eq(total, 60)

func test_30fps_frame_runs_two_ticks() -> void:
	var c := FixedStep.new()
	eq(c.advance_usec(33334), 2)

func test_spiral_clamp() -> void:
	var c := FixedStep.new()
	eq(c.advance_usec(5_000_000, 8), 8)
	eq(c.advance_usec(0), 0)
