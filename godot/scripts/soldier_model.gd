# شكل الجندي: هيكل عظمي + حركات (وقوف/مشي/ركض/رمي/إصابة) + سلاح باليد + جسد فيزيائي (Ragdoll) عند الموت
class_name SoldierModel
extends Node3D

var root_model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var weapon: Node3D
var muzzle: Node3D
var kind := "rifle"
var cur := ""
var busy := 0.0
var dead := false
var sim: PhysicalBoneSimulator3D
var bones: Array[PhysicalBone3D] = []
var height := 1.86
var flash_t := 0.0
var _mats: Array = []

const WEAPON_SCENES := {"rifle": "weapon_rifle", "mg": "weapon_mg", "rpg": "weapon_rpg", "sniper": "weapon_sniper"}

func setup(model_key: String, weapon_kind: String, scale_k := 1.0) -> void:
	root_model = load("res://gen/%s.scn" % model_key).instantiate()
	add_child(root_model)
	root_model.scale = Vector3.ONE * scale_k
	height = 1.86 * scale_k
	skel = root_model.get_node("Skeleton3D")
	anim = root_model.get_node("Anim")
	kind = weapon_kind
	if WEAPON_SCENES.has(kind):
		weapon = load("res://gen/%s.scn" % WEAPON_SCENES[kind]).instantiate()
		root_model.add_child(weapon)
		var rpg := kind == "rpg"
		var g1: Vector3 = root_model.get_meta("grip_" + ("rpg" if rpg else "rifle"))
		var g2: Vector3 = root_model.get_meta("grip2_" + ("rpg" if rpg else "rifle"))
		var dir := Vector3(1, 0.05, 0).normalized() if rpg else Vector3(1, -0.04, 0).normalized()
		var zx := dir.cross(Vector3.UP).normalized(); var yx := zx.cross(dir)
		var len_ := 1.25 if rpg else (1.05 if kind == "mg" else (1.15 if kind == "sniper" else 0.92))
		weapon.transform = Transform3D(Basis(dir, yx, zx).scaled(Vector3.ONE * len_), (g1 + g2) * 0.5 - Vector3(0, 0.05, 0))
		muzzle = weapon.get_node_or_null("Muzzle")
	play("aim_rpg" if kind == "rpg" else "idle")

func play(n: String, blend := 0.18) -> void:
	if dead or busy > 0.0 or n == cur: return
	if n == "idle" and kind == "rpg": n = "aim_rpg"
	anim.play(n, blend); cur = n

func act(n: String) -> void:
	if dead: return
	if n == "shoot" and busy > 0.1: return
	anim.play(n, 0.06); cur = n
	busy = anim.get_animation(n).length * 0.9

func tick(dt: float, moving: float) -> void:
	if dead: return
	if busy > 0.0:
		busy -= dt
		if busy <= 0.0: cur = ""
	if busy <= 0.0:
		if absf(moving) > 2.6: play("run")
		elif absf(moving) > 0.05: play("walk")
		else: play("idle", 0.25)
	anim.speed_scale = clampf(absf(moving) / (2.2 if cur == "walk" else 4.0), 0.7, 1.6) if cur in ["walk", "run"] else 1.0
	if flash_t > 0.0:
		flash_t -= dt
		scale = Vector3.ONE * (1.06 if flash_t > 0 else 1.0)

func hit_flash() -> void:
	flash_t = 0.12

func muzzle_pos() -> Vector3:
	if muzzle: return muzzle.global_position
	return global_position + Vector3(0.6 * signf(global_transform.basis.x.x), 1.4, 0)

func set_facing(f: float) -> void:
	rotation.y = 0.0 if f > 0 else PI

# ------------------------------------------------------------------ الجسد الفيزيائي
const RAG := [  # عظم، عظم النهاية (لطول الكبسولة)، نصف القطر، نوع المفصل
	["Hips", "Spine", 0.14, 0], ["Spine", "Chest", 0.13, 1], ["Chest", "Head", 0.15, 1], ["Head", "", 0.11, 1],
	["UpperArm.L", "LowerArm.L", 0.05, 1], ["LowerArm.L", "Hand.L", 0.045, 2], ["UpperArm.R", "LowerArm.R", 0.05, 1], ["LowerArm.R", "Hand.R", 0.045, 2],
	["Thigh.L", "Shin.L", 0.075, 1], ["Shin.L", "Foot.L", 0.06, 2], ["Thigh.R", "Shin.R", 0.075, 1], ["Shin.R", "Foot.R", 0.06, 2]]

func ragdoll(impulse: Vector3, spin := 0.0) -> void:
	if dead: return
	dead = true
	anim.stop()
	# الوضعية الحالية للعظام = بداية السقوط (حتى ما ينط لوضعية الراحة)
	sim = PhysicalBoneSimulator3D.new(); skel.add_child(sim)
	var sg := skel.global_transform
	for r in RAG:
		var bi := skel.find_bone(r[0]); if bi < 0: continue
		var bp := skel.get_bone_global_pose(bi)
		var a := bp.origin
		var b: Vector3
		if r[1] != "": b = skel.get_bone_global_pose(skel.find_bone(r[1])).origin
		else: b = a + bp.basis.y * 0.22
		var axis := b - a; var L := maxf(axis.length(), 0.05)
		var yb := axis / L
		var xb := yb.cross(Vector3.FORWARD); if xb.length() < 0.1: xb = yb.cross(Vector3.RIGHT)
		xb = xb.normalized(); var zb := xb.cross(yb).normalized()
		var body_basis := Basis(xb, yb, zb)
		var center := (a + b) * 0.5
		var pb := PhysicalBone3D.new(); pb.name = "PB_" + r[0]; pb.bone_name = r[0]
		pb.mass = 4.0 if r[0] in ["Hips", "Spine", "Chest"] else 1.6
		pb.friction = 0.8; pb.bounce = 0.05
		pb.linear_damp = 0.15; pb.angular_damp = 1.6
		pb.collision_layer = 2; pb.collision_mask = 1 | 4
		# body_offset: من مركز الجسم لمكان العظم
		pb.body_offset = Transform3D(body_basis, center).affine_inverse() * Transform3D(bp.basis, a)
		pb.body_offset = pb.body_offset.affine_inverse()
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE if r[3] == 0 else (PhysicalBone3D.JOINT_TYPE_CONE if r[3] == 1 else PhysicalBone3D.JOINT_TYPE_HINGE)
		pb.joint_offset = Transform3D(Basis(), body_basis.inverse() * (a - center))
		if r[3] == 1:
			pb.set("joint_constraints/swing_span", 50.0); pb.set("joint_constraints/twist_span", 25.0)
		elif r[3] == 2:
			pb.set("joint_constraints/angular_limit_enabled", true)
			pb.set("joint_constraints/angular_limit_upper", 5.0); pb.set("joint_constraints/angular_limit_lower", -110.0)
		var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
		cap.radius = r[2] * (scale.x if scale.x > 0 else 1.0) * root_model.scale.x; cap.height = maxf(L, cap.radius * 2.0 + 0.01)
		cs.shape = cap; pb.add_child(cs)
		sim.add_child(pb)
		pb.global_transform = sg * Transform3D(body_basis, center)
		bones.append(pb)
	sim.physical_bones_start_simulation()
	for pb in bones:
		var k := 1.0 if pb.bone_name in ["Chest", "Spine", "Head"] else 0.55
		pb.linear_velocity = impulse * k
		pb.angular_velocity = Vector3(0, 0, spin) * k
	if weapon:
		# السلاح يطيح من إيده
		var wt := weapon.global_transform
		root_model.remove_child(weapon)
		var rb := RigidBody3D.new(); rb.collision_layer = 4; rb.collision_mask = 1
		var cs2 := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.9, 0.12, 0.08); cs2.shape = bx
		rb.add_child(cs2); rb.add_child(weapon); weapon.transform = Transform3D.IDENTITY
		get_parent().add_child(rb); rb.global_transform = wt
		rb.linear_velocity = impulse * 0.8 + Vector3(0, 2, 0); rb.angular_velocity = Vector3(randf() * 6, randf() * 6, randf() * 10)
		weapon = rb

func freeze_ragdoll() -> void:
	if sim: sim.physical_bones_stop_simulation()
