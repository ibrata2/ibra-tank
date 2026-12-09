// جزيئات المؤثرات (دخان/نار/شرار): لوحة تواجه الكاميرا، لون وحجم ودوران لكل جزيء، وتلاشي ناعم عند الأرض
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float soft = 1.2;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform float lit = 0.0;
#define BOOST 2.4
varying vec4 col;
varying float rot;

void vertex() {
	col = COLOR;
	float size = INSTANCE_CUSTOM.x;
	rot = INSTANCE_CUSTOM.y;
	// لوحة تواجه الكاميرا
	vec3 cam_r = INV_VIEW_MATRIX[0].xyz, cam_u = INV_VIEW_MATRIX[1].xyz;
	float c = cos(rot), s = sin(rot);
	vec2 v = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c) * size;
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX = cam_r * v.x + cam_u * v.y;  // الجزيء بدون دوران (المصفوفة نقل بس)
}

void fragment() {
	vec4 t = texture(tex, UV);
	float a = t.a * col.a;
	// تلاشي قرب السطوح (ما يبين قطع حاد بالأرض)
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec4 world = INV_PROJECTION_MATRIX * ndc; world.xyz /= world.w;
	float scene_z = -world.z, frag_z = -VERTEX.z;
	a *= clamp((scene_z - frag_z) / soft, 0.0, 1.0);
	vec3 rgb = t.rgb * col.rgb;
	ALBEDO = rgb * BOOST; ALPHA = a;
}
