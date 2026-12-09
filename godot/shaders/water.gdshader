// مي النهر والأهوار: صورة مي حقيقية + موجتين نورمال تتحرك + انعكاس السما (فرينل)
shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform sampler2D water_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.12, 0.22, 0.24);
uniform float scale = 0.045;

varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.16 + TIME * 1.7) * 0.06 + sin(wpos.z * 0.35 + wpos.x * 0.08 - TIME) * 0.04;
}
void fragment() {
	vec2 uv = wpos.xz * scale;
	vec3 c = texture(water_tex, uv * 0.6 + vec2(TIME * 0.004, 0.0)).rgb;
	ALBEDO = mix(c, deep, 0.35);
	vec3 n1 = texture(normal_tex, uv * 1.3 + vec2(TIME * 0.02, TIME * 0.013)).rgb;
	vec3 n2 = texture(normal_tex, uv * 2.1 - vec2(TIME * 0.017, -TIME * 0.009)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0);
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALPHA = mix(0.82, 0.97, fres);
}
