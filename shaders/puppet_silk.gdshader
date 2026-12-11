shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float braid_scale = 54.0;
uniform float sheen_strength : hint_range(0.0, 1.5) = 0.55;
uniform float shimmer_speed = 6.5;
uniform float height_fade_start = 4.6;
uniform float height_fade_end = 13.8;
uniform float blood_wick : hint_range(0.0, 1.0) = 0.0;
uniform float min_alpha_cut = 0.015;

varying vec3 v_world_pos;
varying vec3 v_tangent_approx;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), u);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_tangent_approx = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0001, 0.0, 0.0));
}

void fragment() {
	// UV.x in [0..1] spans ribbon width; UV.y is arc length in real-world meters
	float nx = UV.x * 2.0 - 1.0;
	float r = abs(nx);
	float s = UV.y;

	// Organic micro-fray waviness so threads read as spun raw silk/oiled hemp, never vector wireframe
	float slub = noise1(s * 7.4) * 0.65 + noise1(s * 23.0) * 0.35;
	float width_mod = mix(0.84, 1.04, slub);
	float rn = r / width_mod;

	// Crisp round cylindrical tube core + whisper-soft gossamer frayed silk halo
	float core_mask = 1.0 - smoothstep(0.46, 0.86, rn);
	float fuzz = (1.0 - smoothstep(0.55, 1.0, rn)) * (0.16 + 0.18 * noise1(s * 48.0 + nx * 6.0));
	float profile_alpha = clamp(core_mask + fuzz * 0.45, 0.0, 1.0);
	if (profile_alpha < min_alpha_cut) {
		discard;
	}

	// Cylindrical normal approximation across fiber cross-section
	float nz = sqrt(max(0.02, 1.0 - clamp(rn * rn, 0.0, 0.98)));

	// Dual-scale helical braided ply modulation (搓捻麻丝 / 琵琶缠弦)
	float ply_major = 0.5 + 0.5 * sin(s * braid_scale + nx * 3.8);
	float ply_fine = 0.5 + 0.5 * sin(s * (braid_scale * 2.65) - nx * 2.4 + slub * 2.2);
	float groove = mix(0.48, 1.08, ply_major * 0.72 + ply_fine * 0.28);

	// Off-center warm brazier light + opposite cool temple moonlight rim across the cylindrical strand
	float warm_diff = clamp(nz * 0.76 + nx * 0.44 + 0.12, 0.0, 1.0);
	float cool_rim = pow(clamp(1.0 - nz, 0.0, 1.0), 1.8) * smoothstep(-0.15, 0.85, -nx);
	float spec_band = pow(clamp(nz * 0.88 + nx * 0.34, 0.0, 1.0), 10.0) * (0.55 + 0.45 * ply_fine);

	// Delicate anisotropic glint riding along stretched silk ply (Kajiya-Kay inspired shimmer)
	float glint_wave = 0.5 + 0.5 * sin(s * 2.15 - TIME * shimmer_speed + v_world_pos.x * 1.4 + v_world_pos.z * 1.1);
	float aniso = pow(glint_wave, 4.5) * pow(nz, 3.0) * sheen_strength;

	// Warm hall firelight height falloff dissolving hauntingly into charred smoke up in the dome rafters
	float h = max(0.0, v_world_pos.y);
	float hall_lit = 1.0 - smoothstep(height_fade_start, height_fade_end, h);
	float low_warmth = 1.0 - smoothstep(0.15, 3.9, h);
	float center_lit = 1.0 - smoothstep(6.5, 15.5, length(v_world_pos.xz)) * 0.52;

	// Shift sterile flat cream toward shadowed oiled umber edges & aged raw-silk ivory sheen
	vec3 base = COLOR.rgb * groove * mix(0.76, 1.10, slub);
	vec3 shadow_col = base * vec3(0.24, 0.19, 0.15);
	vec3 warm_col = base * mix(vec3(0.92, 0.86, 0.76), vec3(1.14, 0.96, 0.74), low_warmth);
	vec3 col = mix(shadow_col, warm_col, smoothstep(0.08, 0.92, warm_diff));
	col += vec3(0.98, 0.88, 0.70) * (spec_band * 0.48 * (0.45 + 0.55 * low_warmth) + aniso * 0.62);
	col += vec3(0.56, 0.64, 0.76) * cool_rim * 0.24;

	// Subtle dried oxblood stain right where ultimate snare threads bite into the bloodied flagstones
	if (blood_wick > 0.01) {
		float wick = (1.0 - smoothstep(0.02, 0.48 + slub * 0.24, h)) * blood_wick;
		col = mix(col, vec3(0.24, 0.028, 0.020) * (0.65 + 0.55 * warm_diff), wick);
	}

	// Darken softly high overhead into the wooden rafters
	col *= mix(0.26, 1.0, hall_lit) * center_lit;
	float alpha = COLOR.a * profile_alpha * mix(0.16, 1.0, pow(hall_lit, 0.72));
	if (alpha < min_alpha_cut) {
		discard;
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.94);
}
