// Screen-space finishing: lens chromatic aberration, vignette,
// danger pulse, film grain and full-screen flash.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 0.0035;
uniform float vignette = 0.5;
uniform float grain = 0.03;
uniform float danger = 0.0;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 off = c * r2 * aberration * 4.0;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float vig = smoothstep(0.95, 0.25, length(c * vec2(1.25, 1.0)));
	col *= mix(1.0 - vignette, 1.0, vig);
	float edge = smoothstep(0.3, 0.8, length(c) * 1.5);
	col += vec3(0.55, 0.02, 0.06) * edge * danger * (0.55 + 0.45 * sin(TIME * 6.5));
	float n = fract(sin(dot(uv * 1000.0 + fract(TIME * 7.13) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain;
	col = mix(col, flash_color.rgb, flash);
	COLOR = vec4(col, 1.0);
}
