shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 base_color : source_color = vec3(0.56, 0.50, 0.45);
uniform vec3 cool_color : source_color = vec3(0.38, 0.43, 0.52);
uniform float opacity : hint_range(0.02, 0.7) = 0.24;
uniform float speed = 0.36;
uniform float phase = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	return 0.56 * vnoise(p) + 0.29 * vnoise(p * 2.13 + vec2(2.7, -1.9)) + 0.15 * vnoise(p * 4.41 + vec2(-3.4, 5.2));
}

void fragment() {
	// h = 0 at cauldron glowing ash mouth -> 1 fading high toward temple eaves
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = TIME * speed + phase;

	// Sinuous meandering sandalwood incense thread broadening and dispersing as it ascends into night breeze
	float sway = sin(h * 5.6 - t * 2.4) * (0.04 + h * 0.16) + sin(h * 10.5 - t * 3.8 + 1.3) * (h * 0.065);
	float turb = (fbm(vec2(UV.x * 3.6 + phase, h * 3.8 - t * 1.45)) - 0.5) * (0.07 + h * 0.36);
	float dx = (UV.x - 0.5) - sway - turb;

	float half_w = mix(0.045, 0.30, pow(h, 0.78));
	float core = exp(-pow(dx / half_w, 2.0));
	float strand2 = exp(-pow((dx - sin(h * 7.8 - t * 2.9) * (0.06 + h * 0.08)) / (half_w * 0.52), 2.0)) * 0.65;

	float break_n = fbm(vec2(UV.x * 5.2 + turb * 2.4, h * 5.8 - t * 2.05));
	float dissolve = smoothstep(mix(0.14, 0.48, h), mix(0.46, 0.84, h), break_n + core * 0.34);

	float v_env = smoothstep(0.0, 0.12, h) * pow(clamp(1.0 - h, 0.0, 1.0), 1.15);
	float h_env = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float alpha = (core * 0.78 + strand2) * dissolve * v_env * h_env * opacity;
	if (alpha < 0.004) {
		discard;
	}

	// Warm incense ash under-glow right near embers cooling smoothly into silver-slate mountain night mist
	vec3 col = mix(base_color * 1.15, cool_color, smoothstep(0.08, 0.72, h));
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.38);
}
