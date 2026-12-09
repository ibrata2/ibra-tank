// جنزير يدور حول العجلات (مسار شكل ملعب) — منقول من نسخة الويب
shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 trk = vec4(-0.35, 0.37, 0.012, 0.135); // x0 x1 yb yt (وحدات المجسم)
uniform float pitch = 0.02;
uniform float off = 0.0;
uniform float S = 8.0;
uniform vec3 tint : source_color = vec3(1.0);

vec3 trkP(float s, out float th) {
	float x0 = trk.x, x1 = trk.y, yc = (trk.z + trk.w) * .5, R = (trk.w - trk.z) * .5, L = x1 - x0, P = 3.14159265 * R, T = 2. * L + 2. * P;
	s = mod(s, T);
	if (s < L) { th = 0.; return vec3(x0 + s, yc + R, 0.); }
	if (s < L + P) { float f = 1.5707963 - (s - L) / R; th = f - 1.5707963; return vec3(x1 + R * cos(f), yc + R * sin(f), 0.); }
	if (s < 2. * L + P) { th = 3.14159265; return vec3(x1 - (s - L - P), yc - R, 0.); }
	float f = -1.5707963 - (s - 2. * L - P) / R; th = f - 1.5707963; return vec3(x0 + R * cos(f), yc + R * sin(f), 0.);
}
float trkS(vec2 q) {
	float x0 = trk.x, x1 = trk.y, yc = (trk.z + trk.w) * .5, R = (trk.w - trk.z) * .5, L = x1 - x0, P = 3.14159265 * R;
	if (q.x >= x0 && q.x <= x1) return q.y >= yc ? q.x - x0 : L + P + (x1 - q.x);
	if (q.x > x1) { float a = atan(q.y - yc, q.x - x1); return L + (1.5707963 - a) * R; }
	float a = atan(q.y - yc, q.x - x0); float b = a < 0. ? (-1.5707963 - a) : (4.712389 - a); return 2. * L + P + b * R;
}
void vertex() {
	vec2 q = VERTEX.xy / S;
	float th0, th1;
	float s = trkS(q);
	vec3 A = trkP(s, th0);
	vec3 B = trkP(s + mod(off, pitch), th1);
	float d = th1 - th0;
	mat2 R = mat2(vec2(cos(d), sin(d)), vec2(-sin(d), cos(d)));
	VERTEX.xy = (B.xy + R * (q - A.xy)) * S;
	NORMAL.xy = R * NORMAL.xy;
}
void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * tint;
	ROUGHNESS = 0.85; METALLIC = 0.3;
}
