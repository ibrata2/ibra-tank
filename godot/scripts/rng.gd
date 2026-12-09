# مولّد أرقام عشوائية ثابت بالبذرة (mulberry32 — نفس نسخة الويب)
class_name Rng
extends RefCounted

var a: int
func _init(seed_: int) -> void: a = seed_ & 0xFFFFFFFF
func f() -> float:
	a = (a + 0x6D2B79F5) & 0xFFFFFFFF
	var t := _imul(a ^ (a >> 15), 1 | a)
	t = ((t + _imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
static func _imul(x: int, y: int) -> int:
	return (((x & 0xFFFFFFFF) * (y & 0xFFFFFFFF)) & 0xFFFFFFFF)
func pick(arr: Array): return arr[int(f() * arr.size()) % arr.size()]
