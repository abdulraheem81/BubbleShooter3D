// Additive HDR sprite for particles and glows.
// mode 0: camera billboard, 1: velocity-stretched streak (use with align_y), 2: as-is.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int mode = 0;
uniform float intensity = 2.5;
uniform float softness = 1.6;
uniform float core_amount = 0.6;
instance uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	if (mode == 0) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	} else if (mode == 1) {
		vec3 y_axis = MODEL_MATRIX[1].xyz;
		vec3 center = MODEL_MATRIX[3].xyz;
		vec3 to_cam = normalize(CAMERA_POSITION_WORLD - center);
		vec3 cx = cross(y_axis, to_cam);
		vec3 x_axis = length(cx) > 0.0001 ? normalize(cx) : INV_VIEW_MATRIX[0].xyz;
		x_axis *= length(MODEL_MATRIX[0].xyz);
		vec3 z_axis = normalize(cross(x_axis, y_axis) + vec3(0.0, 0.0, 0.0001));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x_axis, 0.0), vec4(y_axis, 0.0), vec4(z_axis, 0.0), vec4(center, 1.0));
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), softness);
	float core = pow(clamp(1.0 - d, 0.0, 1.0), 6.0) * core_amount;
	vec4 c = COLOR * tint;
	ALBEDO = (c.rgb * a + vec3(core)) * intensity * c.a;
}
