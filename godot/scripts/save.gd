# الحفظ والتقدم: المرحلة، مستوى الدبابة، الخبرة، الأسلحة المفتوحة، الذخيرة، الإعدادات
extends Node

const PATH := "user://ibra-tank-save.json"
var S: Dictionary = {}

func defaults() -> Dictionary:
	var ammo := []
	for w in Data.WEAPONS: ammo.append(-1 if w.ammo < 0 else 0)
	return {"level": 1, "plv": 1, "xp": 0, "unlocked": [true, true, false, false, false, false], "ammo": ammo, "kills": 0,
		"volume": 0.8, "music": 0.5, "quality": "high", "fullscreen": true, "best_level": 1}

func _ready() -> void:
	S = defaults()
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			for k in d: S[k] = d[k]
	S.level = int(S.level); S.plv = int(S.plv); S.xp = int(S.xp)

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(S))

func reset_progress() -> void:
	var keep := {"volume": S.volume, "music": S.music, "quality": S.quality, "fullscreen": S.fullscreen}
	S = defaults()
	for k in keep: S[k] = keep[k]
	save()

static func xp_need(l: int) -> int: return int(round(70.0 * pow(l, 1.25)))

func stats() -> Dictionary:
	var p: int = S.plv
	return {"dmg": 1.0 + 0.09 * (p - 1), "max_hp": round(320.0 * (1.0 + 0.1 * (p - 1))), "reload": maxf(0.5, 1.0 - 0.03 * (p - 1)),
		"speed": minf(12.0, 7.5 * (1.0 + 0.025 * (p - 1))), "armor": minf(0.5, 0.02 * (p - 1)), "tier": mini(24, p - 1)}
