// مكتبة الضوضاء الإجرائية (Procedural Noise) — تستعملها الأرض والمي والضباب والرمل
// كلها رياضيات بدون صور: نفس الإحداثي يعطي نفس القيمة دائماً، فالمرحلة تبقى ثابتة لنفس الـ seed

// هاش سريع بدون sin (ثابت على كل كروت الشاشة والموبايلات)
float nz_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 nz_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}
float nz_hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

// Value noise ناعم (منحنى quintic حتى ما تبين حواف الخلايا)
float nz_value(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = nz_hash12(i), b = nz_hash12(i + vec2(1.0, 0.0));
	float c = nz_hash12(i + vec2(0.0, 1.0)), d = nz_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float nz_value3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(nz_hash13(i), nz_hash13(i + vec3(1, 0, 0)), u.x),
	               mix(nz_hash13(i + vec3(0, 1, 0)), nz_hash13(i + vec3(1, 1, 0)), u.x), u.y),
	           mix(mix(nz_hash13(i + vec3(0, 0, 1)), nz_hash13(i + vec3(1, 0, 1)), u.x),
	               mix(nz_hash13(i + vec3(0, 1, 1)), nz_hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

// Gradient noise (مثل Perlin): أنعم وأقل "بقع" من value noise — ينرجع بين -1 و 1
float nz_grad(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 ga = nz_hash22(i) * 2.0 - 1.0, gb = nz_hash22(i + vec2(1, 0)) * 2.0 - 1.0;
	vec2 gc = nz_hash22(i + vec2(0, 1)) * 2.0 - 1.0, gd = nz_hash22(i + vec2(1, 1)) * 2.0 - 1.0;
	float a = dot(ga, f), b = dot(gb, f - vec2(1, 0)), c = dot(gc, f - vec2(0, 1)), d = dot(gd, f - vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 1.41;
}

// FBM: طبقات فوق بعض (كل طبقة ضعف التفاصيل ونص القوة) — 0..1
float nz_fbm(vec2 p, int oct) {
	float s = 0.0, a = 0.5, n = 0.0;
	mat2 r = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)); // ندوّر كل طبقة حتى ما تتصفف الخطوط
	for (int k = 0; k < 6; k++) {
		if (k >= oct) break;
		s += a * nz_value(p); n += a;
		p = r * p * 2.03 + vec2(17.1, 3.7); a *= 0.5;
	}
	return s / n;
}
// Ridged: حافات حادة (قمم كثبان، صخور، شقوق) — 0..1
float nz_ridged(vec2 p, int oct) {
	float s = 0.0, a = 0.5, n = 0.0;
	mat2 r = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	for (int k = 0; k < 6; k++) {
		if (k >= oct) break;
		float v = 1.0 - abs(nz_grad(p));
		s += a * v * v; n += a;
		p = r * p * 2.01 + vec2(5.3, 11.9); a *= 0.5;
	}
	return s / n;
}
// Domain warp: نلوي الإحداثيات بضوضاء ثانية — يطلع أشكال طبيعية مو دوائر
vec2 nz_warp(vec2 p, float k) {
	return p + k * vec2(nz_fbm(p + vec2(1.7, 9.2), 3), nz_fbm(p + vec2(8.3, 2.8), 3)) - k * 0.5;
}
// Voronoi (خلايا): x = بعد أقرب نقطة، y = رقم الخلية العشوائي — حصى، تشققات، بقع
vec2 nz_voronoi(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float best = 8.0, id = 0.0;
	for (int y = -1; y <= 1; y++)
	for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = nz_hash22(i + g);
		float d = length(g + o - f);
		if (d < best) { best = d; id = nz_hash12(i + g + 0.5); }
	}
	return vec2(best, id);
}
