# أداة تجهيز المجسمات لـ IBRA TANK (Godot)
# المجسمات الأصلية كتلة وحدة؛ هنا نقسمها لقطع تتحرك (برج، سبطانة، عجلات، جنزير، مراوح)
# ونسوي للجنود هيكل عظمي حقيقي + حركات (وقوف، مشي، ركض، رمي، رمية قنبلة، إصابة).
# التشغيل: godot --headless --path godot --script res://tools/prepare_assets.gd
extends SceneTree

const OUT := "res://gen/"

# نفس إعدادات اللعبة الأصلية (models_hd.js / models.js) — بوحدات المجسم قبل التكبير
const TANKS := {
	0: {"file": "tank_t62", "s": 7.8, "pivot": [0.205, 0.279], "gr": 0.034, "gz": 0.042, "tur": [-0.165, 0.33, 0.224], "muzzleX": 0.685,
		"wheels": [[-0.2464, 0.0698, 0.062], [-0.0939, 0.0698, 0.0609], [0.0356, 0.0713, 0.0582], [0.1567, 0.0708, 0.0593], [0.2796, 0.0703, 0.0598], [-0.361, 0.117, 0.036], [0.373, 0.123, 0.034]],
		"trk": [-0.355, 0.375, 0.012, 0.135, 0.022, 9.0], "pitch": 0.017},
	1: {"file": "tank_abrams", "s": 8.4, "pivot": [0.17, 0.256], "gr": 0.035, "gz": 0.06, "tur": [-0.445, 0.25, 0.218], "muzzleX": 0.709,
		"wheels": [[-0.235, 0.057, 0.042], [-0.1265, 0.057, 0.042], [-0.018, 0.057, 0.042], [0.0905, 0.057, 0.042], [0.199, 0.057, 0.042], [0.3075, 0.057, 0.042]],
		"trk": [-0.333, 0.38, 0.01, 0.12, 0.022, 0.075], "pitch": 0.0154},
	2: {"file": "tank_t90", "s": 8.3, "pivot": [0.2, 0.229], "gr": 0.03, "gz": 0.036, "tur": [-0.29, 0.24, 0.205], "muzzleX": 0.68, "rotY": PI / 2,
		"wheels": [[-0.2168, 0.0663, 0.0587], [-0.0903, 0.0643, 0.056], [0.0213, 0.0673, 0.0576], [0.1423, 0.0658, 0.056], [0.2582, 0.0648, 0.056]],
		"trk": [-0.338, 0.377, 0.012, 0.128, 0.02, 0.14], "pitch": 0.0218},
	3: {"file": "tank_sep", "s": 8.9, "pivot": [0.245, 0.265], "gr": 0.035, "gz": 0.055, "tur": [-0.4, 0.27, 0.212], "muzzleX": 0.706,
		"wheels": [[-0.2338, 0.062, 0.042], [-0.1473, 0.062, 0.042], [-0.0608, 0.062, 0.042], [0.0257, 0.062, 0.042], [0.1122, 0.062, 0.042], [0.1987, 0.062, 0.042], [0.2852, 0.062, 0.042]],
		"trk": [-0.311, 0.42, 0.015, 0.125, 0.022, 0.08], "pitch": 0.0188},
	4: {"file": "tank_future", "s": 8.7, "pivot": [0.17, 0.259], "gr": 0.035, "gz": 0.042, "tur": [-0.43, 0.22, 0.212], "muzzleX": 0.638, "rotY": PI / 2,
		"wheels": [], "trk": [-0.4, 0.4, 0.005, 0.13, 0.022, 0.05], "pitch": 0.0226},
}
const VEHICLES := {
	"suv": {"file": "car_suv", "s": 4.5, "rotY": PI / 2, "wz": 0.55, "wheels": [[-0.3092, 0.1253, 0.126], [0.3408, 0.1233, 0.126]]},
	"truck": {"file": "car_truck", "s": 6.2, "rotY": PI / 2, "wz": 0.55, "wheels": [[-0.3652, 0.0913, 0.094], [-0.1682, 0.0918, 0.094], [0.3128, 0.0913, 0.094]]},
	"apc": {"file": "car_apc", "s": 6.2, "rotY": PI / 2, "wz": 0.55, "gun": [0.05, 0.395, 0.022, 0.035], "muzzleX": 0.42,
		"wheels": [[-0.3326, 0.0978, 0.099], [-0.1091, 0.0988, 0.099], [0.1239, 0.0948, 0.099], [0.3534, 0.0988, 0.099]]},
}
const HELIS := {
	"heli0": {"file": "heli_blackhawk", "s": 11.5, "hub": [0.14, 0.325], "tail": [-0.64, 0.33, 0.045]},
	"heli1": {"file": "heli_attack", "s": 11.5, "hub": [0.035, 0.316], "tail": [-0.66, 0.29, 0.035], "rotY": PI / 2, "gun": [0.44, 0.06]},
}
const SOLDIERS := ["soldier_iq_1", "soldier_iq_2", "soldier_iq_3", "soldier_iq_4", "soldier_iq_5", "enemy_fighter", "enemy_heavy", "enemy_sniper", "enemy_officer", "sold_hassan"]
const STATICS := {  # غرض ثابت: الارتفاع الحقيقي بالمتر
	"bld_house": 7.5, "bld_house_far": 7.5, "bld_shops": 8.0, "bld_shops_far": 8.0, "bld_shanasheel": 10.0, "bld_shanasheel_far": 10.0,
	"bld_office": 16.0, "bld_office_far": 16.0, "bld_rural": 5.0, "bld_rural_far": 5.0, "bld_mudhif": 6.0, "bld_checkpoint": 4.0,
	"lm_ziggurat": 22.0, "lm_malwiya": 52.0, "lm_hadba": 45.0, "lm_ishtar": 16.0, "lm_citadel": 30.0, "lm_tower": 55.0, "lm_freedom": 14.0, "lm_dalal": 12.0,
	"oil_pump": 7.0, "oil_tank": 9.0, "st_generator": 1.8, "st_sandbags": 1.1, "st_twall": 3.6, "st_pole": 9.0,
	"tree_eucalyptus": 14.0, "tree_pine": 11.0, "rocks_set": 2.2, "plant_shrub": 1.3,
	"veh_wreck_car": 1.6, "veh_wreck_pickup": 1.9, "park_jeep": 1.9, "park_saipa": 1.5, "park_yellow": 1.6, "park_blue_ev": 1.6, "park_silver": 1.5, "park_blue_old": 1.6,
	"car_taxi": 1.6, "car_minibus": 2.3, "veh_kia_pickup": 2.0, "veh_stuta": 1.8, "veh_bike": 1.2, "veh_saipa_taxi": 1.5, "veh_armored": 2.6,
	"weapon_rifle": 0.0, "weapon_mg": 0.0, "weapon_rpg": 0.0, "weapon_sniper": 0.0, "weapon_drone": 0.0,
	"civ_hero": 1.78, "civ_abujasim": 1.74, "civ_noor": 1.66, "civ_murtadha": 1.76, "civ_saif": 1.72,
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
	var t0 := Time.get_ticks_msec()
	_phase = "tex" if "--tex" in OS.get_cmdline_user_args() else "build"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "tex"))
	for k in TANKS:
		if only == "" or only == "tank": _tank(k, TANKS[k])
	for k in VEHICLES:
		if only == "" or only == "veh": _vehicle(k, VEHICLES[k])
	for k in HELIS:
		if only == "" or only == "heli": _heli(k, HELIS[k])
	for f in SOLDIERS:
		if only == "" or only == "sold": _soldier(f)
	for f in STATICS:
		if only == "" or only == "static": _static(f, STATICS[f])
	print("PREP DONE in %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()

# ---------------------------------------------------------------- تحميل المجسم كمثلثات بإحداثيات العالم
class Src:
	var pos: PackedVector3Array
	var nrm: PackedVector3Array
	var uv: PackedVector2Array
	var idx: PackedInt32Array
	var mat: Material
	var aabb: AABB

func _load(file: String, rot_y := 0.0, rot_x := 0.0) -> Src:
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	if d.append_from_file("res://assets/%s.glb" % file, st) != OK:
		push_error("cannot load " + file); return null
	var root: Node = d.generate_scene(st)
	var mis := root.find_children("*", "MeshInstance3D", true, false)
	var s := Src.new()
	var first := true
	for mi: MeshInstance3D in mis:
		var xf := Transform3D()
		var n: Node = mi
		while n and n != root:
			if n is Node3D: xf = (n as Node3D).transform * xf
			n = n.get_parent()
		xf = Transform3D(Basis(Vector3.UP, rot_y) * Basis(Vector3.RIGHT, rot_x), Vector3.ZERO) * xf
		var mesh: Mesh = mi.mesh
		for si in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(si)
			var base := s.pos.size()
			var p: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(p.size()))
			for i in p.size():
				s.pos.append(xf * p[i])
				s.nrm.append((xf.basis * nr[i]).normalized() if nr.size() > i else Vector3.UP)
				s.uv.append(u[i] if u.size() > i else Vector2.ZERO)
			for i in ix: s.idx.append(base + i)
			if first:
				s.mat = mesh.surface_get_material(si) if mesh.surface_get_material(si) else mi.get_surface_override_material(si)
				first = false
	s.mat = _ext_mat(file, s.mat)
	s.aabb = AABB(s.pos[0], Vector3.ZERO)
	for v in s.pos: s.aabb = s.aabb.expand(v)
	root.free()
	return s

# يوزع المثلثات على قطع حسب دالة؛ يرجع {اسم: [مصفوفة مثلثات]}
func _split(s: Src, classify: Callable) -> Dictionary:
	var parts := {}
	for t in range(0, s.idx.size(), 3):
		var a := s.pos[s.idx[t]]; var b := s.pos[s.idx[t + 1]]; var c := s.pos[s.idx[t + 2]]
		var cen := (a + b + c) / 3.0
		var ed := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		var k: String = classify.call(cen, ed)
		if not parts.has(k): parts[k] = PackedInt32Array()
		parts[k].append(s.idx[t]); parts[k].append(s.idx[t + 1]); parts[k].append(s.idx[t + 2])
	return parts

# يبني ArrayMesh لقطعة: مكبّرة بـ S ومنقولة بحيث المحور (origin) يصير الأصل
func _part_mesh(s: Src, tris: PackedInt32Array, S: float, origin: Vector3, mat: Material) -> ArrayMesh:
	var remap := {}
	var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	for i in tris:
		if not remap.has(i):
			remap[i] = P.size()
			P.append(s.pos[i] * S - origin); N.append(s.nrm[i]); U.append(s.uv[i])
		I.append(remap[i])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m

func _mi(name: String, mesh: Mesh, parent: Node3D, owner_: Node, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name; mi.mesh = mesh; mi.position = pos
	parent.add_child(mi); mi.owner = owner_
	return mi

func _node(name: String, parent: Node, owner_: Node, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new(); n.name = name; n.position = pos
	parent.add_child(n); n.owner = owner_
	return n

func _matte(m: Material) -> Material:
	# حديد عسكري مطفي: خشونة عالية ولمعة قليلة (المجسمات المولدة تجي لامعة أكثر من اللازم)
	if m is BaseMaterial3D:
		var c: BaseMaterial3D = m.duplicate()
		c.roughness = clampf(c.roughness, 0.62, 0.95)
		c.metallic = minf(c.metallic, 0.35)
		c.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return c
	return m

func _save(root: Node, name: String) -> void:
	if _phase == "tex": root.free(); return
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK: push_error("pack " + name); return
	err = ResourceSaver.save(ps, OUT + name + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("saved %s (%s)" % [name, "ok" if err == OK else str(err)])
	root.free()

# ---------------------------------------------------------------- الدبابات
func _track_dist(T: Array, x: float, y: float) -> float:
	var x0: float = T[0]; var x1: float = T[1]; var yb: float = T[2]; var yt: float = T[3]
	var yc := (yb + yt) / 2.0; var R := (yt - yb) / 2.0
	if x < x0: return Vector2(x - x0, y - yc).length() - R
	if x > x1: return Vector2(x - x1, y - yc).length() - R
	return minf(absf(y - yt), absf(y - yb))

func _tank(fi: int, C: Dictionary) -> void:
	var s := _load(C.file, C.get("rotY", 0.0))
	if not s: return
	var bb := s.aabb
	var zmax := maxf(-bb.position.z, bb.end.z)
	var px: float = C.pivot[0]; var py: float = C.pivot[1]
	var tur: Array = C.tur; var trk: Array = C.trk; var wheels: Array = C.wheels
	var parts := _split(s, func(c: Vector3, ed: float) -> String:
		if c.x > px and absf(c.y - py) < C.gr and absf(c.z) < C.gz: return "gun"
		var side := absf(c.z) > 0.5 * zmax
		if absf(c.z) > 0.72 * zmax and ed < 0.035 and c.y < trk[5]:
			for i in wheels.size():
				var w: Array = wheels[i]
				if Vector2(c.x - w[0], c.y - w[1]).length() < w[2] * 0.93: return "w%d" % i
		if side and ed < 0.03 and c.y < trk[5] and absf(_track_dist(trk, c.x, c.y)) < trk[4]: return "track"
		if c.x > tur[0] and c.x < tur[1] and c.y > tur[2]: return "turret"
		return "hull")
	var S: float = C.s
	var mat := _matte(s.mat)
	var root := Node3D.new(); root.name = "Tank%d" % fi
	root.set_meta("scale", S)
	var sprung := _node("Sprung", root, root)
	_mi("Hull", _part_mesh(s, parts.hull, S, Vector3.ZERO, mat), sprung, root)
	var turret_y: float = tur[2] * S
	var turret := _node("Turret", sprung, root, Vector3(0, turret_y, 0))
	if parts.has("turret"): _mi("TurretMesh", _part_mesh(s, parts.turret, S, Vector3(0, turret_y, 0), mat), turret, root)
	var gp := Vector3(px * S, py * S, 0)
	var gun := _node("GunPivot", turret, root, gp - Vector3(0, turret_y, 0))
	if parts.has("gun"): _mi("Barrel", _part_mesh(s, parts.gun, S, gp, mat), gun, root)
	_node("Muzzle", gun, root, Vector3(C.muzzleX * S - gp.x + 0.1, 0, 0))
	_node("Breech", gun, root)
	var wroot := _node("Wheels", root, root)
	for i in wheels.size():
		var key := "w%d" % i
		if not parts.has(key): continue
		var w: Array = wheels[i]
		var wp := Vector3(w[0] * S, w[1] * S, 0)
		var piv := _node("W%d" % i, wroot, root, wp)
		piv.set_meta("r", w[2] * S)
		_mi("Mesh", _part_mesh(s, parts[key], S, wp, mat), piv, root)
	if parts.has("track"):
		var tm := _mi("Track", _part_mesh(s, parts.track, S, Vector3.ZERO, mat), root, root)
		tm.set_meta("trk", trk); tm.set_meta("pitch", C.pitch)
	root.set_meta("length", bb.size.x * S)
	root.set_meta("height", bb.end.y * S)
	_save(root, "tank%d" % fi)

# ---------------------------------------------------------------- سيارات العدو
func _vehicle(key: String, C: Dictionary) -> void:
	var s := _load(C.file, C.get("rotY", 0.0))
	if not s: return
	var bb := s.aabb
	var zmax := maxf(-bb.position.z, bb.end.z)
	var wheels: Array = C.wheels
	var parts := _split(s, func(c: Vector3, _ed: float) -> String:
		if C.has("gun") and c.x > C.gun[0] and absf(c.y - C.gun[1]) < C.gun[2] and absf(c.z) < C.gun[3]: return "gun"
		if absf(c.z) > C.get("wz", 0.5) * zmax:
			for i in wheels.size():
				var w: Array = wheels[i]
				if Vector2(c.x - w[0], c.y - w[1]).length() < w[2]: return "w%d" % i
		return "body")
	var S: float = C.s
	var mat := _matte(s.mat)
	var root := Node3D.new(); root.name = key
	var body := _node("Body", root, root)
	_mi("Mesh", _part_mesh(s, parts.body, S, Vector3.ZERO, mat), body, root)
	var wroot := _node("Wheels", root, root)
	for i in wheels.size():
		if not parts.has("w%d" % i): continue
		var w: Array = wheels[i]
		var wp := Vector3(w[0] * S, w[1] * S, 0)
		var piv := _node("W%d" % i, wroot, root, wp); piv.set_meta("r", w[2] * S)
		_mi("Mesh", _part_mesh(s, parts["w%d" % i], S, wp, mat), piv, root)
	if C.has("gun"):
		var gp := Vector3(C.gun[0] * S, C.gun[1] * S, 0)
		var gun := _node("GunPivot", body, root, gp)
		if parts.has("gun"): _mi("Barrel", _part_mesh(s, parts.gun, S, gp, mat), gun, root)
		_node("Muzzle", gun, root, Vector3(C.muzzleX * S - gp.x, 0, 0))
	else:
		_node("Muzzle", body, root, Vector3(bb.end.x * S * 0.35, bb.end.y * S * 0.85, 0))
	root.set_meta("length", bb.size.x * S); root.set_meta("height", bb.end.y * S)
	_save(root, key)

# ---------------------------------------------------------------- الهليكوبتر: المروحة الكبيرة والذيل يدورون
func _heli(key: String, C: Dictionary) -> void:
	var s := _load(C.file, C.get("rotY", 0.0))
	if not s: return
	var bb := s.aabb
	var hub := Vector2(C.hub[0], C.hub[1]); var tail: Array = C.tail
	var parts := _split(s, func(c: Vector3, _ed: float) -> String:
		# الشفرات: فوق محور المروحة ونحيفة؛ مروحة الذيل: قرب محورها
		if c.y > hub.y - 0.012 and Vector2(c.x - hub.x, c.z).length() > 0.05: return "rotor"
		if c.y > hub.y - 0.03 and Vector2(c.x - hub.x, c.z).length() <= 0.05: return "rotor"
		if Vector2(c.x - tail[0], c.y - tail[1]).length() < 0.075 and absf(c.z) > 0.005: return "tail"
		return "body")
	var S: float = C.s
	var mat := _matte(s.mat)
	var root := Node3D.new(); root.name = key
	var body := _node("Body", root, root)
	_mi("Mesh", _part_mesh(s, parts.body, S, Vector3.ZERO, mat), body, root)
	var hp := Vector3(hub.x * S, hub.y * S, 0)
	var rotor := _node("Rotor", body, root, hp)
	if parts.has("rotor"): _mi("Mesh", _part_mesh(s, parts.rotor, S, hp, mat), rotor, root)
	var tp := Vector3(tail[0] * S, tail[1] * S, tail[2] * S)
	var tr := _node("TailRotor", body, root, tp)
	if parts.has("tail"): _mi("Mesh", _part_mesh(s, parts.tail, S, tp, mat), tr, root)
	var g: Array = C.get("gun", [bb.end.x * 0.8, 0.06])
	_node("Muzzle", body, root, Vector3(g[0] * S, g[1] * S, 0))
	root.set_meta("length", bb.size.x * S)
	_save(root, key)

# ---------------------------------------------------------------- غرض ثابت (مباني، أشجار، سيارات واقفة…)
func _static(file: String, h: float) -> void:
	var s := _load(file)
	if not s: return
	var bb := s.aabb
	var S := (h / bb.size.y) if h > 0 else 1.0 / bb.size.x
	var origin := Vector3(bb.get_center().x * S, bb.position.y * S, bb.get_center().z * S)
	var all := PackedInt32Array(s.idx)
	var root := Node3D.new(); root.name = file
	var mi := _mi("Mesh", _part_mesh(s, all, S, origin, _matte(s.mat) if file.begins_with("veh") or file.begins_with("park") or file.begins_with("car") else s.mat), root, root)
	root.set_meta("size", bb.size * S)
	if h == 0:  # سلاح: الفوهة بطرف +X
		_node("Muzzle", root, root, Vector3(bb.size.x * S * 0.5, 0.0, 0)).position.y = (bb.get_center().y - bb.position.y) * S
	_save(root, file)

# ---------------------------------------------------------------- الجنود: هيكل عظمي + أوزان + حركات
# الهيكل (المجسم بعد التدوير يواجه +X، الذراعين على ±Z، وضعية A)
const BONES := ["Hips", "Spine", "Chest", "Head", "UpperArm.L", "LowerArm.L", "Hand.L", "UpperArm.R", "LowerArm.R", "Hand.R", "Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R"]
const PARENT := {"Hips": "", "Spine": "Hips", "Chest": "Spine", "Head": "Chest", "UpperArm.L": "Chest", "LowerArm.L": "UpperArm.L", "Hand.L": "LowerArm.L",
	"UpperArm.R": "Chest", "LowerArm.R": "UpperArm.R", "Hand.R": "LowerArm.R", "Thigh.L": "Hips", "Shin.L": "Thigh.L", "Foot.L": "Shin.L", "Thigh.R": "Hips", "Shin.R": "Thigh.R", "Foot.R": "Shin.R"}

func _soldier(file: String) -> void:
	var s := _load(file, PI / 2)
	if not s: return
	var bb := s.aabb
	var H := bb.size.y
	var y0 := bb.position.y
	var S := 1.86 / H
	# كل القياسات نسبة للطول (مثل اللعبة الأصلية)، وبعدين نكبر للمتر
	var hipY := y0 + 0.44 * H; var kneeY := y0 + 0.255 * H; var neckY := y0 + 0.85 * H; var armZ := 0.145 * H / 1.14
	var cz := bb.get_center().z; var cx := bb.get_center().x
	# مفاصل: نحسبها من نقاط المجسم نفسه
	var J := {}
	for side in ["L", "R"]:
		var sg := 1.0 if side == "L" else -1.0
		var leg := []; var arm := []
		for v in s.pos:
			var z := v.z - cz
			if v.y > hipY and absf(z) > armZ and v.y < neckY + 0.02 * H and z * sg > 0: arm.append(v)
			elif v.y < hipY and z * sg > 0 and absf(z) <= armZ * 1.1: leg.append(v)
		var lc := Vector3.ZERO
		for v in leg: lc += v
		lc /= maxf(1, leg.size())
		J["Thigh." + side] = Vector3(lc.x, hipY + 0.03 * H, lc.z)
		J["Shin." + side] = Vector3(lc.x, kneeY, lc.z)
		J["Foot." + side] = Vector3(lc.x, y0 + 0.06 * H, lc.z)
		var top := -INF
		for v in arm: top = maxf(top, v.y)
		var sh := Vector3(cx, top - 0.045 * H, cz + sg * armZ * 1.02)
		var far := sh; var fd := 0.0
		for v in arm:
			var d := Vector2(v.y - sh.y, v.z - sh.z).length()
			if d > fd: fd = d; far = v
		J["UpperArm." + side] = sh
		J["LowerArm." + side] = sh.lerp(far, 0.47)
		J["Hand." + side] = sh.lerp(far, 0.9)
	J["Hips"] = Vector3(cx, hipY + 0.03 * H, cz)
	J["Spine"] = Vector3(cx, y0 + 0.58 * H, cz)
	J["Chest"] = Vector3(cx, y0 + 0.72 * H, cz)
	J["Head"] = Vector3(cx, neckY, cz)
	# أصل المجسم بين الرجلين على الأرض
	var origin := Vector3(cx, y0, cz) * S
	var sk := Skeleton3D.new(); sk.name = "Skeleton3D"
	for b in BONES:
		var i := sk.add_bone(b)
		if PARENT[b] != "": sk.set_bone_parent(i, sk.find_bone(PARENT[b]))
	for b in BONES:
		var i := sk.find_bone(b)
		var gpos: Vector3 = J[b] * S - origin
		var ppos := Vector3.ZERO
		if PARENT[b] != "": ppos = J[PARENT[b]] * S - origin
		sk.set_bone_rest(i, Transform3D(Basis(), gpos - ppos))
		sk.set_bone_pose(i, sk.get_bone_rest(i))
	# الأوزان: كل نقطة لأقرب عظم (المسافة لخط العظم ناقص سُمكه)، ومزج ناعم بين العظم وجاره عند المفاصل
	J["HeadTop"] = Vector3(cx, bb.end.y, cz)
	for side in ["L", "R"]:
		J["Toe." + side] = J["Foot." + side] + Vector3(0.12 * H, -0.05 * H, 0)
		J["Tip." + side] = J["Hand." + side] + (J["Hand." + side] - J["LowerArm." + side]).normalized() * 0.08 * H
	var SEG := [  # عظم، من، إلى، سُمك
		["Head", "Head", "HeadTop", 0.075], ["Chest", "Chest", "Head", 0.13], ["Spine", "Spine", "Chest", 0.13], ["Hips", "Hips", "Spine", 0.12]]
	for side in ["L", "R"]:
		SEG.append(["UpperArm." + side, "UpperArm." + side, "LowerArm." + side, 0.05])
		SEG.append(["LowerArm." + side, "LowerArm." + side, "Hand." + side, 0.042])
		SEG.append(["Hand." + side, "Hand." + side, "Tip." + side, 0.035])
		SEG.append(["Thigh." + side, "Thigh." + side, "Shin." + side, 0.075])
		SEG.append(["Shin." + side, "Shin." + side, "Foot." + side, 0.058])
		SEG.append(["Foot." + side, "Foot." + side, "Toe." + side, 0.05])
	var seg_d := func(v: Vector3, a: Vector3, b: Vector3) -> float:
		var ab := b - a; var t := clampf((v - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		return v.distance_to(a + ab * t)
	var related := func(x: String, y: String) -> bool:
		return PARENT.get(x, "") == y or PARENT.get(y, "") == x
	var bw := func(v: Vector3) -> Array:
		var z := v.z - cz
		var best := ""; var bd := INF; var second := ""; var sd := INF
		for sg_ in SEG:
			var bn: String = sg_[0]
			# ما نعطي ذراع لنقطة بالجهة الثانية من الجسم، ولا رجل لنقطة فوق الورك بكثير
			if bn.ends_with(".L") and z < -0.02 * H: continue
			if bn.ends_with(".R") and z > 0.02 * H: continue
			if (bn.begins_with("Thigh") or bn.begins_with("Shin") or bn.begins_with("Foot")) and v.y > hipY + 0.06 * H: continue
			if (bn.contains("Arm") or bn.begins_with("Hand")) and absf(z) < armZ * 0.8: continue
			var d: float = seg_d.call(v, J[sg_[1]], J[sg_[2]]) - float(sg_[3]) * H
			if d < bd: second = best; sd = bd; best = bn; bd = d
			elif d < sd: second = bn; sd = d
		var blend := 0.04 * H
		if second != "" and related.call(best, second) and sd - bd < blend:
			var k := 0.5 + 0.5 * (sd - bd) / blend
			return [[best, second], [k, 1.0 - k]]
		return [[best], [1.0]]
	var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array()
	var B := PackedInt32Array(); var W := PackedFloat32Array()
	for i in s.pos.size():
		var v := s.pos[i]
		P.append(v * S - origin); N.append(s.nrm[i]); U.append(s.uv[i])
		var r: Array = bw.call(v)
		var names: Array = r[0]; var ws: Array = r[1]
		for j in 4:
			if j < names.size(): B.append(sk.find_bone(names[j])); W.append(ws[j])
			else: B.append(0); W.append(0.0)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_INDEX] = s.idx
	arr[Mesh.ARRAY_BONES] = B; arr[Mesh.ARRAY_WEIGHTS] = W
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, s.mat)
	var root := Node3D.new(); root.name = file
	root.add_child(sk); sk.owner = root
	var mi := MeshInstance3D.new(); mi.name = "Body"; mi.mesh = mesh
	sk.add_child(mi); mi.owner = root
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	# مسكة السلاح باليد اليمنى
	var ba := BoneAttachment3D.new(); ba.name = "HandR"; ba.bone_name = "Hand.R"
	sk.add_child(ba); ba.owner = root
	# حركات
	var ap := AnimationPlayer.new(); ap.name = "Anim"
	root.add_child(ap); ap.owner = root
	var lib := AnimationLibrary.new()
	var rest_dir := {}
	for side in ["L", "R"]:
		rest_dir["UpperArm." + side] = (J["LowerArm." + side] - J["UpperArm." + side]).normalized()
		rest_dir["LowerArm." + side] = (J["Hand." + side] - J["LowerArm." + side]).normalized()
	_rest_hips = sk.get_bone_rest(sk.find_bone("Hips")).origin
	for clip in ["idle", "walk", "run", "shoot", "throw", "hit", "aim_rpg", "salute", "sit"]:
		lib.add_animation(clip, _clip(clip, rest_dir))
	ap.add_animation_library("", lib)
	root.set_meta("height", 1.86)
	# مكان مسكة السلاح بوضعية البندقية والآر بي جي (نحسبه من نفس دوران العظام)
	for kind in ["rifle", "rpg"]:
		var pr: Array = _arm_pose(kind, "R")
		var sh: Vector3 = J["UpperArm.R"] * S - origin
		var el: Vector3 = J["LowerArm.R"] * S - origin
		var hd: Vector3 = J["Hand.R"] * S - origin
		var qu := _aim(rest_dir["UpperArm.R"], pr[0]); var ql := _aim(rest_dir["LowerArm.R"], pr[1])
		var hand := sh + qu * (el - sh) + ql * (hd - el)
		var pl: Array = _arm_pose(kind, "L")
		var shl: Vector3 = J["UpperArm.L"] * S - origin
		var ell: Vector3 = J["LowerArm.L"] * S - origin
		var hdl: Vector3 = J["Hand.L"] * S - origin
		var handl := shl + _aim(rest_dir["UpperArm.L"], pl[0]) * (ell - shl) + _aim(rest_dir["LowerArm.L"], pl[1]) * (hdl - ell)
		root.set_meta("grip_" + kind, hand)
		root.set_meta("grip2_" + kind, handl)
	root.set_meta("shoulder_r", J["UpperArm.R"] * S - origin)
	_save(root, file)

# اتجاه للعظم: دوران من اتجاه الراحة للاتجاه المطلوب (بإحداثيات المجسم، الوجه +X)
func _aim(rest: Vector3, want: Vector3) -> Quaternion:
	return Quaternion(rest.normalized(), want.normalized())

# وضعيات الذراعين لكل حركة (اتجاه العضد والساعد) — الجندي يواجه +X
func _arm_pose(kind: String, side: String) -> Array:
	var L := side == "L"
	match kind:
		"rifle":
			return [Vector3(0.45, -0.8, -0.15 if L else 0.25), Vector3(1, 0.05, -0.55 if L else -0.25)] if true else []
		"rpg":
			return [Vector3(0.25, 0.15, -0.2 if L else 0.3), Vector3(1, 0.25, -0.35 if L else -0.2)]
		"throw_up":
			return [Vector3(0.1, -0.9, 0.4) if L else Vector3(-0.6, 0.75, 0.05), Vector3(0.3, -1, 0.2) if L else Vector3(0.2, 1, 0)]
		"throw_out":
			return [Vector3(0.1, -0.9, 0.4) if L else Vector3(0.9, 0.35, 0.05), Vector3(0.3, -1, 0.2) if L else Vector3(1, 0.1, 0)]
		"salute":
			return [Vector3(0.05, -1, 0.25) if L else Vector3(0.6, 0.15, -0.75), Vector3(0.05, -1, 0.1) if L else Vector3(-0.2, 0.75, 0.6)]
		"down":
			return [Vector3(0.05, -1, 0.18 if L else -0.18), Vector3(0.12, -1, 0.05 if L else -0.05)]
	return [Vector3(0, -1, 0), Vector3(0, -1, 0)]

func _clip(name: String, rest_dir: Dictionary) -> Animation:
	var a := Animation.new()
	var tracks := {}
	var tr := func(bone: String) -> int:
		if tracks.has(bone): return tracks[bone]
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		tracks[bone] = t
		return t
	var key := func(bone: String, time: float, q: Quaternion) -> void:
		a.rotation_track_insert_key(tr.call(bone), time, q)
	var arms := func(time: float, kind: String, extra := Quaternion()) -> void:
		for side in ["L", "R"]:
			var p: Array = _arm_pose(kind, side)
			var qu := _aim(rest_dir["UpperArm." + side], p[0])
			var ql_global := _aim(rest_dir["LowerArm." + side], p[1])
			key.call("UpperArm." + side, time, extra * qu)
			key.call("LowerArm." + side, time, qu.inverse() * ql_global)
	var leg := func(time: float, side: String, swing: float, knee: float) -> void:
		key.call("Thigh." + side, time, Quaternion(Vector3.BACK, swing))
		key.call("Shin." + side, time, Quaternion(Vector3.BACK, -knee))
		key.call("Foot." + side, time, Quaternion(Vector3.BACK, -swing * 0.4 + knee * 0.5))
	match name:
		"idle", "aim_rpg":
			a.length = 2.4; a.loop_mode = Animation.LOOP_LINEAR
			for i in 5:
				var t := i * 0.6
				var br := sin(t / 2.4 * TAU) * 0.025
				key.call("Spine", t, Quaternion(Vector3.BACK, br))
				key.call("Chest", t, Quaternion(Vector3.BACK, -br * 0.5))
				key.call("Head", t, Quaternion(Vector3.UP, sin(t / 2.4 * TAU) * 0.08))
				arms.call(t, "rpg" if name == "aim_rpg" else "rifle")
				for sd in ["L", "R"]: leg.call(t, sd, 0.0, 0.05)
		"walk", "run":
			var run := name == "run"
			a.length = 0.62 if run else 1.0; a.loop_mode = Animation.LOOP_LINEAR
			var amp := 0.62 if run else 0.42
			for i in 9:
				var f := i / 8.0; var t := f * a.length; var ph := f * TAU
				leg.call(t, "L", sin(ph) * amp, maxf(0.0, -cos(ph)) * (1.1 if run else 0.7) + 0.05)
				leg.call(t, "R", sin(ph + PI) * amp, maxf(0.0, -cos(ph + PI)) * (1.1 if run else 0.7) + 0.05)
				key.call("Hips", t, Quaternion(Vector3.UP, sin(ph) * 0.08))
				key.call("Spine", t, Quaternion(Vector3.BACK, -(0.12 if run else 0.04)))
				key.call("Chest", t, Quaternion(Vector3.UP, -sin(ph) * 0.06))
				arms.call(t, "rifle", Quaternion(Vector3.BACK, sin(ph) * 0.05))
			var pt := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(pt, NodePath("Skeleton3D:Hips"))
			for i in 9:
				var f2 := i / 8.0
				a.position_track_insert_key(pt, f2 * a.length, Vector3(0, absf(cos(f2 * TAU * 2)) * 0.04 - 0.02, 0) + _rest_hips)
		"shoot":
			a.length = 0.3
			for t in [0.0, 0.05, 0.3]:
				var k := 1.0 if t == 0.05 else 0.0
				arms.call(t, "rifle", Quaternion(Vector3.BACK, k * 0.12))
				key.call("Chest", t, Quaternion(Vector3.BACK, k * 0.06))
		"throw":
			a.length = 0.7
			arms.call(0.0, "rifle"); arms.call(0.25, "throw_up"); arms.call(0.45, "throw_out"); arms.call(0.7, "rifle")
			key.call("Chest", 0.0, Quaternion()); key.call("Chest", 0.25, Quaternion(Vector3.BACK, 0.25)); key.call("Chest", 0.45, Quaternion(Vector3.BACK, -0.3)); key.call("Chest", 0.7, Quaternion())
		"hit":
			a.length = 0.35
			for t in [0.0, 0.08, 0.35]:
				var k := 1.0 if t == 0.08 else 0.0
				key.call("Spine", t, Quaternion(Vector3.BACK, k * 0.3))
				key.call("Head", t, Quaternion(Vector3.BACK, k * 0.3))
				arms.call(t, "rifle")
		"salute":
			a.length = 1.0; a.loop_mode = Animation.LOOP_LINEAR
			arms.call(0.0, "salute"); arms.call(1.0, "salute")
			for sd in ["L", "R"]: leg.call(0.0, sd, 0.0, 0.0)
		"sit":
			a.length = 1.0; a.loop_mode = Animation.LOOP_LINEAR
			for t in [0.0, 1.0]:
				for sd in ["L", "R"]:
					key.call("Thigh." + sd, t, Quaternion(Vector3.BACK, 1.5))
					key.call("Shin." + sd, t, Quaternion(Vector3.BACK, -1.5))
				arms.call(t, "down")
	return a

var _rest_hips := Vector3.ZERO
var _phase := "build"
var _matcache := {}

# الصور: بالمرحلة الأولى نحفظها ملفات PNG (Godot يضغطها بالاستيراد)، وبالثانية نربط الخامة بالملف المضغوط
const TEX_PROPS := ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "emission_texture", "orm_texture", "ao_texture"]
func _ext_mat(file: String, m: Material) -> Material:
	if not (m is BaseMaterial3D): return m
	if _matcache.has(file): return _matcache[file]
	var c: BaseMaterial3D = m.duplicate()
	for prop in TEX_PROPS:
		var t = c.get(prop)
		if t == null: continue
		var path := OUT + "tex/%s_%s.png" % [file, prop.trim_suffix("_texture")]
		if _phase == "tex":
			var img: Image = (t as Texture2D).get_image()
			if img.is_compressed(): img.decompress()
			if img.get_width() > 2048: img.resize(2048, 2048 * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
			img.save_png(ProjectSettings.globalize_path(path))
			c.set(prop, null)
		else:
			c.set(prop, load(path) if ResourceLoader.exists(path) else null)
	_matcache[file] = c
	return c
