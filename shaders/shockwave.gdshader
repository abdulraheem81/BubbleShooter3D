// Expanding refractive ring that bends the scene behind it.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
instance uniform float progress = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float w = 0.22 * (1.0 - progress) + 0.03;
	float ring = smoothstep(w, 0.0, abs(d - progress));
	vec2 dir = d > 0.0001 ? p / d : vec2(0.0);
	float fade = 1.0 - progress;
	vec2 suv = SCREEN_UV - dir * ring * 0.03 * fade;
	vec3 bg = textureLod(screen_tex, suv, 0.0).rgb;
	ALBEDO = bg + tint.rgb * ring * fade * fade * 0.9;
	ALPHA = clamp(ring * 2.5, 0.0, 1.0) * step(d, 1.0);
}
