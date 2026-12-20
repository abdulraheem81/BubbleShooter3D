// Tinted glass playfield: a window onto the deep-space background
// (with true camera parallax) under an animated hexagonal energy grid.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/nebula_common.gdshaderinc"

uniform float bg_plane_z = -9.0;
uniform float window_strength = 0.42;

uniform float danger = 0.0;
uniform float pulse = 0.0;
uniform float ceiling_y = 6.4;
uniform float danger_y = -4.96;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 p = wpos.xy * 1.35;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = p - g;
	vec2 ag = abs(g);
	float hd = max(dot(ag, normalize(vec2(1.0, 1.7320508))), ag.x);
	float edge = smoothstep(0.43, 0.49, hd);
	float rnd = hash12(floor(id * 10.0));
	float wave = pow(0.5 + 0.5 * sin(wpos.y * 0.7 - TIME * 1.2 + rnd * 1.5), 8.0);
	float twinkle = step(0.93, rnd) * (0.5 + 0.5 * sin(TIME * 2.0 + rnd * 30.0));
	float red_zone = clamp(smoothstep(danger_y + 1.5, danger_y - 0.8, wpos.y) * 0.5 + danger * 0.4, 0.0, 1.0);
	vec3 line_col = mix(vec3(0.1, 0.35, 0.9), vec3(0.9, 0.08, 0.18), red_zone);
	float side = smoothstep(4.7, 2.0, abs(wpos.x));

	// Where the camera ray through this pixel meets the background plane
	vec3 cam = CAMERA_POSITION_WORLD;
	float k = (cam.z - bg_plane_z) / max(cam.z - wpos.z, 0.001);
	vec2 bg_xy = cam.xy + (wpos.xy - cam.xy) * k;
	vec3 space = nebula_color(bg_xy, TIME);
	// Keep the area around the bubbles a little darker for readability
	float read_mask = 0.75 + 0.25 * smoothstep(5.5, 1.0, abs(wpos.y - 1.0));

	ALBEDO = vec3(0.006, 0.008, 0.018);
	METALLIC = 0.5;
	ROUGHNESS = 0.3 + edge * 0.25;
	SPECULAR = 0.45;

	vec3 em = space * window_strength * read_mask * (1.0 - edge * 0.6);
	em += line_col * edge * (0.03 + 0.2 * wave + pulse * 0.7) * (0.35 + 0.65 * side);
	em += line_col * (1.0 - edge) * twinkle * 0.05;
	float dz = smoothstep(danger_y + 0.2, danger_y - 1.6, wpos.y);
	em += vec3(1.0, 0.06, 0.12) * dz * (0.03 + danger * 0.25 * (0.6 + 0.4 * sin(TIME * 7.0)));
	float above = smoothstep(ceiling_y - 0.05, ceiling_y + 0.15, wpos.y);
	em *= 1.0 - above * 0.85;
	ALBEDO *= 1.0 - above * 0.5;
	EMISSION = em;
}
