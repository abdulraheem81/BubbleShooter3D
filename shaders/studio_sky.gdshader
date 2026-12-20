// Dark studio environment with soft-box panels. Only used for reflections,
// so every glossy surface picks up crisp, premium-looking highlights.
shader_type sky;

float panel(vec3 d, vec3 center, vec2 size, float soft) {
	vec3 c = normalize(center);
	vec3 up = abs(c.y) > 0.95 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 x = normalize(cross(up, c));
	vec3 y = cross(c, x);
	float facing = dot(d, c);
	if (facing <= 0.0) {
		return 0.0;
	}
	vec2 p = vec2(dot(d, x), dot(d, y)) / facing;
	vec2 q = abs(p) - size;
	float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	return 1.0 - smoothstep(-soft, soft, dist);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = mix(vec3(0.012, 0.01, 0.03), vec3(0.03, 0.05, 0.12), smoothstep(-0.6, 0.8, d.y));
	col += vec3(3.4, 3.15, 2.9) * panel(d, vec3(-0.45, 0.55, 0.7), vec2(0.24, 0.15), 0.025);
	col += vec3(0.35, 1.5, 3.2) * panel(d, vec3(0.85, 0.05, 0.5), vec2(0.06, 0.6), 0.02);
	col += vec3(2.8, 0.45, 2.0) * panel(d, vec3(-0.85, -0.2, 0.45), vec2(0.06, 0.55), 0.02);
	col += vec3(0.35, 0.4, 0.6) * panel(d, vec3(0.0, 1.0, 0.15), vec2(0.5, 0.5), 0.05);
	col += vec3(0.25, 0.05, 0.38) * smoothstep(-0.3, -0.9, d.y);
	COLOR = col;
}
