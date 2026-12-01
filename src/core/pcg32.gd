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

## SG-30 / QC-050: load lossless 32-bit parts or a decimal string. A string is
## "state,inc" (two unsigned 64-bit decimals) or four uint32 parts. Values
## above 2^63 are parsed without saturating a signed int64, and both the
## state and the stream (_inc) are set. A legacy single JSON number may
## continue inexactly; no migration is required.
func import_saved(v) -> void:
	if v is Array:
		import_parts(v)
		return
	if v is String:
		var s := String(v).strip_edges()
		var bits := s.split(",")
		if bits.size() == 4:
			import_parts([int(bits[0]), int(bits[1]), int(bits[2]), int(bits[3])])
			return
		if bits.size() == 2:
			var st: Array = parse_u64_dec(bits[0])
			var inc: Array = parse_u64_dec(bits[1])
			_state = (int(st[0]) << 32) | (int(st[1]) & MASK32)
			_inc = (int(inc[0]) << 32) | (int(inc[1]) & MASK32)
			return
		var one: Array = parse_u64_dec(s)
		_state = (int(one[0]) << 32) | (int(one[1]) & MASK32)
		return
	if v is int or v is float:
		# Legacy single number: inexact above 2^53.
		_state = int(v)

## Unsigned 64-bit decimal -> [hi32, lo32], no signed-int64 overflow.
static func parse_u64_dec(s: String) -> Array:
	var hi := 0
	var lo := 0
	for i in s.length():
		var ch := s.unicode_at(i)
		if ch < 48 or ch > 57:
			continue
		var d := ch - 48
		var lo10: int = (lo & MASK32) * 10
		var carry := int(_lsr(lo10, 32))
		lo = int(lo10) & MASK32
		hi = int((hi & MASK32) * 10 + carry)
		lo += d
		if lo > MASK32:
			hi += 1
			lo = int(lo) & MASK32
		hi = int(hi) & MASK32
	return [hi, lo]

## [hi32, lo32] -> unsigned 64-bit decimal, no signed-int64 overflow.
static func format_u64_dec(hi: int, lo: int) -> String:
	hi = int(hi) & MASK32
	lo = int(lo) & MASK32
	if hi == 0 and lo == 0:
		return "0"
	var digits := PackedStringArray()
	while hi != 0 or lo != 0:
		var q_hi := int(hi / 10)
		var r_hi: int = hi - q_hi * 10
		var lo_ext: int = r_hi * (MASK32 + 1) + (lo & MASK32)
		var q_lo := int(lo_ext / 10)
		var r: int = lo_ext - q_lo * 10
		hi = q_hi
		lo = q_lo
		digits.append(str(r))
	digits.reverse()
	return "".join(digits)

