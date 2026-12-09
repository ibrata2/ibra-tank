# شكل سيارات وطائرات العدو: همر/شاحنة/مدرعة/هليكوبتر — عجلات تدور، مدفع يرتفع، مراوح تدور، احتراق
class_name VehicleModel
extends Node3D

var model: Node3D
var body: Node3D
var gun: Node3D
var muzzle: Node3D
var rotor: Node3D
var tail: Node3D
var wheels: Array[Node3D] = []
var length := 5.0

func setup(key: String, tint: Color, tint_k := 0.6) -> void:
	model = load("res://gen/%s.scn" % key).instantiate(); add_child(model)
	body = model.get_node("Body")
	gun = body.get_node_or_null("GunPivot")
	muzzle = gun.get_node("Muzzle") if gun else body.get_node_or_null("Muzzle")
	rotor = body.get_node_or_null("Rotor"); tail = body.get_node_or_null("TailRotor")
	var wr := model.get_node_or_null("Wheels")
	if wr:
		for w in wr.get_children(): wheels.append(w)
	length = model.get_meta("length", 5.0)
	if tint_k > 0:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m: BaseMaterial3D = (mi as MeshInstance3D).mesh.surface_get_material(0).duplicate()
			m.albedo_color = Color.WHITE.lerp(tint, tint_k) * 1.15
			(mi as MeshInstance3D).material_override = m

func set_facing(f: float) -> void: rotation.y = 0.0 if f > 0 else PI
func set_aim(a: float) -> void:
	if gun: gun.rotation.z = a
func spin_wheels(d: float) -> void:
	for w in wheels: w.rotation.z -= d / float(w.get_meta("r", 0.45))
func spin_rotors(dt: float, k := 1.0) -> void:
	if rotor: rotor.rotation.y += dt * 30.0 * k
	if tail: tail.rotation.z += dt * 40.0 * k
func muzzle_world() -> Vector3: return muzzle.global_position if muzzle else global_position + Vector3(0, 1.5, 0)
func burn() -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.11, 0.1, 0.09); m.roughness = 1.0; m.metallic = 0.2
	for mi in find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = m
