shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float danger = 0.0;

void fragment() {
	float v = abs(UV.y - 0.5) * 2.0;
	float core = exp(-v * v * 140.0);
	float glow = exp(-v * 5.0) * 0.35;
	float dash = step(0.45, fract(UV.x * 22.0 - TIME * 1.5));
	float pulse = 0.5 + 0.5 * sin(TIME * (3.0 + danger * 7.0));
	float base = mix(0.22, 1.0, danger);
	float edge = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
	vec3 c = vec3(1.0, 0.12, 0.22);
	ALBEDO = c * (core * (0.5 + 0.5 * dash) * 2.6 + glow * (0.4 + pulse * (0.4 + danger))) * base * edge;
}
