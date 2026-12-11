shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float dir_sign = 1.0; // +1 sweeps UV.x 0->1, -1 sweeps 1->0
uniform vec3 edge_color : source_color = vec3(1.55, 1.72, 2.05);
uniform vec3 body_color : source_color = vec3(0.34, 0.44, 0.58);
uniform float intensity = 0.72;

void fragment() {
	float u = dir_sign >= 0.0 ? UV.x : (1.0 - UV.x);
	float v = UV.y; // 0 = inner faded trail, 1 = razor outer cutting lip
	float p = clamp(progress, 0.0, 1.0);

	float head = smoothstep(0.0, 0.46, p) * 1.08;
	float tail = smoothstep(0.16, 1.0, p) * 1.08;
	float in_head = 1.0 - smoothstep(head - 0.10, head + 0.02, u);
	float in_tail = smoothstep(tail - 0.34, tail + 0.04, u);
	float arc_env = in_head * in_tail;
	// Taper width smoothly at both ends so crescent tips pinch to fine sword-wind needles
	float taper = max(0.0, sin(clamp((u - (tail - 0.28)) / max(0.08, head - (tail - 0.28)), 0.0, 1.0) * 3.14159265));
	float v_inner = mix(0.86, 0.16, pow(taper, 0.62));
	float band = smoothstep(v_inner, min(0.95, v_inner + 0.46), v) * (1.0 - smoothstep(0.94, 1.0, v));

	// Delicate lengthwise wind-shear striations (restrained steel glint, never flat neon plastic)
	float shear = 0.72 + 0.28 * sin(v * 34.0 - u * 10.0 + p * 6.0) * sin(v * 68.0 + u * 5.0);
	float dv = (v - 0.90) / 0.048;
	float du = (u - head + 0.05) / 0.075;
	float razor_lip = exp(-(dv * dv)) * pow(taper, 0.45);
	float outer_mist = band * pow(max(v, 0.0), 1.65) * 0.44 * shear;
	float tip_flash = exp(-(du * du)) * razor_lip * 1.25;
	float fade = (1.0 - smoothstep(0.58, 1.0, p)) * smoothstep(0.0, 0.07, p);

	float lum = (outer_mist + razor_lip * 1.12 + tip_flash) * arc_env * fade * intensity;
	if (!(lum >= 0.006)) {
		discard;
	}
	vec3 col = body_color * outer_mist + edge_color * (razor_lip * 1.12 + tip_flash);
	ALBEDO = col * arc_env * fade * intensity;
	ALPHA = clamp(lum, 0.0, 0.92);
}
