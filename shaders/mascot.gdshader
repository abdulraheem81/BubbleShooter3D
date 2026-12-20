// Kawaii mascot skin with a fully procedural, animatable face.
// Self-lit cel shading (immune to scene lights/bloom so the face always reads);
// the face is drawn with anti-aliased SDFs.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform bool draw_face = true;
uniform vec4 body_color : source_color = vec4(1.0, 0.78, 0.9, 1.0);
uniform float radius = 0.5;
uniform float eye_open = 1.0;   // 0 = blink, 1 = open
uniform float happy = 0.0;      // 0 = round eyes, 1 = ^ ^ happy eyes
uniform float smile = 0.35;     // -1 frown .. 1 big smile
uniform float mouth_open = 0.0; // 0 closed line .. 1 wide open
uniform float blush = 0.3;
uniform float worry = 0.0;      // worried eyebrows
uniform vec2 look = vec2(0.0);  // where the eyes look (-1..1)
uniform float flash = 0.0;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

float fill(float d) {
	float w = fwidth(d) + 0.0005;
	return 1.0 - smoothstep(-w, w, d);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec3 col = body_color.rgb * mix(0.9, 1.05, clamp(v_obj.y / radius * 0.5 + 0.5, 0.0, 1.0));
	vec3 emis = vec3(0.0);

	if (draw_face && v_obj.z > 0.0) {
		vec2 p = v_obj.xy / radius * 0.8;
		vec2 lk = look * vec2(0.06, 0.04);

		// Blush
		float bl = 0.0;
		for (int i = 0; i < 2; i++) {
			float s = i == 0 ? -1.0 : 1.0;
			vec2 q = (p - vec2(s * 0.42, -0.1)) / vec2(0.13, 0.075);
			bl += smoothstep(1.0, 0.15, length(q));
		}
		bl = clamp(bl, 0.0, 1.0) * blush;
		col = mix(col, vec3(1.0, 0.42, 0.6), bl * 0.85);
		emis += vec3(1.0, 0.3, 0.5) * bl * 0.12;

		// Eyes: round sparkly eyes that morph into ^ ^ when happy
		float eye = 0.0;
		float shine = 0.0;
		for (int i = 0; i < 2; i++) {
			float s = i == 0 ? -1.0 : 1.0;
			vec2 q = p - (vec2(s * 0.25, 0.08) + lk);
			float ry = 0.125 * max(eye_open, 0.07);
			float d_open = (length(q / vec2(0.09, ry)) - 1.0) * min(0.09, ry);
			vec2 qa = q - vec2(0.0, -0.04);
			float d_arc = max(abs(length(qa) - 0.075) - 0.022, -qa.y);
			float d = mix(d_open, d_arc, happy);
			eye = max(eye, fill(d));
			float sh = fill(length(q - vec2(0.028, 0.045 * eye_open)) - 0.032)
				+ fill(length(q - vec2(-0.03, -0.04 * eye_open)) - 0.015);
			shine = max(shine, sh * (1.0 - happy) * step(0.35, eye_open));
		}
		col = mix(col, vec3(0.08, 0.05, 0.17), eye);
		col = mix(col, vec3(1.0), clamp(shine, 0.0, 1.0) * eye);
		emis += vec3(1.0) * clamp(shine, 0.0, 1.0) * eye * 0.5;

		// Worried eyebrows (inner ends raised)
		if (worry > 0.01) {
			float brow = 0.0;
			for (int i = 0; i < 2; i++) {
				float s = i == 0 ? -1.0 : 1.0;
				vec2 inner = vec2(s * 0.16, 0.27 + 0.05 * worry);
				vec2 outer = vec2(s * 0.33, 0.24);
				brow = max(brow, fill(sd_segment(p - lk * 0.5, inner, outer) - 0.016));
			}
			col = mix(col, vec3(0.1, 0.06, 0.18), brow * clamp(worry * 1.5, 0.0, 1.0));
		}

		// Mouth: smile/frown line that opens into a happy "D" with a tongue
		float w = 0.08 + mouth_open * 0.035;
		float x = clamp(p.x / w, -1.0, 1.0);
		float top = -0.17 + smile * 0.055 * x * x;
		float bottom = top - mouth_open * 0.12 * (1.0 - x * x);
		float m_fill = fill(max(max(p.y - top, bottom - p.y), abs(p.x) - w)) * step(0.02, mouth_open);
		float tongue = fill(length((p - vec2(0.0, bottom + 0.03)) / vec2(1.0, 0.7)) - 0.045) * m_fill;
		float m_line = fill(max(abs(p.y - top) - 0.015, abs(p.x) - w));
		col = mix(col, vec3(0.45, 0.07, 0.18), m_fill);
		col = mix(col, vec3(1.0, 0.45, 0.55), tongue);
		col = mix(col, vec3(0.1, 0.05, 0.16), m_line);
	}

	// Cel lighting in view space: soft two-band shade, rim light, tiny highlight
	vec3 L = normalize(vec3(-0.5, 0.7, 0.6));
	float ndl = dot(NORMAL, L);
	float band = smoothstep(-0.15, 0.05, ndl) * 0.25 + smoothstep(0.55, 0.65, ndl) * 0.08;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float spec = smoothstep(0.93, 0.96, dot(reflect(-L, NORMAL), VIEW));
	vec3 shaded = col * (0.55 + band) + vec3(0.55, 0.75, 1.0) * rim * 0.28 + vec3(1.0) * spec * 0.25;
	ALBEDO = shaded * 0.88 + emis + vec3(1.0, 0.9, 1.0) * flash * 0.6;
}
