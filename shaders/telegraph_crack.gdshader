shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform vec3 glow_col : source_color = vec3(1.85, 0.38, 0.07);

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.1);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float cracks = abs(n2(vec2(ang * 4.5, r * 6.5 - TIME * 0.4)) - 0.5);
	float vein = 1.0 - smoothstep(0.0, 0.065, cracks);
	float wobble = (n2(vec2(ang * 3.0, TIME * 1.4)) - 0.5) * 0.07;
	float outer = exp(-pow((r - (0.90 + wobble)) / 0.042, 2.0));
	float inner_fill = smoothstep(progress + 0.08, max(0.0, progress - 0.16), r) * (0.14 + vein * 0.82);
	float val = (outer * (0.75 + 0.45 * progress) + inner_fill * (0.45 + 0.85 * progress)) * (1.0 - smoothstep(0.94, 1.0, r));
	if (val < 0.02) {
		discard;
	}
	vec3 col = mix(glow_col, vec3(2.8, 1.65, 0.65), smoothstep(0.85, 1.45, val));
	ALBEDO = col;
	ALPHA = clamp(val * 0.72, 0.0, 0.88);
}
