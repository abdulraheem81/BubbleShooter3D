shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2);
	float pulse = 0.7 + 0.3 * sin(TIME * 6.0);
	float rings = 0.5 + 0.5 * sin((1.0 - ndv) * 18.0 - TIME * 5.0);
	ALBEDO = tint.rgb * (rim * 1.5 + rings * rim * 0.4 + 0.05) * pulse * tint.a;
}
