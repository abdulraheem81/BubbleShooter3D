// Animated domain-warped nebula with twinkling star layers.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float danger = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6));
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = m * p;
		a *= 0.5;
	}
	return s;
}

vec3 stars(vec2 p, float density, float t) {
	vec2 g = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash12(g);
	if (h > density) {
		return vec3(0.0);
	}
	vec2 o = vec2(hash12(g + 7.1), hash12(g + 3.7)) - 0.5;
	float d = length(f - o * 0.7);
	float tw = 0.55 + 0.45 * sin(t * (1.0 + h * 40.0) + h * 500.0);
	float s = smoothstep(0.07, 0.0, d) * tw + smoothstep(0.3, 0.0, d) * 0.12 * tw;
	vec3 c = mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.85, 0.7), hash12(g + 1.3));
	return c * s;
}

void fragment() {
	vec2 p = wpos.xy * 0.09;
	float t = TIME * 0.015;
	vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
	vec2 r = vec2(fbm(p + 3.0 * q + vec2(1.7, 9.2) + t * 1.3), fbm(p + 3.0 * q + vec2(8.3, 2.8) - t * 0.7));
	float f = fbm(p + 2.5 * r);

	vec3 col = vec3(0.004, 0.006, 0.02);
	col = mix(col, vec3(0.16, 0.05, 0.38), smoothstep(0.25, 0.85, f));
	col = mix(col, vec3(0.02, 0.30, 0.50), smoothstep(0.3, 1.0, length(q)) * 0.55);
	col = mix(col, vec3(0.55, 0.08, 0.35), smoothstep(0.55, 1.0, r.x) * 0.45);
	col *= 0.35 + 0.9 * f * f;
	col *= 0.55 + 0.45 * smoothstep(0.2, 0.65, fbm(p * 2.3 - r));
	col += stars(wpos.xy * 1.4, 0.10, TIME) * 0.9;
	col += stars(wpos.xy * 3.1 + 11.0, 0.18, TIME * 1.3) * 0.45;
	vec2 cg = wpos.xy * vec2(0.12, 0.07);
	col += vec3(0.05, 0.08, 0.18) * exp(-dot(cg, cg) * 3.0);
	col = mix(col, col * vec3(1.5, 0.45, 0.5) + vec3(0.05, 0.0, 0.01), danger * 0.6);
	ALBEDO = col;
}
