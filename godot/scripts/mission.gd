# مهمات المرحلة (منقولة من نسخة الويب): التقاط/تسليم جنود، تبديل، هجوم، قافلة، دفاع، والوصول للعلم
class_name Mission
extends RefCounted

var g: Game
var L = 1
var R: Rng
var length = 400.0
var objs: Array = []
var idx = 0
var loot_plan: Array = []
var kinds: Array = []
var end_flag: Node3D

func _init(game: Game, level: int) -> void:
	g = game; L = level
	R = Data.rng(L * 7919 + 17)
	length = minf(320.0 + L * 45.0, 1050.0)
	var pool = ["escort", "relay", "convoy", "assault", "multi", "defend"]
	match L:
		1: kinds = ["reach"]
		2: kinds = ["escort"]
		3: kinds = ["relay"]
		4: kinds = ["assault"]
		5: kinds = ["multi"]
		6: kinds = ["convoy"]
		7: kinds = ["defend"]
		_:
			var n = 3 if L >= 14 else 2
			for i in n: kinds.append(pool[int(R.f() * pool.size()) % pool.size()])
	var seg = (length - 40.0) / kinds.size()
	for i in kinds.size(): _build(kinds[i], 30.0 + i * seg, 30.0 + (i + 1) * seg)
	objs.append({"type": "reach", "x": length, "label": "تقدّم وارفع العلم العراقي بنهاية المنطقة"})

func _build(kind: String, s0: float, s1: float) -> void:
	var w = s1 - s0
	var mk = func(x: float) -> Dictionary: return {"x": x, "obj": null}
	match kind:
		"escort":
			var a: Dictionary = mk.call(s0 + w * 0.15)
			objs.append({"type": "pickup", "f": a, "label": "التقط الجندي العراقي"})
			objs.append({"type": "deliver", "f": a, "x": s1 - w * 0.05, "label": "أوصل الجندي العراقي إلى نقطة التسليم"})
		"relay":
			var a: Dictionary = mk.call(s0 + w * 0.12); var c = s0 + w * 0.5; var b: Dictionary = mk.call(c + 4)
			objs.append({"type": "pickup", "f": a, "label": "التقط الجندي الأول"})
			objs.append({"type": "deliver", "f": a, "x": c, "label": "سلّم الجندي الأول لنقطة التبديل"})
			objs.append({"type": "pickup", "f": b, "label": "استلم الجندي الثاني من نقطة التبديل"})
			objs.append({"type": "deliver", "f": b, "x": s1 - w * 0.04, "label": "أوصل الجندي الثاني للنقطة الأخيرة"})
		"multi":
			var n = 3 if L >= 10 else 2 + (1 if R.f() < 0.5 else 0)
			var fs = []
			var ord = ["الأول", "الثاني", "الثالث"]
			for i in n:
				var a: Dictionary = mk.call(s0 + w * (0.08 + i * 0.07)); fs.append(a)
				objs.append({"type": "pickup", "f": a, "label": "التقط الجندي %s (%d/%d)" % [ord[i], i + 1, n]})
			for i in n:
				objs.append({"type": "deliver", "f": fs[i], "x": s0 + w * (0.45 + (0.53 * (i + 1)) / n) - 2, "label": "أوصل الجندي %s لنقطته" % ord[i]})
		"assault":
			var n = 8 + int(L * 1.2)
			objs.append({"type": "kill", "n": n, "label": "اقضِ على %d من الأعداء" % n})
		"convoy":
			var n = mini(6, 2 + L / 4)
			objs.append({"type": "reach", "x": s0 + w * 0.25, "label": "تقدّم لاعتراض قافلة العدو"})
			objs.append({"type": "convoy", "n": n, "label": "دمّر قافلة العدو (%d آليات)" % n})
		"defend":
			var x = s0 + w * 0.5
			objs.append({"type": "reach", "x": x, "label": "تحرّك إلى الموقع المطلوب حمايته"})
			objs.append({"type": "defend", "x": x, "t": 25.0 + minf(35.0, L * 2.0), "label": "احمِ الموقع حتى انتهاء الوقت"})
	loot_plan.append(s0 + w * (0.3 + R.f() * 0.4))

func setup() -> void:
	for o in objs:
		if o.type == "pickup" and o.f.obj == null: o.f.obj = g.spawn_friend(o.f.x, true)
		if o.type == "deliver":
			o.flag = g.make_flag(o.x, false, 6.0); o.flag.visible = false
		if o.type == "defend":
			o.flag = g.make_flag(o.x, true, 7.0)
			for sx in [-6.0, 4.0]:
				var sb = g.world.spawn_static("st_sandbags", Vector3(o.x + sx, g.ground(o.x + sx), -2.5))
				if sb: g.extra.append(sb)
	end_flag = g.make_flag(length, true, 8.0)
	_begin()

func cur() -> Dictionary: return objs[idx] if idx < objs.size() else {}

func can_board(f: Dictionary) -> bool:
	var o = cur()
	return not o.is_empty() and o.type == "pickup" and o.f.obj == f

func _begin() -> void:
	var o = cur(); if o.is_empty(): return
	o.kill_base = g.level_kills
	if o.type == "deliver" and o.has("flag"): o.flag.visible = true
	if o.type == "convoy":
		o.convoy = []
		var ks = ["jeep", "truck", "apc", "tank", "jeep", "apc"]
		for i in o.n:
			var k: String = ks[i % ks.size()]
			if Save.S.level < 7 and k == "tank": k = "apc"
			var e = g.spawn_vehicle(k, g.px + 38 + i * 11); e.convoy = true; o.convoy.append(e)
		g.say("رُصدت قافلة معادية تتقدم!", "warn")
	if o.type == "defend": o.left = o.t; o.wave_t = 2.0
	if o.type == "kill": o.spawn_t = 0.0

func on_kill(_e) -> void: pass

func update(dt: float) -> void:
	var o = cur(); if o.is_empty(): return
	var done = false
	match o.type:
		"reach": done = g.px >= o.x - 3
		"pickup": done = o.f.obj.state == "ride"
		"deliver":
			if o.f.obj.state == "ride" and absf(g.px - o.x) < 4.5:
				g.drop_friend(o.f.obj, o.x); done = true; g.say("تم تسليم الجندي العراقي بنجاح ✔", "ok")
		"kill":
			o.prog = g.level_kills - o.kill_base
			done = o.prog >= o.n
			o.spawn_t -= dt
			var alive = 0
			for e in g.enemies:
				if not e.dead: alive += 1
			if not done and alive < 4 and o.spawn_t <= 0:
				o.spawn_t = 3.0
				for i in 2 + randi() % 3:
					g.spawn_soldier(g.px + (30 + i * 2.5 if randf() < 0.75 else -28 - i * 2), Data.soldier_type_for(Save.S.level, randf))
		"convoy":
			var n = 0
			for e in o.convoy:
				if e.dead: n += 1
			o.prog = n; done = n >= o.n
		"defend":
			var inside = absf(g.px - o.x) < 12
			if inside: o.left -= dt
			o.wave_t -= dt
			if o.wave_t <= 0:
				o.wave_t = maxf(3.5, 7.0 - Save.S.level * 0.15)
				var side = 1.0 if randf() < 0.6 else -1.0
				for i in 2 + randi() % int(minf(4, 1 + Save.S.level / 3.0)):
					g.spawn_soldier(o.x + side * (30 + i * 2.2), Data.soldier_type_for(Save.S.level, randf))
				if Save.S.level >= 5 and randf() < 0.25: g.spawn_vehicle("jeep" if randf() < 0.5 else "apc", o.x + 40)
			done = o.left <= 0
	if done:
		if o.has("flag") and o.type != "deliver": o.flag.visible = false
		idx += 1
		g.add_xp(25 + Save.S.level * 5)
		if idx >= objs.size(): g.level_complete(); return
		Sfx.play("mission")
		g.say("✔ " + o.label, "ok")
		_begin()

func target_x():
	var o = cur(); if o.is_empty(): return null
	if o.type in ["reach", "deliver", "defend"]: return o.x
	if o.type == "pickup": return o.f.obj.x
	if o.type == "convoy":
		for e in o.convoy:
			if not e.dead: return e.x
	return null

func text() -> String:
	var o = cur(); if o.is_empty(): return ""
	var s: String = o.label
	if o.type == "kill": s += "  [b]%d/%d[/b]" % [mini(o.get("prog", 0), o.n), o.n]
	if o.type == "convoy": s += "  [b]%d/%d[/b]" % [o.get("prog", 0), o.n]
	if o.type == "defend":
		s += "  [b]%d ث[/b]" % ceili(maxf(0, o.get("left", o.t)))
		if absf(g.px - o.x) >= 12: s += "  [i](ادخل المنطقة)[/i]"
	var tx = target_x()
	if tx != null:
		var d = int(round(tx - g.px))
		if absi(d) > 6: s += "    [color=#ffd76a]%s %d م[/color]" % ["▶" if d > 0 else "◀", absi(d)]
	return s
