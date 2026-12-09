// علم العراق يرفرف: تموج حسب المسافة عن السارية والريح
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D flag_tex : source_color, filter_linear_mipmap;
uniform float wind = 1.0;
uniform float phase = 0.0;
void vertex() {
	float x = UV.x;  // 0 عند السارية
	float w = sin(x * 7.0 - TIME * (6.0 + wind * 4.0) + phase) * 0.11 * x * (0.5 + wind);
	VERTEX.z += w;
	VERTEX.y -= x * x * 0.12 * (1.3 - wind * 0.6);
	NORMAL = normalize(vec3(-cos(x * 7.0 - TIME * 6.0 + phase) * 0.5 * x, 0.0, 1.0));
}
void fragment() {
	ALBEDO = texture(flag_tex, UV).rgb;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.35);
}
