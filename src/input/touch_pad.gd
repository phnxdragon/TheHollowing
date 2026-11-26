## Field touch layout (Pass 11 §6): virtual D-pad in the left bar, A/B/MENU in the right
## (mirrored for left-handed). Pure hit-test math; returns abstract actions only.
## Tap-to-walk is out of scope for v1 (taps on the map do nothing).
class_name TouchPad
extends RefCounted

## D-pad: a square of side `size` centred at `center`; dead zone in the middle third.
static func dpad_action(p: Vector2, center: Vector2, size: float) -> StringName:
	var d := p - center
	var half := size / 2.0
	if absf(d.x) > half or absf(d.y) > half:
		return &""
	if absf(d.x) < size / 6.0 and absf(d.y) < size / 6.0:
		return &""
	if absf(d.x) >= absf(d.y):
		return &"right" if d.x > 0 else &"left"
	return &"down" if d.y > 0 else &"up"
