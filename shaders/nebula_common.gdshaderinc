// Shared deep-space background: domain-warped nebula + two star layers with
// separate parallax depths, plus a ripple that travels out from bubble hits.
// Coordinates are world XY on the z = -9 background plane.

uniform vec2 bg_parallax = vec2(0.0);   // camera / impact offset (+ slow drift)
uniform vec2 ripple_center = vec2(0.0); // on the background plane
uniform float ripple_age = 10.0;        // seconds since the last hit
uniform float ripple_strength = 0.0;
uniform vec4 ripple_color : source_color = vec4(1.0);
uniform float bg_danger = 0.0;

float neb_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float neb_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(neb_hash12(i), neb_hash12(i + vec2(1.0, 0.0)), u.x),
		mix(neb_hash12(i + vec2(0.0, 1.0)), neb_hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float neb_fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6));
	for (int i = 0; i < 5; i++) {
		s += a * neb_noise(p);
		p = m * p;
		a *= 0.5;
	}
	return s;
}

vec3 neb_stars(vec2 p, float density, float t) {
	vec2 g = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = neb_hash12(g);
	if (h > density) {
		return vec3(0.0);
	}
	vec2 o = vec2(neb_hash12(g + 7.1), neb_hash12(g + 3.7)) - 0.5;
	float d = length(f - o * 0.7);
	float tw = 0.55 + 0.45 * sin(t * (1.0 + h * 40.0) + h * 500.0);
	float s = smoothstep(0.07, 0.0, d) * tw + smoothstep(0.3, 0.0, d) * 0.12 * tw;
	vec3 c = mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.85, 0.7), neb_hash12(g + 1.3));
	return c * s;
}

vec3 nebula_color(vec2 wp, float time) {
	// Ripple from the last hit: bends the clouds and stars, leaves a glowing ring
	vec2 d = wp - ripple_center;
	float dist = length(d);
	float front = ripple_age * 9.0;
	float env = exp(-abs(dist - front) * 0.9) * exp(-ripple_age * 1.4) * ripple_strength;
	vec2 dir = d / max(dist, 0.001);
	vec2 disp = dir * sin(dist * 1.2 - ripple_age * 12.0) * env * 0.9;

	vec2 p = (wp + disp + bg_parallax) * 0.09;
	float t = time * 0.015;
	vec2 q = vec2(neb_fbm(p + vec2(0.0, t)), neb_fbm(p + vec2(5.2, 1.3) - t));
	vec2 r = vec2(neb_fbm(p + 3.0 * q + vec2(1.7, 9.2) + t * 1.3), neb_fbm(p + 3.0 * q + vec2(8.3, 2.8) - t * 0.7));
	float f = neb_fbm(p + 2.5 * r);

	vec3 col = vec3(0.004, 0.006, 0.02);
	col = mix(col, vec3(0.16, 0.05, 0.38), smoothstep(0.25, 0.85, f));
	col = mix(col, vec3(0.02, 0.30, 0.50), smoothstep(0.3, 1.0, length(q)) * 0.55);
	col = mix(col, vec3(0.55, 0.08, 0.35), smoothstep(0.55, 1.0, r.x) * 0.45);
	col *= 0.35 + 0.9 * f * f;
	col *= 0.55 + 0.45 * smoothstep(0.2, 0.65, neb_fbm(p * 2.3 - r));

	// Far stars move less, near stars more: depth through parallax
	col += neb_stars((wp + disp * 0.5 + bg_parallax * 0.45) * 1.4, 0.10, time) * 0.9;
	col += neb_stars((wp + disp * 1.6 + bg_parallax * 2.2) * 3.1 + 11.0, 0.18, time * 1.3) * 0.5;

	vec2 cg = wp * vec2(0.12, 0.07);
	col += vec3(0.05, 0.08, 0.18) * exp(-dot(cg, cg) * 3.0);
	col += ripple_color.rgb * env * 0.3;
	col = mix(col, col * vec3(1.5, 0.45, 0.5) + vec3(0.05, 0.0, 0.01), bg_danger * 0.6);
	return col;
}
