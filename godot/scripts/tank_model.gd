# شكل الدبابة: يحمّل عائلة الدبابة حسب المستوى (T-62 ← أبرامز ← T-90 ← SEP ← المستقبلية)
# ويحرك البرج والسبطانة والعجلات والجنزير والنوابض، والعلم العراقي على البرج
class_name TankModel
extends Node3D

var fam := -1
var tier := 0
var model: Node3D
var sprung: Node3D
var turret: Node3D
var gun: Node3D
var muzzle: Node3D
var wheels: Array[Node3D] = []
var track: MeshInstance3D
var gun_base_x := 0.0
var player := true
var tint := Color.WHITE
var _pitch := 0.0; var _pv := 0.0; var _h := 0.0; var _hv := 0.0
var flag: MeshInstance3D
var length := 7.0

func setup(is_player: bool, tint_col := Color.WHITE) -> void:
	player = is_player; tint = tint_col

func set_tier(n: int) -> void:
	tier = clampi(n, 0, 24)
	var f := mini(4, tier / 5)
	if f == fam: return
	fam = f
	# الجنود الراكبين ينتقلون للدبابة الجديدة (ما ينحذفون ويه القديمة)
	var riders: Array = []
	if sprung:
		for c in sprung.get_children():
			if c is SoldierModel: riders.append([c, c.position]); sprung.remove_child(c)
	if model: model.queue_free()
	model = load("res://gen/tank%d.scn" % f).instantiate()
	add_child(model)
	sprung = model.get_node("Sprung"); turret = sprung.get_node("Turret"); gun = turret.get_node("GunPivot"); muzzle = gun.get_node("Muzzle")
	for r in riders: sprung.add_child(r[0]); r[0].position = r[1]
	gun_base_x = gun.position.x
	length = model.get_meta("length", 7.0)
	wheels.clear()
	for w in model.get_node("Wheels").get_children(): wheels.append(w)
	track = model.get_node_or_null("Track")
	if track:
		var src: BaseMaterial3D = track.mesh.surface_get_material(0)
		var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/track.gdshader")
		tm.set_shader_parameter("albedo_tex", src.albedo_texture)
		var T: Array = track.get_meta("trk")
		tm.set_shader_parameter("trk", Vector4(T[0], T[1], T[2], T[3]))
		tm.set_shader_parameter("pitch", track.get_meta("pitch"))
		tm.set_shader_parameter("S", model.get_meta("scale", 8.0))
		if not player: tm.set_shader_parameter("tint", Color.WHITE.lerp(tint, 0.65) * 1.15)
		track.material_override = tm
		track.extra_cull_margin = 2.0
	if not player:
		# دبابة العدو: نفس المجسم بلون العدو (مزج مع لون البيئة)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if mi.name == "Track": continue
			var m: BaseMaterial3D = (mi as MeshInstance3D).mesh.surface_get_material(0).duplicate()
			m.albedo_color = Color.WHITE.lerp(tint, 0.65) * 1.15
			(mi as MeshInstance3D).material_override = m
	if player:
		_add_flag()

func _add_flag() -> void:
	var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.02; cm.bottom_radius = 0.03; cm.height = 2.2
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.8, 0.8, 0.8); pm.metallic = 0.8; pm.roughness = 0.4; cm.material = pm
	pole.mesh = cm
	var tb := AABB()
	var tm: MeshInstance3D = turret.get_node_or_null("TurretMesh")
	if tm: tb = tm.get_aabb()
	var base := Vector3(tb.position.x + tb.size.x * 0.12, tb.end.y - 0.1, tb.position.z + tb.size.z * 0.75)
	pole.position = base + Vector3(0, 1.1, 0); turret.add_child(pole)
	flag = MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1.1, 0.72); q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 10; q.subdivide_depth = 3; q.center_offset = Vector3(-0.55, 0, 0)
	var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/flag.gdshader"); fm.set_shader_parameter("flag_tex", Art.iraq_flag())
	flag.mesh = q; flag.material_override = fm
	flag.position = base + Vector3(0, 1.82, 0); turret.add_child(flag)

func set_facing(f: float) -> void:
	rotation.y = 0.0 if f > 0 else PI

func set_aim(a: float) -> void:
	if gun: gun.rotation.z = a

func recoil(k: float) -> void:
	if gun: gun.position.x = gun_base_x - minf(k, 1.0) * 0.45

var _trk_off := 0.0
func spin_wheels(d: float) -> void:
	for w in wheels:
		w.rotation.z -= d / float(w.get_meta("r", 0.4))
	if track and track.material_override is ShaderMaterial:
		_trk_off += d / float(model.get_meta("scale", 8.0))
		(track.material_override as ShaderMaterial).set_shader_parameter("off", _trk_off)

func wind(speed: float) -> void:
	if flag: (flag.material_override as ShaderMaterial).set_shader_parameter("wind", clampf(absf(speed) / 6.0, 0.2, 1.4))

# نوابض: التسارع يرفع المقدمة، والمطبات تهز البدن فوق العجلات
func suspension(dt: float, accel: float, bump: float) -> void:
	if not sprung: return
	var h := minf(dt, 1.0 / 30.0)
	var target := clampf(accel, -12.0, 12.0) * 0.0065
	_pv += (90.0 * (target - _pitch) - 9.0 * _pv) * h; _pitch += _pv * h
	_hv += (140.0 * (bump * 0.55 - _h) - 12.0 * _hv) * h; _h += _hv * h
	sprung.rotation.z = _pitch
	sprung.position.y = _h

func muzzle_world() -> Vector3: return muzzle.global_position if muzzle else global_position
func breech_world() -> Vector3: return gun.global_position if gun else global_position

func burn() -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.11, 0.1, 0.09); m.roughness = 1.0; m.metallic = 0.2
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi != flag: (mi as MeshInstance3D).material_override = m
	if flag: flag.visible = false
