shader_type canvas_item;
render_mode unshaded;

// Shaw Brothers / sumi-e high-contrast dramatic impact frame with diagonal calligraphic razor blade slits.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float slash_mode : hint_range(0.0, 2.0) = 0.0; // 0 = flash-through diagonal | 1 = cross-rift detonation | 2 = subtle gold shock
uniform float invert_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 accent : source_color = vec3(0.98, 0.22, 0.12);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float blade_slit(vec2 uv, vec2 center, float angle, float half_w, float half_len) {
	vec2 d = uv - center;
	float c = cos(angle);
	float s = sin(angle);
	vec2 r = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
	float along = clamp(abs(r.x) / max(0.001, half_len), 0.0, 1.0);
	float taper = pow(max(0.0, 1.0 - along * along), 1.35);
	float w = half_w * taper;
	if (w < 0.0001) {
		return 0.0;
	}
	float core = exp(-pow(r.y / (w * 0.42), 2.0));
	float halo = exp(-pow(r.y / (w * 2.4), 2.0)) * 0.48;
	return (core + halo) * smoothstep(1.0, 0.72, along);
}

void fragment() {
	if (strength <= 0.002) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	vec2 centered = (uv - vec2(0.5)) * vec2(1.7778, 1.0);
	float rad = length(centered);

	// Radial ink-speed streaks emanating from center
	float ang = atan(centered.y, centered.x);
	float ray = pow(0.5 + 0.5 * sin(ang * 44.0 + sin(ang * 13.0) * 2.2), 4.0);
	float streaks = ray * smoothstep(0.28, 0.96, rad) * strength * 0.52;

	// Subtle horizontal shear tear across the primary flash-through line
	vec2 sample_uv = uv;
	if (slash_mode < 0.5) {
		float side_s = sign((uv.y - 0.50) + (uv.x - 0.50) * 0.34);
		sample_uv.x += side_s * strength * 0.011;
	} else {
		sample_uv += normalize(centered + vec2(0.0001)) * (-strength * 0.009 * rad);
	}
	vec3 src = texture(screen_tex, clamp(sample_uv, vec2(0.001), vec2(0.999))).rgb;

	// High-contrast woodblock sumi-e monochrome treatment preserving blazing crimson/gold heat
	float luma = dot(src, vec3(0.299, 0.587, 0.114));
	float grain = (hash21(floor(uv * vec2(640.0, 360.0))) - 0.5) * 0.09;
	float ink = smoothstep(0.11, 0.74, luma + grain);
	vec3 ink_col = mix(vec3(0.025, 0.014, 0.014), vec3(0.94, 0.89, 0.79), ink);
	if (invert_mix > 0.01) {
		vec3 inv_col = mix(vec3(0.03, 0.01, 0.01), vec3(0.98, 0.94, 0.86), 1.0 - ink);
		ink_col = mix(ink_col, inv_col, invert_mix);
	}
	// Heavy dark brushstroke edge vignette
	float vig = smoothstep(0.32, 1.18, rad);
	ink_col *= (1.0 - vig * 0.62);
	ink_col = mix(ink_col, accent * 0.52, streaks * (1.0 - ink * 0.6));

	// Razor-sharp glowing blade tear slits
	float slit = 0.0;
	if (slash_mode < 0.5) {
		// One-Armed Swordsman sweeping low diagonal flash-through tear
		slit += blade_slit(centered, vec2(0.0, -0.02), -0.32, 0.019 * strength + 0.003, 1.25);
		slit += blade_slit(centered, vec2(0.06, 0.07), -0.25, 0.008 * strength + 0.0015, 0.98) * 0.72;
		slit += blade_slit(centered, vec2(-0.08, -0.09), -0.39, 0.007 * strength + 0.0012, 0.88) * 0.60;
	} else if (slash_mode < 1.5) {
		// Delayed X-cross crimson-gold detonation rifts
		slit += blade_slit(centered, vec2(0.02, 0.01), 0.62, 0.022 * strength + 0.0035, 1.08);
		slit += blade_slit(centered, vec2(0.02, 0.01), -0.58, 0.022 * strength + 0.0035, 1.08);
		slit += blade_slit(centered, vec2(0.0, -0.01), 0.04, 0.012 * strength + 0.002, 1.22) * 0.82;
	} else {
		// Vertical golden shock crack for staff slam / thunder snap
		slit += blade_slit(centered, vec2(0.0, 0.02), 1.54, 0.016 * strength + 0.002, 0.76);
		slit += blade_slit(centered, vec2(0.0, -0.04), 0.02, 0.009 * strength + 0.0015, 0.96) * 0.55;
	}

	float grade_w = clamp(strength * (slash_mode > 1.5 ? 0.42 : 0.86), 0.0, 0.90);
	vec3 out_col = mix(src, ink_col, grade_w);
	vec3 slit_rgb = mix(accent * 1.45, vec3(1.0, 0.98, 0.92), clamp(slit * 0.85, 0.0, 1.0));
	out_col += slit_rgb * slit * strength * 1.35;
	COLOR = vec4(out_col, 1.0);
}
