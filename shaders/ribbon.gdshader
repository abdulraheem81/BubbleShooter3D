// Tapered additive light ribbon (UV.x = 0 at head, 1 at tail).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float intensity = 2.2;

void fragment() {
	float along = 1.0 - UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float soft = pow(clamp(1.0 - across, 0.0, 1.0), 1.6);
	float core = pow(clamp(1.0 - across, 0.0, 1.0), 6.0) * along;
	ALBEDO = (COLOR.rgb * soft * pow(along, 1.4) + vec3(core) * 0.6) * intensity * COLOR.a;
}
