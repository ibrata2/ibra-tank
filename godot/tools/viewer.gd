# عارض للفحص: يصف المجسمات ويصور  — godot --path . --script res://tools/viewer.gd -- --out=x.png --set=tanks
extends SceneTree
var out := "user://view.png"
var frames := 0
func _init():
	var set_ := "tanks"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--set="): set_ = a.substr(6)
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_SKY; var sky := Sky.new(); sky.sky_material = ProceduralSkyMaterial.new(); e.sky = sky
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ssao_enabled = true
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, -30, 0); sun.shadow_enabled = true; w.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 60); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.75, 0.65, 0.5); pm.material = gm; w.add_child(g)
	var cam := Camera3D.new(); w.add_child(cam)
	var items: Array = []
	match set_:
		"tanks": items = ["tank0", "tank1", "tank2", "tank3", "tank4"]
		"veh": items = ["suv", "truck", "apc", "heli0", "heli1"]
		"weap": items = ["weapon_rifle", "weapon_mg", "weapon_rpg", "weapon_sniper"]
		"sold2": items = ["soldier_iq_1:idle", "enemy_heavy:aim_rpg"]
		"sold": items = ["soldier_iq_1:idle", "soldier_iq_2:walk", "enemy_fighter:run", "enemy_heavy:aim_rpg", "enemy_sniper:throw", "enemy_officer:salute", "sold_hassan:idle"]
		"props": items = ["bld_house", "bld_shops", "bld_shanasheel", "lm_ziggurat", "tree_eucalyptus", "rocks_set", "st_sandbags"]
	var x := 0.0
	for it in items:
		var nm: String = it.get_slice(":", 0)
		var ps: PackedScene = load("res://gen/%s.scn" % nm)
		var n: Node3D = ps.instantiate(); w.add_child(n)
		var L: float = n.get_meta("length", n.get_meta("size", Vector3(2, 2, 2)).x if n.has_meta("size") else 2.0)
		x += L * 0.5 + 1.5
		n.position = Vector3(x, 0, 0)
		if nm.begins_with("heli"): n.position.y = 2
		x += L * 0.5 + 1.5
		if ":" in it:
			var ap: AnimationPlayer = n.get_node("Anim"); ap.play(it.get_slice(":", 1)); ap.seek(0.3, true)
			var rpg: bool = it.ends_with("rpg")
			var wpn: Node3D = load("res://gen/weapon_%s.scn" % ("rpg" if rpg else "rifle")).instantiate(); n.add_child(wpn)
			var g1: Vector3 = n.get_meta("grip_" + ("rpg" if rpg else "rifle")); var g2: Vector3 = n.get_meta("grip2_" + ("rpg" if rpg else "rifle"))
			var dir := Vector3(1, -0.04, 0).normalized() if not rpg else Vector3(1, 0.05, 0).normalized()
			var zx := dir.cross(Vector3.UP).normalized(); var yx := zx.cross(dir)
			wpn.transform = Transform3D(Basis(dir, yx, zx), (g1 + g2) * 0.5)
	var span := x
	var h := 4.0 if not set_.begins_with("sold") else 1.2
	if set_ == "weap": h = 0.3
	cam.transform = Transform3D(Basis(), Vector3(span * 0.5, h + span * 0.12, span * 0.62 + 4)).looking_at(Vector3(span * 0.5, h * 0.6, 0))
	cam.fov = 40
func _process(_d):
	frames += 1
	if frames == 30:
		root.get_viewport().get_texture().get_image().save_png(out); print("SHOT ", out); quit()
	return false
