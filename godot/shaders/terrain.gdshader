// أرض IBRA TANK: صورة أرض حقيقية بإحداثيات العالم + تلوين حسب البيئة + مسار الجنزير + بروز من الصورة
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.85, 0.7, 0.48);
uniform vec3 track_col : source_color = vec3(0.72, 0.58, 0.37);
uniform float tint_k = 0.35;
uniform float uv_scale = 0.11;
uniform float lane_half = 1.9;
uniform float wet_y = -100.0;
uniform float snow = 0.0;
uniform float bump = 1.0;
// ضوضاء إجرائية: تكسر تكرار الصورة + بقع طبيعية + تموجات الريح + حصى
uniform float ripple = 0.0;        // تموجات الرمل (1 بالصحرا، 0 بالإسفلت)
uniform vec2 wind_dir = vec2(0.94, 0.34);
uniform float pebbles = 0.0;       // حصى متناثر
uniform vec3 patch_col : source_color = vec3(0.78, 0.56, 0.36); // لون البقع (رمل أحمر، تراب…)
uniform float noise_q = 1.0;       // الجودة: 0 خفيفة (بدون تموجات وحصى) · 1 كاملة

#include "res://shaders/noise.gdshaderinc"

varying vec3 wpos;
varying float lane;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

// صورة الأرض بدون تكرار: كل خلية (≈ 23 م) تاخذ إزاحة ودوران عشوائي، والحدود تتمازج بضوضاء
vec3 tex_notile(vec2 uv) {
	vec2 cell = floor(uv * 0.42);
	float m = nz_value(uv * 0.42 * 1.0 + 0.37);
	vec2 o1 = nz_hash22(cell) * 7.0, o2 = nz_hash22(cell + vec2(13.0, 7.0)) * 7.0;
	vec3 a = texture(ground_tex, uv + o1).rgb;
	vec3 b = texture(ground_tex, mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * uv + o2).rgb;
	return mix(a, b, smoothstep(0.3, 0.7, m));
}
// ارتفاع التموجات: خطوط عمودية على الريح، ملوية بضوضاء حتى تبين طبيعية — بالمتر
float ripple_h(vec2 p) {
	vec2 w = normalize(wind_dir);
	vec2 q = nz_warp(p * 0.16, 1.4) * 6.25;
	float ph = dot(q, w) * 3.1 + nz_value(p * 0.9) * 1.6;
	float r = sin(ph); r = r * 0.5 + 0.5;
	r = pow(r, 1.7);                        // جهة الريح ناعمة وجهة الظل حادة
	float amp = smoothstep(0.25, 0.7, nz_fbm(p * 0.035 + 3.1, 3)); // التموجات بمناطق وتختفي بمناطق
	return r * amp;
}

void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	vec3 col = tex_notile(uv);
	// بقع كبيرة طبيعية (ملوية) بدل التكرار: أفتح/أغمق + لون مختلف شوية
	vec2 wp = nz_warp(wpos.xz * 0.012, 2.2);
	float macro = nz_fbm(wp, 4);
	float patchk = smoothstep(0.52, 0.78, nz_fbm(wpos.xz * 0.006 + 11.0, 3));
	col *= mix(0.8, 1.16, macro);
	col = mix(col, col * patch_col * 1.45, patchk * 0.45);
	col = mix(col, col * tint * 1.6, tint_k);
	float flatk = smoothstep(0.82, 0.97, NORMAL.y);
	float az = abs(wpos.z);
	float lk0 = 1.0 - smoothstep(lane_half - 0.4, lane_half + 0.9, az);
	// تموجات الريح بالرمل (تنمسح بمسار الدبابة وعلى المنحدرات)
	vec3 rip_n = vec3(0.0);
	if (ripple > 0.0 && noise_q > 0.5) {
		float e = 0.06;
		float h0r = ripple_h(wpos.xz), hxr = ripple_h(wpos.xz + vec2(e, 0.0)), hzr = ripple_h(wpos.xz + vec2(0.0, e));
		float k = ripple * flatk * (1.0 - lk0 * 0.85);
		rip_n = vec3((h0r - hxr) / e, (h0r - hzr) / e, 0.0) * 0.045 * k;
		col *= 1.0 - (1.0 - h0r) * 0.07 * k;   // بطن التموجة أغمق شوية
	}
	// حصى متناثر: خلايا Voronoi، نص الخلايا بيها حصاة
	float peb = 0.0;
	if (pebbles > 0.0 && noise_q > 0.5) {
		vec2 v = nz_voronoi(wpos.xz * 2.6);
		peb = (1.0 - smoothstep(0.08, 0.2, v.x)) * step(0.62, v.y) * pebbles * (1.0 - lk0 * 0.7);
		col = mix(col, col * mix(0.45, 0.8, v.y), peb);
	}
	// مسار الدبابة: تراب مضغوط وأثر جنزيرين
	float lk = lk0;
	float ruts = smoothstep(0.35, 0.0, abs(az - 1.2)) * 0.6;
	col = mix(col, mix(col, track_col, 0.55), lk * 0.7);
	col *= 1.0 - ruts * 0.18 * lk;
	// ثلج بالمناطق الباردة
	col = mix(col, vec3(0.93, 0.95, 0.98), snow * smoothstep(0.55, 0.9, NORMAL.y + macro * 0.2));
	// طين رطب قرب المي
	float wet = smoothstep(wet_y + 1.2, wet_y, wpos.y);
	col = mix(col, col * vec3(0.55, 0.5, 0.45), wet);
	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.55, wet) - lk * 0.04;
	SPECULAR = 0.25;
	// بروز من سطوع الصورة (حصى، شقوق)
	float eb = 0.004;
	float h0 = lum(texture(ground_tex, uv).rgb);
	float hx = lum(texture(ground_tex, uv + vec2(eb, 0.0)).rgb);
	float hz = lum(texture(ground_tex, uv + vec2(0.0, eb)).rgb);
	vec3 nm = vec3((h0 - hx) * 6.0 * bump, (h0 - hz) * 6.0 * bump, 1.0) + vec3(rip_n.x, rip_n.y, 0.0) * 4.0;
	NORMAL_MAP = normalize(nm) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	AO = mix(0.75, 1.0, h0) * (1.0 - peb * 0.35);
	AO_LIGHT_AFFECT = 0.4;
}
