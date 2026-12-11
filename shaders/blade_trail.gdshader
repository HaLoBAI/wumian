shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 core_color : source_color = vec3(0.76, 0.72, 0.64);
uniform vec3 edge_color : source_color = vec3(0.14, 0.09, 0.07);
uniform vec3 ink_color : source_color = vec3(0.02, 0.015, 0.013);
uniform float opacity : hint_range(0.0, 1.0) = 0.28;
uniform float heat : hint_range(0.0, 2.0) = 0.65;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.45);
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
	// UV.x: 0 = leading steel edge, 1 = dissolving whisper-thin trailing air wake
	// UV.y: 0 = razor outer tip edge, 1 = mid-blade fade boundary
	float age = clamp(UV.x, 0.0, 1.0);
	float span = clamp(UV.y, 0.0, 1.0);
	float head_fade = smoothstep(0.0, 0.11, age);
	float tail_env = pow(1.0 - age, 2.45);

	float streak = n2(vec2(age * 6.0 - TIME * 1.8, span * 18.0)) * 0.65 + n2(vec2(age * 13.0, span * 38.0)) * 0.35;
	float body = pow(1.0 - span, 2.2) * smoothstep(0.0, 0.04, span) * smoothstep(0.32 + age * 0.45, 0.85, streak);
	// Needle-thin cold-steel glint strictly hugging the outer slicing edge — no bright blooming ribbons or flashing dots
	float hairline = exp(-pow(span / 0.032, 2.0)) * pow(1.0 - age, 1.9) * (0.62 + 0.38 * streak);

	float alpha = clamp((body * tail_env * 0.46 + hairline * 0.72) * head_fade * opacity, 0.0, 0.38);
	if (alpha < 0.015) {
		discard;
	}

	vec3 col = mix(ink_color, edge_color, smoothstep(0.25, 0.80, streak));
	col = mix(col, core_color, clamp(hairline * 0.92 * pow(1.0 - age, 0.8) * clamp(heat, 0.4, 0.9), 0.0, 0.9));
	// Hard-cap strictly below bloom threshold so metal trails stay subtle & filmic on camera
	ALBEDO = min(col, vec3(0.84, 0.80, 0.72));
	ALPHA = alpha;
}
