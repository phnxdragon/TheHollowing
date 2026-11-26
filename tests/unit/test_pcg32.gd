extends TestCase

## Reference: pcg32-demo, seed 42 stream 54 (pcg-c-basic).
func test_reference_vector() -> void:
	var r := Pcg32.new(42, 54)
	var want := [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e]
	for w in want:
		eq(r.next_u32(), w)

func test_fixed_seed_replays() -> void:
	var a := Pcg32.new(7, 1)
	var b := Pcg32.new(7, 1)
	for i in 100:
		eq(a.next_below(256), b.next_below(256))

func test_state_roundtrip() -> void:
	var a := Pcg32.new(99, 3)
	a.next_u32()
	var s := a.get_state()
	var x := a.next_u32()
	a.set_state(s)
	eq(a.next_u32(), x)

func test_below_in_range() -> void:
	var a := Pcg32.new(1, 1)
	for i in 1000:
		var v := a.next_below(6)
		check(v >= 0 and v < 6)
