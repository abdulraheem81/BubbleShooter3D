// Glass marble bubble: clearcoat shell, thin-film iridescent rim,
// ray-marched swirling nebula core, studio highlights.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

instance uniform vec4 base_color : source_color = vec4(0.2, 0.7, 1.0, 1.0);
instance uniform float flash = 0.0;
instance uniform float seed = 0.0;

uniform float radius = 0.46;
uniform float core_strength = 1.5;
uniform float rim_strength = 1.6;
uniform float swirl_speed = 0.35;

varying vec3 v_obj_pos;
varying vec3 v_obj_view;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		s += a * noise3(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	v_obj_pos = VERTEX / radius;
	vec3 cam_obj = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_obj_view = cam_obj - VERTEX;
}

void fragment() {
	vec3 col = base_color.rgb;
	vec3 N = NORMAL;
	vec3 V = VIEW;
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.6);

	// --- Volumetric core: march through the sphere along the (slightly refracted) view ray
	vec3 ro = normalize(v_obj_pos);
	vec3 rd = -normalize(v_obj_view);
	rd = normalize(mix(rd, -ro, 0.25)); // fake refraction toward the center
	float chord = max(-2.0 * dot(ro, rd), 0.0);
	float stepl = chord / 6.0;
	float t = TIME * swirl_speed + seed * 13.0;
	float dens = 0.0;
	for (int i = 0; i < 6; i++) {
		vec3 q = ro + rd * (stepl * (float(i) + 0.5));
		float r = length(q);
		float ang = t + r * 3.2;
		float cs = cos(ang);
		float sn = sin(ang);
		vec3 qs = vec3(q.x * cs - q.z * sn, q.y, q.x * sn + q.z * cs);
		float n = fbm3(qs * 2.4 + vec3(seed * 7.0, t * 0.6, seed * 3.0));
		float shell = smoothstep(1.0, 0.25, r);
		dens += (n * n * n * 3.0 * shell + smoothstep(0.62, 0.0, r) * 1.3) * stepl;
	}
	vec3 core = col * col * pow(dens, 1.6) * core_strength + vec3(1.0) * pow(dens * 0.42, 4.0) * 0.8;

	// --- Thin-film iridescence on the rim
	vec3 irid = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + fres * 1.3 + seed + TIME * 0.04));
	vec3 rim = mix(col, irid, 0.25) * fres * rim_strength;

	// --- Baked studio highlights (view space) so bubbles sparkle even in shadow
	vec3 R = reflect(-V, N);
	float spec_key = pow(max(dot(R, normalize(vec3(-0.45, 0.62, 0.66))), 0.0), 110.0);
	float spec_soft = pow(max(dot(R, normalize(vec3(-0.45, 0.62, 0.66))), 0.0), 14.0);
	float spec_kick = pow(max(dot(R, normalize(vec3(0.6, -0.55, 0.6))), 0.0), 40.0);
	// caustic glow at the bottom inside of the glass
	float caustic = smoothstep(0.2, 1.0, -N.y) * (1.0 - fres) * 0.35;

	ALBEDO = col * col * 0.12;
	METALLIC = 0.0;
	ROUGHNESS = 0.05;
	SPECULAR = 0.45;
	CLEARCOAT = 0.7;
	CLEARCOAT_ROUGHNESS = 0.03;
	RIM = 0.15;
	RIM_TINT = 0.8;
	EMISSION = core + rim
		+ vec3(1.0) * spec_key * 3.2
				+ mix(col, vec3(1.0), 0.4) * spec_kick * 0.9
		+ col * caustic
		+ (vec3(0.7) + col * 1.3) * flash;
}
