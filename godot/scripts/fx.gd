# المؤثرات: آلاف الجزيئات بأربع طبقات (دخان، غبار، نار، شرار) + ومضات ضوء + آثار حروق + شظايا فيزيائية (Jolt)
class_name FX
extends Node3D

const MAX := {"smoke": 1400, "fire": 700, "spark": 900, "flash": 120}
var layers := {}   # tex -> {mmi, list: Array of particles}
var lights: Array[OmniLight3D] = []
var light_t: Array = []
var _li := 0
var debris: Array = []
var debris_pool: Array = []
var debris_mesh: Array[Mesh] = []
var debris_mats: Array[Material] = []
var max_debris := 260
var decals: Array[Decal] = []
var _di := 0
var world: World
var mobile := false

func _ready() -> void:
	for k in MAX:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q
		mm.instance_count = MAX[k]; mm.visible_instance_count = 0
		var add: bool = k != "smoke"
		var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/particle_add.gdshader" if add else "res://shaders/particle.gdshader")
		mat.set_shader_parameter("tex", Art.smoke_tex() if k == "smoke" else (Art.fire_tex() if k == "fire" else (Art.spark_tex() if k == "spark" else Art.soft_dot())))
		if add: mat.render_priority = 1
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-5000, -500, -500), Vector3(10000, 1000, 1000))
		add_child(mmi)
		layers[k] = {"mm": mm, "list": []}
	# ومضات ضوء (انفجار، طلقة مدفع)
	for i in 8:
		var l := OmniLight3D.new(); l.light_energy = 0; l.omni_range = 20; l.shadow_enabled = false; add_child(l)
		lights.append(l); light_t.append([0.0, 0.0, 1.0])
	# شظايا: قطع حديد وحجر بأحجام مختلفة
	# قطع غير منتظمة (حجر/حديد) بدل صناديق: شكل مضلّع عشوائي
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for k in 6:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sz := Vector3(rng.randf_range(0.12, 0.32), rng.randf_range(0.06, 0.16), rng.randf_range(0.1, 0.26))
		var pts: Array[Vector3] = []
		for i in 8: pts.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * sz)
		var faces := [[0,1,2],[0,2,3],[0,3,4],[0,4,1],[5,2,1],[5,3,2],[5,4,3],[5,1,4],[6,0,1],[7,5,3]]
		for f in faces:
			var a: Vector3 = pts[f[0]]; var b: Vector3 = pts[f[1]]; var c: Vector3 = pts[f[2]]
			var n := (b - a).cross(c - a).normalized()
			if n.dot((a + b + c) / 3.0) < 0: n = -n; var tmp := b; b = c; c = tmp
			for v in [a, b, c]: st.set_normal(n); st.add_vertex(v)
		var m := st.commit(); m.set_meta("size", sz * 1.6); debris_mesh.append(m)
	for c in [Color(0.1, 0.09, 0.08), Color(0.2, 0.18, 0.15), Color(0.42, 0.36, 0.28), Color(0.55, 0.48, 0.38)]:
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.92; m.metallic = 0.25 if c.r < 0.25 else 0.0; debris_mats.append(m)

# p: x y z vx vy vz g drag life size0 size1 alpha color rot spin
func spawn(layer: String, p: Dictionary) -> void:
	var L: Dictionary = layers[layer]
	var list: Array = L.list
	if list.size() >= MAX[layer]: list.pop_front()
	var q := {"x": p.get("x", 0.0), "y": p.get("y", 0.0), "z": p.get("z", 0.0), "vx": p.get("vx", 0.0), "vy": p.get("vy", 0.0), "vz": p.get("vz", 0.0),
		"g": p.get("g", 0.0), "drag": p.get("drag", 0.0), "life": p.get("life", 1.0), "t": 0.0, "s0": p.get("size0", 1.0), "s1": p.get("size1", 1.0),
		"a": p.get("alpha", 1.0), "c": p.get("color", Color.WHITE), "r": p.get("rot", randf() * TAU), "spin": p.get("spin", randf_range(-0.6, 0.6))}
	list.append(q)

func _process(dt: float) -> void:
	for k in layers:
		var L: Dictionary = layers[k]; var list: Array = L.list; var mm: MultiMesh = L.mm
		var i := 0
		while i < list.size():
			var q: Dictionary = list[i]
			q.t += dt
			if q.t >= q.life: list.remove_at(i); continue
			q.vy -= q.g * dt
			var dr: float = exp(-q.drag * dt)
			q.vx *= dr; q.vy *= dr; q.vz *= dr
			q.x += q.vx * dt; q.y += q.vy * dt; q.z += q.vz * dt
			q.r += q.spin * dt
			i += 1
		mm.visible_instance_count = list.size()
		for j in list.size():
			var q: Dictionary = list[j]
			var f: float = q.t / q.life
			var s: float = lerpf(q.s0, q.s1, 1.0 - (1.0 - f) * (1.0 - f))
			var a: float = q.a * (1.0 - f * f) * minf(1.0, q.t * 12.0)
			mm.set_instance_transform(j, Transform3D(Basis(), Vector3(q.x, q.y, q.z)))
			var c: Color = q.c
			mm.set_instance_color(j, Color(c.r, c.g, c.b, a))
			mm.set_instance_custom_data(j, Color(s, q.r, 0, 0))
	for i in lights.size():
		var lt: Array = light_t[i]
		if lt[0] > 0:
			lt[0] -= dt
			lights[i].light_energy = lt[2] * maxf(0.0, lt[0] / lt[1]) ** 1.5
	_update_debris(dt)

func light(x: float, y: float, rng: float, life: float, col := Color(1, 0.7, 0.4), energy := 6.0) -> void:
	var l := lights[_li]; light_t[_li] = [life, life, energy]; _li = (_li + 1) % lights.size()
	l.position = Vector3(x, y, 1.5); l.omni_range = rng; l.light_color = col; l.light_energy = energy

# ------------------------------------------------------------------ مؤثرات جاهزة
func muzzle(x: float, y: float, dx: float, dy: float, size := 1.0) -> void:
	for i in int(4 + size * 4):
		var v := randf_range(2, 10) * size
		spawn("fire", {"x": x, "y": y, "vx": dx * v, "vy": dy * v, "life": 0.09 + randf() * 0.08, "size0": 0.9 * size, "size1": 0.2, "color": Color(1, 0.8, 0.5)})
	spawn("flash", {"x": x + dx * 0.3, "y": y + dy * 0.3, "life": 0.06, "size0": 2.4 * size, "size1": 1.2 * size, "color": Color(1, 0.85, 0.6), "alpha": 0.9})
	if size >= 0.9:
		for i in 10:
			var a := randf_range(-0.6, 0.6)
			spawn("smoke", {"x": x, "y": y, "vx": dx * randf_range(2, 9) + cos(a) * 1.2, "vy": dy * 4 + randf() * 1.2, "vz": randf_range(-1.5, 1.5), "drag": 2.2,
				"life": 1.4 + randf(), "size0": 0.6 * size, "size1": 3.2 * size, "alpha": 0.42, "color": Color(0.86, 0.83, 0.78)})
		light(x + dx, y, 18 * size, 0.1, Color(1, 0.75, 0.45), 5.0 * size)

func dust(x: float, y: float, col: Color, size := 1.0, vx := 0.0) -> void:
	for i in int(2 + size * 2):
		spawn("smoke", {"x": x + randf_range(-0.5, 0.5), "y": y + 0.2, "z": randf_range(-1.2, 1.2), "vx": vx + randf_range(-1, 1), "vy": randf_range(0.4, 1.6), "drag": 1.4,
			"life": 1.2 + randf() * 1.2, "size0": 0.5 * size, "size1": 2.6 * size, "alpha": 0.32, "color": col.lightened(0.15)})

func explosion(x: float, y: float, size := 1.0, debris_n := 5, dust_col = null) -> void:
	# كرة نار
	for i in int(16 + size * 18):
		var a := randf() * TAU; var v := randf_range(2, 10) * size
		spawn("fire", {"x": x, "y": y + 0.5 * size, "z": randf_range(-0.8, 0.8), "vx": cos(a) * v, "vy": absf(sin(a)) * v * 0.9 + 1.5, "vz": randf_range(-2, 2), "drag": 3.2,
			"life": 0.45 + randf() * 0.55, "size0": 2.8 * size, "size1": 0.9 * size, "color": Color(1, 0.72 - randf() * 0.3, 0.38)})
	# قلب الانفجار: كرة نار كبيرة تطلع لفوك
	for i in 5:
		spawn("fire", {"x": x + randf_range(-0.5, 0.5) * size, "y": y + 0.8 * size, "vy": randf_range(2, 5) * size, "drag": 2.0, "life": 0.7 + randf() * 0.4, "size0": 4.0 * size, "size1": 2.0 * size, "color": Color(1, 0.62, 0.3)})
	spawn("flash", {"x": x, "y": y + 0.8 * size, "life": 0.16, "size0": 10.0 * size, "size1": 5.0 * size, "color": Color(1, 0.85, 0.6), "alpha": 1.0})
	# شرار
	for i in int(12 + size * 16):
		var a := randf() * TAU; var v := randf_range(6, 22) * minf(size, 1.8)
		spawn("spark", {"x": x, "y": y + 0.3, "vx": cos(a) * v, "vy": absf(sin(a)) * v + 2, "vz": randf_range(-4, 4), "g": 16.0, "drag": 0.8,
			"life": 0.4 + randf() * 0.7, "size0": 0.22, "size1": 0.05, "color": Color(1, 0.8, 0.5)})
	# دخان أسود يطلع ويتوسع
	for i in int(8 + size * 10):
		var a := randf() * TAU
		spawn("smoke", {"x": x + cos(a) * size * 0.6, "y": y + 0.5 + randf() * size, "z": randf_range(-1, 1), "vx": cos(a) * 1.6 * size, "vy": randf_range(1.5, 4.0) * size, "vz": randf_range(-1, 1), "drag": 1.1,
			"life": 2.4 + randf() * 2.0 * size, "size0": 1.4 * size, "size1": 6.0 * size, "alpha": 0.62, "color": Color(0.17, 0.16, 0.15).lerp(Color(0.4, 0.37, 0.33), randf())})
	# غبار الأرض حلقة للجانبين
	if dust_col != null:
		for i in int(8 + size * 8):
			var s := -1.0 if i % 2 == 0 else 1.0
			spawn("smoke", {"x": x, "y": y + 0.2, "z": randf_range(-1.5, 1.5), "vx": s * randf_range(3, 9) * size, "vy": randf_range(0.5, 2.0), "drag": 2.0,
				"life": 1.6 + randf() * 1.6, "size0": 1.0 * size, "size1": 4.5 * size, "alpha": 0.45, "color": (dust_col as Color).lightened(0.1)})
	light(x, y + 1.5, 26 * size, 0.35, Color(1, 0.62, 0.3), 9.0 * size)
	for i in int(debris_n * (1.6 if not mobile else 1.0)): _debris(x, y + 0.5, size)

func scorch(x: float, y: float, r: float) -> void:
	if decals.size() < 40:
		var d := Decal.new(); d.texture_albedo = _scorch_tex(); d.modulate = Color(1, 1, 1, 0.85); d.cull_mask = 1
		d.upper_fade = 0.3; d.lower_fade = 0.3
		add_child(d); decals.append(d)
	var dc := decals[_di]; _di = (_di + 1) % 40
	dc.size = Vector3(r * 2.2, 4.0, r * 2.2); dc.position = Vector3(x, y, randf_range(-0.6, 0.6)); dc.rotation.y = randf() * TAU
	dc.visible = true

var _scorch: Texture2D
func _scorch_tex() -> Texture2D:
	if _scorch: return _scorch
	var n := FastNoiseLite.new(); n.frequency = 0.05; n.seed = 4
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf(1.0 - d * (1.0 + v * 0.6), 0, 1)
			img.set_pixel(x, y, Color(0.06, 0.05, 0.04, clampf(a * 1.4, 0, 0.92)))
	img.generate_mipmaps()
	_scorch = ImageTexture.create_from_image(img)
	return _scorch

# ------------------------------------------------------------------ شظايا Jolt
func _debris(x: float, y: float, size: float) -> void:
	var rb: RigidBody3D
	if debris.size() >= max_debris:
		rb = debris.pop_front().rb
	elif not debris_pool.is_empty():
		rb = debris_pool.pop_back()
	else:
		rb = RigidBody3D.new(); rb.collision_layer = 4; rb.collision_mask = 1 | 4
		var mi := MeshInstance3D.new(); mi.name = "M"; rb.add_child(mi)
		var cs := CollisionShape3D.new(); cs.name = "C"; cs.shape = BoxShape3D.new(); rb.add_child(cs)
		rb.continuous_cd = false; rb.can_sleep = true
		var pm := PhysicsMaterial.new(); pm.friction = 0.7; pm.bounce = 0.25; rb.physics_material_override = pm
		add_child(rb)
	var k := randi() % debris_mesh.size()
	var sc := randf_range(0.7, 1.4) * clampf(size, 0.6, 1.8)
	var mi: MeshInstance3D = rb.get_node("M"); mi.mesh = debris_mesh[k]; mi.material_override = debris_mats[randi() % debris_mats.size()]
	mi.scale = Vector3.ONE * sc
	var bx: BoxShape3D = rb.get_node("C").shape; bx.size = (debris_mesh[k].get_meta("size") as Vector3) * sc
	rb.mass = 2.0 * sc
	rb.visible = true; rb.freeze = false; rb.process_mode = Node.PROCESS_MODE_INHERIT
	rb.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * 6, randf() * 6, randf() * 6)), Vector3(x + randf_range(-0.6, 0.6), y + randf() * 0.8, randf_range(-0.8, 0.8)))
	var a := randf_range(0.15, PI - 0.15); var v := randf_range(5, 14) * minf(size, 1.6)
	rb.linear_velocity = Vector3(cos(a) * v, sin(a) * v + 3.0, randf_range(-3, 3))
	rb.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	rb.sleeping = false
	debris.append({"rb": rb, "life": randf_range(9.0, 14.0), "fire": randf() < 0.3})

func _update_debris(dt: float) -> void:
	var i := 0
	while i < debris.size():
		var d: Dictionary = debris[i]
		d.life -= dt
		var rb: RigidBody3D = d.rb
		if d.fire and d.life > 6.0 and randf() < dt * 14:
			spawn("smoke", {"x": rb.position.x, "y": rb.position.y + 0.2, "z": rb.position.z, "vy": 1.2, "drag": 0.6, "life": 1.0, "size0": 0.3, "size1": 1.4, "alpha": 0.45, "color": Color(0.2, 0.19, 0.18)})
		if d.life < 1.2: rb.get_node("M").position.y = -(1.2 - d.life) * 0.4
		if d.life <= 0 or rb.position.y < -40:
			rb.visible = false; rb.freeze = true; rb.process_mode = Node.PROCESS_MODE_DISABLED; rb.get_node("M").position.y = 0
			debris_pool.append(rb); debris.remove_at(i); continue
		i += 1

func clear() -> void:
	for k in layers: layers[k].list.clear(); layers[k].mm.visible_instance_count = 0
	for d in debris:
		var rb: RigidBody3D = d.rb
		rb.visible = false; rb.freeze = true; rb.process_mode = Node.PROCESS_MODE_DISABLED; debris_pool.append(rb)
	debris.clear()
	for dc in decals: dc.visible = false
