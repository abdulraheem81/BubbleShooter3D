// HDR neon tube. Optional flowing energy pulses and an impact flare.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

instance uniform vec4 neon_color : source_color = vec4(0.25, 0.7, 1.0, 1.0);
instance uniform float neon_energy = 3.0;
instance uniform float hit = 0.0;
instance uniform float hit_pos = 0.0;
uniform bool flow = false;
uniform float flow_scale = 0.3;
uniform float flow_speed = 0.7;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = wpos.y + wpos.x;
	float f = 1.0;
	if (flow) {
		float s = fract(along * flow_scale - TIME * flow_speed);
		f = 0.55 + 0.9 * smoothstep(0.0, 0.08, s) * smoothstep(0.35, 0.08, s);
	}
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float h = hit * exp(-abs(along - hit_pos) * 1.3);
	vec3 col = neon_color.rgb * neon_energy * f * mix(0.55, 1.0, ndv);
	col += vec3(1.0) * pow(ndv, 5.0) * neon_energy * 0.3;
	col += mix(neon_color.rgb, vec3(1.0), 0.6) * h * 7.0;
	ALBEDO = col;
}
