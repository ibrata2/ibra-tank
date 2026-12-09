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

varying vec3 wpos;
varying float lane;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	// طبقتين بمقياسين ومدوّرة حتى ما يبين التكرار
	vec3 a = texture(ground_tex, uv).rgb;
	vec2 uv2 = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * wpos.xz * uv_scale * 0.27 + vec2(0.37, 0.11);
	vec3 b = texture(ground_tex, uv2).rgb;
	float macro = texture(ground_tex, wpos.xz * 0.0045 + vec2(0.5)).r;
	vec3 col = mix(a, b, 0.35);
	col *= mix(0.82, 1.15, macro);
	col = mix(col, col * tint * 1.6, tint_k);
	// مسار الدبابة: تراب مضغوط وأثر جنزيرين
	float az = abs(wpos.z);
	float lk = 1.0 - smoothstep(lane_half - 0.4, lane_half + 0.9, az);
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
	float e = 0.004;
	float h0 = lum(texture(ground_tex, uv).rgb);
	float hx = lum(texture(ground_tex, uv + vec2(e, 0.0)).rgb);
	float hz = lum(texture(ground_tex, uv + vec2(0.0, e)).rgb);
	NORMAL_MAP = normalize(vec3((h0 - hx) * 6.0 * bump, (h0 - hz) * 6.0 * bump, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	AO = mix(0.75, 1.0, h0);
	AO_LIGHT_AFFECT = 0.4;
}
