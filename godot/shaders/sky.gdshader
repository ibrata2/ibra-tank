// سما IBRA TANK: تدرج حسب الوقت + قرص الشمس وهالتها + غيوم متحركة + نجوم وقمر بالليل
shader_type sky;
render_mode use_debanding;

uniform vec3 top_col : source_color = vec3(0.18, 0.45, 0.77);
uniform vec3 hor_col : source_color = vec3(0.81, 0.89, 0.95);
uniform vec3 ground_col : source_color = vec3(0.54, 0.48, 0.35);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_size = 0.9997;
uniform float cloud_k = 0.55;
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform float night = 0.0;
uniform float energy = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; } return v; }

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 col;
	if (y >= 0.0) {
		float t = pow(clamp(y, 0.0, 1.0), 0.45);
		col = mix(hor_col, top_col, t);
	} else {
		col = mix(hor_col, ground_col, smoothstep(0.0, 0.15, -y));
	}
	// الشمس (بالليل قمر)
	vec3 L = LIGHT0_DIRECTION;
	float sd = dot(d, L);
	float halo = pow(max(sd, 0.0), 8.0) * 0.35 + pow(max(sd, 0.0), 64.0) * 0.6;
	col += sun_col * halo * (1.0 - night * 0.7);
	float disc = smoothstep(sun_size, sun_size + 0.0002, sd);
	col = mix(col, night > 0.5 ? vec3(0.95, 0.96, 1.0) * 1.6 : sun_col * 18.0, disc * step(0.0, y));
	// غيوم رقيقة
	if (y > 0.0) {
		vec2 cp = d.xz / (y + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float c = smoothstep(0.52, 0.85, fbm(cp));
		float fade = smoothstep(0.0, 0.25, y);
		vec3 cc = mix(cloud_col, cloud_col * 0.75, fbm(cp * 2.0 + 3.0)) + sun_col * pow(max(sd, 0.0), 6.0) * 0.6;
		col = mix(col, cc, c * cloud_k * fade);
		// نجوم
		if (night > 0.0) {
			vec2 sp = d.xz / (y + 0.05) * 90.0;
			float s = step(0.9965, hash(floor(sp))) * smoothstep(0.0, 0.3, y);
			col += vec3(s) * night * (0.6 + 0.4 * sin(TIME * 3.0 + hash(floor(sp)) * 40.0));
		}
	}
	COLOR = col * energy;
}
