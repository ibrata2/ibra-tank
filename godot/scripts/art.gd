# رسومات مولّدة بالكود: علم العراق، النخلة، القصب، صور الدخان والنار والشرار
extends Node

var _flag: ViewportTexture
var _cache := {}

func _ready() -> void:
	# علم العراق: نرسمه مرة وحدة بنافذة مخفية (حتى "الله أكبر" ينكتب بالخط العربي الصحيح)
	var vp := SubViewport.new(); vp.size = Vector2i(768, 512); vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var cols := [Color("#ce1126"), Color.WHITE, Color.BLACK]
	for i in 3:
		var r := ColorRect.new(); r.color = cols[i]; r.position = Vector2(0, i * 512 / 3.0); r.size = Vector2(768, 512 / 3.0 + 1); vp.add_child(r)
	var l := Label.new(); l.text = "الله أكبر"; l.add_theme_font_override("font", load("res://fonts/Cairo.ttf"))
	l.add_theme_font_size_override("font_size", 118); l.add_theme_color_override("font_color", Color("#007a3d"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 512 / 3.0 - 14); l.size = Vector2(768, 512 / 3.0 + 10)
	var fv := FontVariation.new(); fv.base_font = load("res://fonts/Cairo.ttf"); fv.variation_opentype = {"wght": 800}
	l.add_theme_font_override("font", fv)
	vp.add_child(l)
	_flag = vp.get_texture()

func iraq_flag() -> Texture2D: return _flag

func soft_dot() -> Texture2D:
	if _cache.has("dot"): return _cache.dot
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0, 1) ** 1.6))
	_cache.dot = ImageTexture.create_from_image(img)
	return _cache.dot

# نفخة دخان ناعمة بحافة متقطعة (ضوضاء)
func smoke_tex() -> Texture2D:
	if _cache.has("smoke"): return _cache.smoke
	var n := FastNoiseLite.new(); n.frequency = 0.045; n.fractal_octaves = 4; n.seed = 3
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - d * (1.15 - v * 0.5)), 0, 1) ** 1.3 * (0.55 + v * 0.6)
			var c := 0.78 + v * 0.22
			img.set_pixel(x, y, Color(c, c, c, clampf(a, 0, 1)))
	img.generate_mipmaps()
	_cache.smoke = ImageTexture.create_from_image(img)
	return _cache.smoke

func fire_tex() -> Texture2D:
	if _cache.has("fire"): return _cache.fire
	var n := FastNoiseLite.new(); n.frequency = 0.06; n.fractal_octaves = 3; n.seed = 9
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var k := clampf(1.0 - d * (1.2 - v * 0.6), 0, 1)
			var col := Color(1.0, 0.85, 0.55).lerp(Color(1.0, 0.45, 0.1), 1.0 - k)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, k ** 1.2))
	img.generate_mipmaps()
	_cache.fire = ImageTexture.create_from_image(img)
	return _cache.fire

func spark_tex() -> Texture2D:
	if _cache.has("spark"): return _cache.spark
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0, 1) ** 3.0
			img.set_pixel(x, y, Color(1, 0.9, 0.7, a))
	_cache.spark = ImageTexture.create_from_image(img)
	return _cache.spark

# ------------------------------------------------------------------ نخلة عراقية
func palm_mesh() -> ArrayMesh:
	if _cache.has("palm"): return _cache.palm
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := 8.5; var seg := 14; var sides := 10
	var bend := Vector3(0.9, 0, 0.3)
	var center := func(t: float) -> Vector3: return Vector3(0, t * H, 0) + bend * t * t
	for i in seg:
		for k in [0, 1]:
			pass
	# الجذع: حلقات بارزة (نمط الكرب)
	for i in seg:
		var t0 := float(i) / seg; var t1 := float(i + 1) / seg
		var c0: Vector3 = center.call(t0); var c1: Vector3 = center.call(t1)
		var r0 := lerpf(0.34, 0.2, t0) * (1.0 + 0.08 * sin(t0 * 60.0)); var r1 := lerpf(0.34, 0.2, t1) * (1.0 + 0.08 * sin(t1 * 60.0))
		for s in sides:
			var a0 := TAU * s / sides; var a1 := TAU * (s + 1) / sides
			var p00 := c0 + Vector3(cos(a0), 0, sin(a0)) * r0; var p01 := c0 + Vector3(cos(a1), 0, sin(a1)) * r0
			var p10 := c1 + Vector3(cos(a0), 0, sin(a0)) * r1; var p11 := c1 + Vector3(cos(a1), 0, sin(a1)) * r1
			var col := Color(0.42, 0.33, 0.24).lerp(Color(0.55, 0.45, 0.33), 0.5 + 0.5 * sin(t0 * 120.0 + s))
			for p in [[p00, Vector3(cos(a0), 0, sin(a0))], [p10, Vector3(cos(a0), 0, sin(a0))], [p11, Vector3(cos(a1), 0, sin(a1))], [p00, Vector3(cos(a0), 0, sin(a0))], [p11, Vector3(cos(a1), 0, sin(a1))], [p01, Vector3(cos(a1), 0, sin(a1))]]:
				st.set_color(col); st.set_uv(Vector2(0.02, 0.02)); st.set_normal(p[1]); st.add_vertex(p[0])
	var trunk := st.commit()
	# السعف: شرائط مقوسة بصورة وريقات شفافة
	var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = center.call(1.0)
	var n := 26
	for f in n:
		var ang := TAU * f / n + (0.2 if f % 2 == 0 else 0.0)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var up := 0.75 if f % 3 == 0 else (0.35 if f % 3 == 1 else 0.05)
		var L := 4.2 + (f % 4) * 0.35
		var side := dir.cross(Vector3.UP).normalized()
		var steps := 8
		for i in steps:
			var t0 := float(i) / steps; var t1 := float(i + 1) / steps
			var q0 := top + dir * L * t0 + Vector3.UP * (up * L * t0 - 1.9 * t0 * t0 * L * 0.5)
			var q1 := top + dir * L * t1 + Vector3.UP * (up * L * t1 - 1.9 * t1 * t1 * L * 0.5)
			var w0 := sin(t0 * PI) * 1.25 + 0.1; var w1 := sin(t1 * PI) * 1.25 + 0.1
			var droop0 := Vector3.DOWN * w0 * 0.25; var droop1 := Vector3.DOWN * w1 * 0.25
			var a := q0 - side * w0 + droop0; var b := q0 + side * w0 + droop0; var c := q1 - side * w1 + droop1; var d := q1 + side * w1 + droop1
			var nrm := (c - a).cross(b - a).normalized()
			if nrm.y < 0: nrm = -nrm
			var verts := [[a, Vector2(0, t0)], [c, Vector2(0, t1)], [d, Vector2(1, t1)], [a, Vector2(0, t0)], [d, Vector2(1, t1)], [b, Vector2(1, t0)]]
			for v in verts:
				st2.set_color(Color.WHITE); st2.set_normal(nrm); st2.set_uv(v[1]); st2.add_vertex(v[0])
	var tm := StandardMaterial3D.new(); tm.vertex_color_use_as_albedo = true; tm.roughness = 0.95
	trunk.surface_set_material(0, tm)
	st2.commit(trunk)
	var fm := StandardMaterial3D.new(); fm.albedo_texture = _frond_tex(); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.alpha_scissor_threshold = 0.45; fm.cull_mode = BaseMaterial3D.CULL_DISABLED; fm.roughness = 0.85
	fm.backlight_enabled = true; fm.backlight = Color(0.35, 0.45, 0.2)
	trunk.surface_set_material(1, fm)
	_cache.palm = trunk
	return trunk

func _frond_tex() -> Texture2D:
	var W := 128; var H := 256
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base := Color(0.3, 0.42, 0.16)
	for y in H:
		var t := float(y) / H
		# العرق بالنص
		for x in range(W / 2 - 2, W / 2 + 2): img.set_pixel(x, y, Color(0.45, 0.42, 0.22, 1))
		if y % 3 == 0:
			for s in [-1, 1]:
				var len_ := int(W * 0.5 * (0.85 + 0.15 * sin(y * 0.7)))
				for i in len_:
					var x: int = W / 2 + s * i
					var yy: int = y + int(i * 0.55)
					if yy >= H or x < 0 or x >= W: break
					var c := base.lerp(Color(0.5, 0.55, 0.22), float(i) / len_ * 0.6 + randf() * 0.1)
					img.set_pixel(x, yy, c)
					if yy + 1 < H: img.set_pixel(x, yy + 1, c.darkened(0.1))
					if yy + 2 < H: img.set_pixel(x, yy + 2, c.darkened(0.2))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func reeds_mesh() -> ArrayMesh:
	if _cache.has("reeds"): return _cache.reeds
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 40:
		var p := Vector3(r.randf_range(-1.2, 1.2), 0, r.randf_range(-1.2, 1.2))
		var h := r.randf_range(1.6, 3.2); var lean := Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5))
		var w := 0.05
		var a := p + Vector3(-w, 0, 0); var b := p + Vector3(w, 0, 0); var c := p + Vector3.UP * h + lean
		var col := Color(0.55, 0.58, 0.3).lerp(Color(0.75, 0.68, 0.42), r.randf())
		for v in [a, b, c]:
			st.set_color(col); st.set_normal(Vector3(0, 0.3, 1).normalized()); st.add_vertex(v)
	var m := st.commit()
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.roughness = 0.9
	m.surface_set_material(0, mat)
	_cache.reeds = m
	return m
