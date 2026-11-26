## Base for unit tests.
class_name TestCase
extends RefCounted

var failures: Array = []

func check(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append("check failed " + msg)

func eq(a, b, msg: String = "") -> void:
	if a != b:
		failures.append("expected %s got %s %s" % [str(b), str(a), msg])
