// Lit, glossy, emissive debris (glass shards / confetti). Uses particle color.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float emission_strength = 1.6;

void fragment() {
	ALBEDO = COLOR.rgb * 0.5;
	METALLIC = 0.25;
	ROUGHNESS = 0.12;
	CLEARCOAT = 1.0;
	EMISSION = COLOR.rgb * emission_strength;
}
