# عالم المرحلة: الأرض (نفس معادلة الارتفاع بنسخة الويب)، السما، الإضاءة، المي، المباني والأشجار والمعالم
class_name World
extends Node3D

var biome: Dictionary
var time: Dictionary
var region: Dictionary
var biome_id := "desert"
var length := 400.0
var seeds := [0.0, 0.0, 0.0, 0.0]
var hills := 1.0
var water := ""        # river | marsh
var water_y := -1.3
var street := false
var night := false

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var weather: GPUParticles3D
var flags: Array = []
var content: Node3D
var _scene_cache := {}
var quality := "high"
# ضوضاء إجرائية للأرض البعيدة (كثبان، تلال، صخور) — من نفس seed المرحلة فتبقى ثابتة
var terrain_mat: ShaderMaterial
var dune_noise := FastNoiseLite.new()
var hill_noise := FastNoiseLite.new()

static var flag_tex: Texture2D

func _ready() -> void:
	var we := WorldEnvironment.new(); add_child(we)
	env = Environment.new(); we.environment = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_sky_affect = 0.35
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	sun = DirectionalLight3D.new(); add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.06; sun.directional_shadow_split_2 = 0.18; sun.directional_shadow_split_3 = 0.45
	sun.shadow_blur = 1.2; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 0.6
	content = Node3D.new(); add_child(content)

func apply_quality(q: String) -> void:
	quality = q
	if terrain_mat: terrain_mat.set_shader_parameter("noise_q", 0.0 if q == "low" else 1.0)
	var hi := q == "high"
	env.ssao_enabled = q != "low"; env.ssao_radius = 1.6; env.ssao_intensity = 2.2; env.ssao_power = 1.6
	env.ssil_enabled = hi
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = hi
	env.volumetric_fog_density = 0.0016; env.volumetric_fog_length = 120.0; env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_anisotropy = 0.55
	sun.shadow_enabled = q != "low"
	sun.directional_shadow_max_distance = 160.0 if hi else 100.0
	get_viewport().msaa_3d = Viewport.MSAA_4X if hi else (Viewport.MSAA_2X if q == "medium" else Viewport.MSAA_DISABLED)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q != "high" else Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if q != "low" else 0.75

# ------------------------------------------------------------------ الارتفاع (منسوخ من world.js)
func height_at(x: float) -> float:
	var s := seeds; var h := hills
	var y := h * (1.4 * sin(x * 0.028 + s[0]) + 0.7 * sin(x * 0.071 + s[1]) + 0.22 * sin(x * 0.19 + s[2]))
	var flat := clampf((x - 4.0) / 20.0, 0.0, 1.0) * clampf((length + 10.0 - x) / 20.0, 0.0, 1.0)
	return y * flat

func far_height(x: float, z: float) -> float:
	var az := absf(z)
	var k := smoothstep(5.0, 40.0, az)
	var b := 0.4 if biome_id == "city" else (1.8 if biome_id == "mountains" else 1.0)
	# تلال كبيرة (FBM) + كثبان حادة القمة (Ridged) بالصحرا، أو صخور متكسرة بالجبال — بدل موجات sin المتكررة
	var big := hill_noise.get_noise_2d(x, z)
	var fine := dune_noise.get_noise_2d(x, z)
	var shape := 0.0
	if biome_id == "desert" or biome_id == "ice":
		var r := 1.0 - absf(fine); shape = (r * r) * 2.6 - 0.9  # قمم كثبان حادة وبطون ناعمة
	elif biome_id == "mountains":
		shape = absf(fine) * 3.2
	else:
		shape = fine * 1.2
	var y := k * b * (big * 5.2 + shape + 1.2 * sin(x * 0.013 - z * 0.05)) * (1.4 if z < 0 else 0.35)
	if water == "river":
		var w := smoothstep(11.0, 15.0, -z) * (1.0 - smoothstep(30.0, 35.0, -z))
		y = y * (1.0 - w) - 3.2 * w - height_at(x) * w
	elif water == "marsh":
		var w2 := smoothstep(4.5, 8.0, az)
		var island := maxf(0.0, sin(x * 0.045 + z * 0.11 + seeds[2]) * sin(z * 0.07 - x * 0.02)) * 3.2
		y = y * (1.0 - w2) * 0.3 + w2 * (-2.2 + island) - height_at(x) * w2
	return y

func _setup_noise(seed_: int) -> void:
	hill_noise.seed = seed_; hill_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hill_noise.frequency = 0.012; hill_noise.fractal_type = FastNoiseLite.FRACTAL_FBM; hill_noise.fractal_octaves = 4
	hill_noise.fractal_lacunarity = 2.1; hill_noise.fractal_gain = 0.48
	dune_noise.seed = seed_ + 77; dune_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	dune_noise.frequency = 0.035; dune_noise.fractal_type = FastNoiseLite.FRACTAL_FBM; dune_noise.fractal_octaves = 3
	# الكثبان أطول بعكس الريح: نمطّ الإحداثيات بالـ domain warp الداخلي
	dune_noise.domain_warp_enabled = true; dune_noise.domain_warp_amplitude = 18.0; dune_noise.domain_warp_frequency = 0.01

func ground_y(x: float, z: float) -> float: return height_at(x) + far_height(x, z)
func slope_at(x: float, d := 2.8) -> float: return atan2(height_at(x + d) - height_at(x - d), d * 2.0)

# ------------------------------------------------------------------ بناء المرحلة
func build(L: int, len_: float, seed_: int) -> void:
	for c in content.get_children(): c.queue_free()
	flags.clear()
	var E := Data.level_env(L)
	biome = E.biome; biome_id = E.biome_id; time = E.time; region = E.region
	night = time.get("night", false)
	length = len_
	var R := Data.rng(seed_)
	seeds = [R.f() * 6, R.f() * 6, R.f() * 6, R.f() * 6]
	_setup_noise(seed_)
	hills = biome.hills
	var F: Array = region.get("features", [])
	street = "street" in F
	water = "marsh" if "marsh" in F else ("river" if "river" in F else "")
	water_y = -0.75 if water == "marsh" else -1.3
	_lighting()
	_terrain()
	_collision()
	_skyline()
	if water != "": _water()
	_props(R, F)
	_weather()

func _lighting() -> void:
	var T := time
	var elev := deg_to_rad(T.sun_elev); var az := deg_to_rad(T.sun_az)
	sun.rotation = Vector3(-elev, az, 0)
	sun.light_color = T.sun; sun.light_energy = T.sun_e
	sun.light_volumetric_fog_energy = 1.4 if not night else 0.4
	sky_mat.set_shader_parameter("top_col", T.sky_top)
	sky_mat.set_shader_parameter("hor_col", T.sky_hor)
	sky_mat.set_shader_parameter("ground_col", T.ground_hor)
	sky_mat.set_shader_parameter("sun_col", T.sun)
	sky_mat.set_shader_parameter("night", 1.0 if night else 0.0)
	sky_mat.set_shader_parameter("cloud_col", Color(1, 0.86, 0.75) if T.name == "غروب" or T.name == "فجر" else (Color(0.25, 0.28, 0.36) if night else Color(1, 1, 1)))
	sky_mat.set_shader_parameter("cloud_k", 0.35 if biome_id == "desert" else 0.6)
	env.ambient_light_energy = T.amb
	env.ambient_light_sky_contribution = 0.85
	var fogc: Color = T.fog.lerp(biome.fog, 0.08 if night else 0.35)
	env.fog_light_color = fogc
	env.fog_density = T.fog_d * 0.75
	env.fog_aerial_perspective = 0.35
	env.fog_height = -6.0; env.fog_height_density = 0.0
	env.volumetric_fog_albedo = fogc
	env.volumetric_fog_emission = fogc * (0.02 if night else 0.06)
	env.tonemap_exposure = T.exposure
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08 if not night else 0.9

# أرض بشبكة أكثف قرب طريق اللعب
func _terrain() -> void:
	var x0 := -130.0; var x1 := length + 170.0
	var zs := PackedFloat32Array([-170, -140, -115, -95, -78, -64, -52, -43, -36, -30, -25, -21, -17.5, -14.5, -12, -10, -8.2, -6.6, -5.2, -4, -3, -2.2, -1.5, -0.8, 0,
		0.8, 1.5, 2.2, 3, 4, 5.2, 6.6, 8.2, 10, 12, 14.5, 17.5, 21, 25, 30, 36, 43, 52, 64, 80, 100, 125])
	var nx := int((x1 - x0) / 1.25) + 1
	var verts := PackedVector3Array(); var norms := PackedVector3Array(); var uvs := PackedVector2Array(); var idx := PackedInt32Array()
	var nz := zs.size()
	verts.resize(nx * nz); norms.resize(nx * nz); uvs.resize(nx * nz)
	for j in nz:
		var z: float = zs[j]
		for i in nx:
			var x := x0 + i * 1.25
			var y := ground_y(x, z)
			var k := j * nx + i
			verts[k] = Vector3(x, y, z)
			var e := 0.6
			var n := Vector3(ground_y(x - e, z) - ground_y(x + e, z), 2.0 * e, ground_y(x, z - e) - ground_y(x, z + e)).normalized()
			norms[k] = n
			uvs[k] = Vector2(x, z)
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i; var b := a + 1; var c := a + nx; var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("ground_tex", load("res://textures/ground_%s.jpg" % _ground_photo()))
	mat.set_shader_parameter("tint", biome.tint)
	mat.set_shader_parameter("track_col", biome.track)
	mat.set_shader_parameter("tint_k", 0.12 if biome_id in ["city", "ruins", "ice"] else 0.3)
	mat.set_shader_parameter("snow", 1.0 if biome_id == "ice" else 0.0)
	mat.set_shader_parameter("wet_y", water_y if water != "" else -100.0)
	mat.set_shader_parameter("uv_scale", 0.085 if biome_id == "city" else 0.11)
	# ضوضاء الأرض حسب البيئة
	mat.set_shader_parameter("ripple", {"desert": 1.0, "ice": 0.35, "marsh": 0.0}.get(biome_id, 0.0))
	mat.set_shader_parameter("pebbles", {"desert": 0.5, "countryside": 0.6, "palms": 0.5, "mountains": 1.0, "ruins": 0.8, "marsh": 0.3}.get(biome_id, 0.0))
	mat.set_shader_parameter("patch_col", {"desert": Color(0.86, 0.58, 0.38), "countryside": Color(0.62, 0.6, 0.38), "palms": Color(0.6, 0.62, 0.4), "mountains": Color(0.62, 0.6, 0.58), "ice": Color(0.85, 0.88, 0.95)}.get(biome_id, Color(0.75, 0.7, 0.62)))
	mat.set_shader_parameter("noise_q", 0.0 if quality == "low" else 1.0)
	terrain_mat = mat
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.name = "Terrain"
	content.add_child(mi)

func _ground_photo() -> String:
	if biome_id == "desert" and ("الناصرية" in region.name or "السماوة" in region.name): return "cracked"
	return {"desert": "sand", "palms": "grass", "countryside": "grass", "marsh": "cracked", "city": "asphalt", "ruins": "rubble", "mountains": "rock", "ice": "snow"}.get(biome_id, "sand")

# أرض فيزيائية للشظايا والجثث (Jolt): شبكة ارتفاع حول طريق اللعب
func _collision() -> void:
	var x0 := -40.0; var x1 := length + 60.0
	var w := int(x1 - x0) + 1; var d := 61
	var hs := HeightMapShape3D.new(); hs.map_width = w; hs.map_depth = d
	var data := PackedFloat32Array(); data.resize(w * d)
	for j in d:
		for i in w:
			data[j * w + i] = ground_y(x0 + i, -30.0 + j)
	hs.map_data = data
	var body := StaticBody3D.new(); body.name = "Ground"; body.collision_layer = 1; body.collision_mask = 0
	var cs := CollisionShape3D.new(); cs.shape = hs
	cs.position = Vector3(x0 + (w - 1) * 0.5, 0, 0)
	body.add_child(cs); content.add_child(body)
	var pm := PhysicsMaterial.new(); pm.friction = 0.85; pm.bounce = 0.1; body.physics_material_override = pm

# صورة الأفق (بغداد، كثبان، نخيل، جبال، أهوار) مثل نسخة الويب
const SKY_PHOTO := {"city": ["baghdad", 301.0 / 2048, 0.64, 34.0, 3.0], "ruins": ["baghdad", 301.0 / 2048, 0.64, 34.0, 3.0], "desert": ["dunes", 320.0 / 2048, 0.3, 16.0, 2.0],
	"palms": ["palms", 470.0 / 2048, 0.42, 26.0, 2.0], "countryside": ["palms", 470.0 / 2048, 0.42, 26.0, 4.0], "marsh": ["marsh", 345.0 / 2048, 0.42, 18.0, 0.0],
	"mountains": ["mountains", 458.0 / 2048, 0.62, 70.0, 10.0], "ice": ["mountains", 458.0 / 2048, 0.62, 70.0, 10.0]}
func _skyline() -> void:
	var P: Array = SKY_PHOTO.get(biome_id, SKY_PHOTO.desert)
	var H: float = P[3] / P[2]; var tile_w: float = H / P[1]; var W := length + 1600.0
	var q := QuadMesh.new(); q.size = Vector2(W, H)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/sky_%s.png" % P[0])
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_repeat = true
	m.uv1_scale = Vector3(W / tile_w, 1, 1)
	var tint := Color.WHITE.lerp(time.sky_hor, 0.35 if night else 0.18)
	if night: tint = tint * Color(0.3, 0.32, 0.4)
	elif time.name == "غروب": tint = tint.lerp(Color("#ffb48a"), 0.3)
	elif time.name == "فجر": tint = tint.lerp(Color("#ffc9a8"), 0.18)
	m.albedo_color = tint
	m.disable_fog = false
	m.disable_receive_shadows = true
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(length * 0.5, P[4] + P[3] - H * 0.5, -300)
	content.add_child(mi)

func _water() -> void:
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("water_tex", load("res://textures/water_%s.jpg" % ("marsh" if water == "marsh" else "river")))
	mat.set_shader_parameter("normal_tex", load("res://textures/water_n.jpg"))
	var bands := [[-36.0, -10.0]] if water == "river" else [[-170.0, -4.6], [4.6, 125.0]]
	for b in bands:
		var pm := PlaneMesh.new(); pm.size = Vector2(length + 300, b[1] - b[0]); pm.subdivide_width = 120; pm.subdivide_depth = 8
		var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = mat
		mi.position = Vector3(length * 0.5, water_y, (b[0] + b[1]) * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		content.add_child(mi)

# ------------------------------------------------------------------ الأغراض
func scene(key: String) -> PackedScene:
	if not _scene_cache.has(key):
		_scene_cache[key] = load("res://gen/%s.scn" % key) if ResourceLoader.exists("res://gen/%s.scn" % key) else null
	return _scene_cache[key]

func spawn_static(key: String, pos: Vector3, rot_y := 0.0, s := 1.0, shadow := true) -> Node3D:
	var ps := scene(key)
	if ps == null: return null
	var n: Node3D = ps.instantiate()
	n.position = pos; n.rotation.y = rot_y; n.scale = Vector3.ONE * s
	if not shadow:
		for c in n.find_children("*", "GeometryInstance3D", true, false): (c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	content.add_child(n)
	return n

# تكرار نفس المجسم كثير (أشجار، صخور…) — MultiMesh وحدة لكل نوع حتى يبقى سريع
var _mm := {}
func _queue(key: String, xf: Transform3D, shadow: bool) -> void:
	var k := key + ("|s" if shadow else "|n")
	if not _mm.has(k): _mm[k] = []
	_mm[k].append(xf)
func _flush_multimesh() -> void:
	for k in _mm:
		var key: String = k.get_slice("|", 0)
		var mesh: Mesh
		if key == "palm": mesh = Art.palm_mesh()
		elif key == "reeds": mesh = Art.reeds_mesh()
		else:
			var ps := scene(key)
			if ps == null: continue
			var tmp: Node3D = ps.instantiate()
			var mi: MeshInstance3D = tmp.get_node("Mesh")
			mesh = mi.mesh; tmp.free()
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
		var list: Array = _mm[k]
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.ends_with("|s") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		content.add_child(mmi)
	_mm.clear()

const LANDMARKS := {"hadba": ["lm_hadba", -48.0, 220.0], "malwiya": ["lm_malwiya", -95.0, 300.0], "ziggurat": ["lm_ziggurat", -80.0, 280.0], "ishtar": ["lm_ishtar", -38.0, 240.0],
	"citadel": ["lm_citadel", -120.0, 360.0], "tower": ["lm_tower", -170.0, 420.0], "freedom": ["lm_freedom", -58.0, 260.0], "dalal": ["lm_dalal", -22.0, 230.0]}

func _props(R: Rng, F: Array) -> void:
	var reserved: Array = []
	var is_res := func(x: float) -> bool:
		for r in reserved:
			if x > r[0] and x < r[1]: return true
		return false
	var wet := func(x: float, z: float) -> bool: return water != "" and ground_y(x, z) < water_y + 0.6
	# معالم العراق
	for k in LANDMARKS:
		if not k in F: continue
		var c: Array = LANDMARKS[k]
		var x := 70.0
		while x < length + 60.0:
			var z: float = c[1]
			var y := ground_y(x, z) if k != "dalal" else water_y - 0.2
			spawn_static(c[0], Vector3(x, y - 0.3, z), 0.0, 1.0, z > -100)
			if z > -60: reserved.append([x - 26, x + 26])
			x += c[2]
	# سيطرة الجيش العراقي بالبداية
	spawn_static("bld_checkpoint", Vector3(-6, ground_y(-6, -3.4) - 0.05, -3.4), 0.0)
	_flag_pole(Vector3(-2.0, ground_y(-2, -2.8), -2.8), 7.0)
	# شارع: بيوت ومحلات وشناشيل متلاصقة + صف ثاني أعلى
	if street:
		var kinds := ["bld_house", "bld_shops", "bld_shops", "bld_office"]
		if "shanasheel" in F: kinds.append_array(["bld_shanasheel", "bld_shanasheel"])
		var x := -60.0
		while x < length + 120.0:
			if is_res.call(x + 4): x += 6; continue
			var key: String = R.pick(kinds)
			var w := _size(key).x * 0.98
			var d := _size(key).z
			var cx := x + w * 0.5; var z := -(4.4 + d * 0.5)
			var y := minf(ground_y(x, z), minf(ground_y(x + w, z), ground_y(cx, z))) - 0.1
			spawn_static(key, Vector3(cx, y, z), 0.0, 1.0, true)
			x += w + (4.0 + R.f() * 6.0 if R.f() < 0.15 else 0.1)
			if R.f() < 0.25: _queue("st_pole", Transform3D(Basis(), Vector3(x, ground_y(x, -3.3), -3.3)), true)
			if R.f() < 0.22:
				var car: String = R.pick(["park_yellow", "park_silver", "park_blue_old", "car_taxi", "veh_kia_pickup", "park_saipa"] if not region.get("damaged", false) else ["veh_wreck_car", "veh_wreck_pickup", "car_taxi"])
				spawn_static(car, Vector3(x - w * 0.5, ground_y(x - w * 0.5, -2.9), -2.9), PI if R.f() < 0.5 else 0.0)
		var x2 := -60.0
		while x2 < length + 140.0:
			var key2: String = R.pick(["bld_office_far", "bld_shops_far", "bld_house_far"] + (["bld_shanasheel_far"] if "shanasheel" in F else []))
			var w2 := _size(key2).x
			var z2 := -(20.0 + R.f() * 6.0)
			if not is_res.call(x2 + w2 * 0.5): spawn_static(key2, Vector3(x2 + w2 * 0.5, ground_y(x2 + w2 * 0.5, z2) - 0.3, z2), 0.0, 1.0 + R.f() * 0.4, false)
			x2 += w2 + 1.0 + R.f() * 6.0
	# أغراض حسب البيئة (خلفية وقدام)
	var weights: Dictionary = biome.props.duplicate()
	if "oil" in F: weights["oil_pump"] = 2.0; weights["oil_tank"] = 1.0
	if "palm" in str(region.get("props", {})): weights["palm"] = weights.get("palm", 0.0) + 4.0
	var keys := weights.keys(); var tot := 0.0
	for k in keys: tot += weights[k]
	var pick := func() -> String:
		var v := R.f() * tot
		for k in keys:
			v -= weights[k]
			if v <= 0: return k
		return keys[0]
	var x0 := -130.0; var x1 := length + 170.0
	var x := x0
	while x < x1:
		var z := -(30.0 if street else 10.0) - R.f() * 75.0
		x += (14.0 if street else 6.0) + R.f() * 8.0
		if (is_res.call(x) and z > -60) or wet.call(x, z): continue
		_place(pick.call(), x, z, R, z > -40)
	if not street:
		x = 10.0
		while x < length + 60.0:
			x += 12.0 + R.f() * 16.0
			if is_res.call(x): continue
			var z := -5.6 - R.f() * 4.0
			if wet.call(x, z): continue
			_place(pick.call(), x, z, R, true)
	# قدام الطريق (قريب من الكاميرا)
	var fg := ["rocks_set", "plant_shrub"]
	if street: fg.append_array(["car_taxi", "park_yellow", "car_minibus", "veh_stuta", "park_silver"])
	if biome_id == "ruins" or region.get("damaged", false): fg.append_array(["veh_wreck_car", "veh_wreck_pickup"])
	if biome_id in ["countryside", "palms"]: fg.append_array(["veh_stuta", "veh_kia_pickup", "palm"])
	if biome_id == "desert": fg.append_array(["veh_wreck_pickup", "palm"])
	if biome_id == "marsh": fg.append_array(["reeds", "reeds", "reeds"])
	x = x0 + 20
	while x < x1:
		x += 10.0 + R.f() * 16.0
		var z := 5.5 + R.f() * 10.0
		if wet.call(x, z) and not "reeds" in fg: continue
		_place(fg[int(R.f() * fg.size()) % fg.size()], x, z, R, true)
	# أعلام عراقية على الطريق ولوحات ترحيب
	x = 90.0
	while x < length:
		if not is_res.call(x): _flag_pole(Vector3(x, ground_y(x, -3.2), -3.2), 7.5)
		x += 110.0 + R.f() * 60.0
	_sign(Vector3(28, ground_y(28, -4.6), -4.6), ["أهلاً بكم في " + str(region.name).split(" – ")[-1], "محافظة " + str(region.gov)], Color("#1d4f9c") if street else Color("#0f6b3a"))
	_flush_multimesh()

func _size(key: String) -> Vector3:
	var ps := scene(key)
	if ps == null: return Vector3(8, 8, 8)
	var st := ps.get_state()
	for i in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == "metadata/size": return st.get_node_property_value(0, i)
	return Vector3(8, 8, 8)

func _place(kind: String, x: float, z: float, R: Rng, shadow: bool) -> void:
	var y := ground_y(x, z) - 0.05
	var s := 0.85 + R.f() * 0.5
	var ry := R.f() * TAU
	if kind.begins_with("bld") or kind.begins_with("oil") or kind.begins_with("park") or kind.begins_with("car") or kind.begins_with("veh"):
		ry = (R.f() - 0.5) * 0.5 + (PI if R.f() < 0.5 and not kind.begins_with("bld") else 0.0)
		s = 1.0
		spawn_static(kind, Vector3(x, y, z), ry, s, shadow)
		return
	if kind == "reeds": s = 0.6 + R.f() * 0.6
	if kind == "palm": s = 0.85 + R.f() * 0.45
	if kind == "tree_eucalyptus" or kind == "tree_pine": s = 0.7 + R.f() * 0.6
	_queue(kind, Transform3D(Basis(Vector3.UP, ry).scaled(Vector3.ONE * s), Vector3(x, y, z)), shadow)

func _flag_pole(pos: Vector3, h: float) -> void:
	var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.07; cm.height = h
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.82, 0.82, 0.8); pm.metallic = 0.8; pm.roughness = 0.35; cm.material = pm
	pole.mesh = cm; pole.position = pos + Vector3(0, h * 0.5, 0); content.add_child(pole)
	var cloth := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(2.2, 1.45); q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 16; q.subdivide_depth = 4; q.center_offset = Vector3(1.1, 0, 0)
	var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/flag.gdshader")
	fm.set_shader_parameter("flag_tex", Art.iraq_flag()); fm.set_shader_parameter("phase", randf() * 6.0)
	cloth.mesh = q; cloth.material_override = fm; cloth.position = pos + Vector3(0.05, h - 0.8, 0)
	content.add_child(cloth)

func _sign(pos: Vector3, lines: Array, col: Color) -> void:
	var root := Node3D.new(); root.position = pos; content.add_child(root)
	var board := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(9.0, 2.6, 0.15)
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.6; bm.material = m
	board.mesh = bm; board.position = Vector3(0, 4.4, 0); root.add_child(board)
	for sx in [-3.2, 3.2]:
		var leg := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(0.18, 3.4, 0.18)
		var lmat := StandardMaterial3D.new(); lmat.albedo_color = Color(0.55, 0.56, 0.56); lmat.metallic = 0.7; lm.material = lmat
		leg.mesh = lm; leg.position = Vector3(sx, 1.7, -0.05); root.add_child(leg)
	var lab := Label3D.new(); lab.text = "\n".join(lines); lab.font = load("res://fonts/Cairo.ttf"); lab.font_size = 96; lab.pixel_size = 0.0062
	lab.outline_size = 0; lab.modulate = Color.WHITE; lab.position = Vector3(0, 4.4, 0.09); lab.shaded = true
	lab.line_spacing = -18
	root.add_child(lab)

func _weather() -> void:
	var kind: String = biome.get("weather", "")
	if weather: weather.queue_free(); weather = null
	if kind == "": return
	weather = GPUParticles3D.new(); weather.amount = 900 if quality == "high" else 400
	weather.lifetime = 6.0; weather.preprocess = 6.0
	weather.visibility_aabb = AABB(Vector3(-60, -20, -40), Vector3(120, 50, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(55, 14, 30)
	var dm := QuadMesh.new(); var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Art.soft_dot()
	if kind == "snow":
		pm.gravity = Vector3(-0.6, -1.6, 0); pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.6
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6
		pm.color = Color(1, 1, 1, 0.9); dm.size = Vector2(0.09, 0.09)
	elif kind == "dust":
		pm.gravity = Vector3(-2.2, 0.05, 0); pm.color = Color(0.92, 0.8, 0.6, 0.18); dm.size = Vector2(0.9, 0.9)
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.4; weather.amount = 260
	else:
		pm.gravity = Vector3(-0.4, -0.5, 0); pm.color = Color(0.25, 0.23, 0.22, 0.7); dm.size = Vector2(0.06, 0.06)
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.8
	dm.material = mat; weather.draw_pass_1 = dm; weather.process_material = pm
	weather.local_coords = false
	add_child(weather)

func follow(cam_x: float, cam_y: float) -> void:
	if weather: weather.global_position = Vector3(cam_x, cam_y + 4, 0)
	# الظل يتبع الكاميرا تلقائياً (PSSM)
