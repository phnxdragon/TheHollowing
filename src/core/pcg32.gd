## PCG32 (O'Neill, pcg32_random_r) in 64-bit GDScript ints. Pass 11 §7: one seeded
## generator per run, fixed-seed test mode. Pure class, no node deps.
class_name Pcg32
extends RefCounted

const MULT := 6364136223846793005
const MASK32 := 0xFFFFFFFF

var _state: int = 0
var _inc: int = 0

func _init(init_state: int = 0, init_seq: int = 0) -> void:
	seed_with(init_state, init_seq)

func seed_with(init_state: int, init_seq: int) -> void:
	_state = 0
	_inc = (init_seq << 1) | 1
	next_u32()
	_state += init_state
	next_u32()

## Logical shift right (GDScript >> is arithmetic on negative ints).
static func _lsr(x: int, n: int) -> int:
	if n == 0:
		return x
	return (x >> n) & ((1 << (64 - n)) - 1)

func next_u32() -> int:
	var old := _state
	_state = old * MULT + _inc  # wraps mod 2^64
	var xorshifted := _lsr(_lsr(old, 18) ^ old, 27) & MASK32
	var rot := _lsr(old, 59)
	return ((xorshifted >> rot) | (xorshifted << ((32 - rot) & 31))) & MASK32

## Unbiased integer in [0, bound).
func next_below(bound: int) -> int:
	assert(bound > 0 and bound <= MASK32)
	var threshold := ((1 << 32) - bound) % bound
	while true:
		var r := next_u32()
		if r >= threshold:
			return r % bound
	return 0

func get_state() -> Array:
	return [_state, _inc]

func set_state(s: Array) -> void:
	_state = s[0]
	_inc = s[1]

## JSON-safe SG-22 snapshot: four uint32 parts, each exact through SaveCodec.to_ints
## (a raw int64 is rounded by JSON floats above 2^53).
func export_parts() -> Array:
	return [
		int(_lsr(_state, 32) & MASK32),
		int(_state & MASK32),
		int(_lsr(_inc, 32) & MASK32),
		int(_inc & MASK32),
	]

func import_parts(p: Array) -> void:
	if p.size() >= 4:
		_state = (int(p[0]) << 32) | (int(p[1]) & MASK32)
		_inc = (int(p[2]) << 32) | (int(p[3]) & MASK32)
	elif p.size() >= 2:
		# legacy two-int form (may already be rounded)
		_state = int(p[0])
		_inc = int(p[1])

## SG-30: load lossless 32-bit parts or a decimal string. A legacy single
## 64-bit JSON number may continue inexactly; no migration is required.
func import_saved(v) -> void:
	if v is Array:
		import_parts(v)
		return
	if v is String:
		var s := String(v).strip_edges()
		if s.contains(","):
			var parts: Array = []
			for b in s.split(","):
				parts.append(int(b))
			import_parts(parts)
			return
		_state = int(s)
		return
	if v is int or v is float:
		_state = int(v)

