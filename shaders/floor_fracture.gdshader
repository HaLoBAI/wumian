shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never;

uniform float seed = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0; // 1 = fresh break, 0 = seamlessly healed back into temple flagstones
uniform float mode : hint_range(0.0, 1.0) = 0.0; // 0 = radial shattered crater, 1 = elongated blade gouge / drag skid furrow
uniform float strength : hint_range(0.3, 1.6) = 1.0;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)) + seed * 17.3, dot(p, vec2(269.5, 183.3)) + seed * 31.7);
	return fract(sin(p) * 43758.5453);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed * 0.73);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

// Single-pass 3x3 F2-F1 Voronoi returning (edge distance, cell id hash, secondary tilt hash)
vec3 voronoi_plate(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best_cell = vec2(0.0);
	vec2 best_r = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.88 + 0.06;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best_cell = n + g;
				best_r = r;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float cid = hash21(best_cell);
	vec2 tilt_dir = normalize(hash22(best_cell + 19.4) - 0.5 + vec2(0.001));
	float tilt_h = dot(best_r, tilt_dir) * 0.5 + 0.5;
	return vec3(sqrt(d2) - sqrt(d1), cid, tilt_h);
}

void fragment() {
	if (fade <= 0.008) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float reveal = max(0.05, grow);
	float r = length(p);
	if (mode < 0.5 && r > 0.98 * reveal) {
		discard;
	}
	if (mode >= 0.5 && (abs(p.y) > 0.98 * reveal || abs(p.x) > 0.64)) {
		discard;
	}

	vec2 warp_lo = vec2(fbm3(p * 4.4 + 1.3), fbm3(p * 4.4 + 9.2)) - 0.5;
	vec2 warp_hi = vec2(vnoise(p * 16.5 + 2.7), vnoise(p * 16.5 + 11.4)) - 0.5;
	vec2 pw = p + warp_lo * 0.16 + warp_hi * 0.028;

	float h = 0.0;
	float crack_deep = 0.0;
	float crack_fine = 0.0;
	float chip_lip = 0.0;
	float cell_shade = 0.0;
	float scorch = 0.0;
	float core_weight = 0.0;

	if (mode < 0.5) {
		float rw = length(pw);
		float edge_fade = 1.0 - smoothstep(0.56 * reveal, 0.96 * reveal, rw);
		if (edge_fade <= 0.004) {
			discard;
		}
		float ang = atan(pw.y, pw.x);
		float spokes = 8.0 + floor(fract(seed * 1.37) * 5.0);
		float ang_j = ang + warp_lo.x * 0.62 + (vnoise(vec2(ang * 4.0, rw * 9.5)) - 0.5) * 0.28 + warp_hi.x * 0.09;
		float sector_f = ang_j * spokes / 6.2831853;
		float spoke_id = floor(sector_f + 0.5);
		float spoke_rnd = hash21(vec2(mod(spoke_id, spokes), seed * 2.31));
		float spoke_reach = mix(0.46, 0.96, spoke_rnd) * reveal;
		float spoke_env = 1.0 - smoothstep(spoke_reach * 0.58, spoke_reach, rw);
		float rad_dist = abs(fract(sector_f + 0.5) - 0.5) * 2.0 * max(0.08, rw) * 1.46;

		// Two organic asymmetric Hertzian concentric impact shock rings
		float ring1_r = 0.30 + warp_lo.y * 0.11;
		float ring2_r = 0.57 + warp_lo.x * 0.13;
		float ring1_d = abs(rw - ring1_r);
		float ring2_d = abs(rw - ring2_r);
		float ring1_break = smoothstep(0.24, 0.62, vnoise(vec2(ang * 3.5 + seed, 2.4)));
		float ring2_break = smoothstep(0.36, 0.76, vnoise(vec2(ang * 4.8 + seed * 1.7, 7.1)));

		// Multi-tier fractured Quanzhou granite plates (coarse tilted blocks + fine cobweb splinters)
		vec3 v1 = voronoi_plate(pw * 5.6 + warp_hi * 0.18);
		float crack_v2 = 0.0;
		float rubble_spall = 0.0;
		if (rw < 0.72) {
			vec3 v2 = voronoi_plate(pw * 12.8 + 4.2);
			float v2_env = 1.0 - smoothstep(0.18, 0.72, rw);
			crack_v2 = (1.0 - smoothstep(0.012, 0.056, v2.x)) * v2_env * 0.78;
			rubble_spall = step(0.68, v2.y) * smoothstep(0.05, 0.14, v2.x) * (1.0 - smoothstep(0.10, 0.44, rw));
		}

		float str_c = clamp(strength, 0.7, 1.45);
		float w_spoke = mix(0.082, 0.014, smoothstep(0.0, 0.88, rw)) * mix(0.55, 1.32, spoke_rnd) * str_c;
		float w_v1 = mix(0.072, 0.018, smoothstep(0.0, 0.86, rw)) * str_c;
		float crack_rad = (1.0 - smoothstep(w_spoke * 0.24, w_spoke, rad_dist)) * spoke_env;
		float crack_r1 = (1.0 - smoothstep(0.008, 0.036 * str_c, ring1_d)) * ring1_break * edge_fade;
		float crack_r2 = (1.0 - smoothstep(0.006, 0.026 * str_c, ring2_d)) * ring2_break * edge_fade;
		float crack_v1 = (1.0 - smoothstep(w_v1 * 0.28, w_v1 * 1.18, v1.x)) * (1.0 - smoothstep(0.34, 0.90, rw));
		float pit = (1.0 - smoothstep(0.04, 0.26, rw)) * (0.58 + 0.42 * vnoise(pw * 15.0));

		crack_deep = clamp(max(max(crack_rad, crack_v1), max(crack_r1 * 0.92, pit)) * edge_fade, 0.0, 1.0);
		crack_fine = clamp(max(crack_v2, crack_r2 * 0.82) * edge_fade, 0.0, 1.0);

		// Crisp freshly sheared granite rims hugging major fissures and concentric rings
		float lip_rad = smoothstep(w_spoke * 0.68, w_spoke * 1.25, rad_dist) * (1.0 - smoothstep(w_spoke * 1.25, w_spoke * 3.0, rad_dist)) * spoke_env;
		float lip_v1 = smoothstep(w_v1 * 0.74, w_v1 * 1.35, v1.x) * (1.0 - smoothstep(w_v1 * 1.35, w_v1 * 2.9, v1.x)) * (1.0 - smoothstep(0.38, 0.90, rw));
		float lip_r1 = smoothstep(0.018, 0.042, ring1_d) * (1.0 - smoothstep(0.042, 0.088, ring1_d)) * ring1_break;
		chip_lip = clamp(max(max(lip_rad, lip_v1), lip_r1 * 0.8 + rubble_spall * 0.42) * (0.48 + 0.52 * vnoise(pw * 26.0)) * edge_fade, 0.0, 1.0);

		float plate_zone = (1.0 - smoothstep(0.20, 0.76, rw)) * smoothstep(0.02, 0.14, v1.x);
		cell_shade = mix(v1.y, v1.z, 0.55) * plate_zone;
		scorch = (1.0 - smoothstep(0.05, 0.42, rw)) * (0.55 + 0.45 * warp_lo.x);
		h = (v1.z - 0.5) * 0.42 * plate_zone + (v1.y - 0.5) * 0.24 * plate_zone + chip_lip * 0.30 + rubble_spall * 0.16 - crack_deep * 1.15 - crack_fine * 0.52 - pit * 0.38;
		core_weight = clamp(crack_deep * 0.88 + crack_fine * 0.46 + (1.0 - rw) * 0.34, 0.0, 1.0);
	} else {
		// Detailed carved blade furrow / kneeling Boss heavy iron-greave drag skid track
		float vy = p.y / reveal;
		float bend = (vnoise(vec2(vy * 3.6, seed * 2.1)) - 0.5) * 0.13;
		float taper = sin(clamp((vy + 0.96) / 1.92, 0.0, 1.0) * 3.14159265);
		float half_w = (0.028 + 0.068 * pow(taper, 0.48)) * clamp(strength, 0.75, 1.48);
		float dx = p.x - bend + warp_lo.x * 0.030 + warp_hi.x * 0.010;
		float d = abs(dx);
		if (d > half_w * 5.2) {
			discard;
		}
		float trench = 1.0 - smoothstep(half_w * 0.34, half_w * 1.05, d);
		// Fine parallel iron-scrape striations scored lengthwise inside the dragged stone channel
		float rake_n = vnoise(vec2(dx * 54.0 + seed * 3.7, vy * 5.2));
		float striations = smoothstep(0.32, 0.78, sin(dx * 78.0 + rake_n * 3.2) * 0.5 + 0.5) * (1.0 - smoothstep(half_w * 0.25, half_w * 1.75, d)) * pow(taper, 0.38);

		// Chevron diagonal stress splinters flaring off the dragged trench edges
		vec2 chev_uv = vec2(dx * 12.6, (pw.y - d * 1.35) * 6.8);
		vec3 vs = voronoi_plate(chev_uv);
		float side_env = (1.0 - smoothstep(half_w * 0.72, half_w * 4.9, d)) * pow(taper, 0.46);
		float splinter = (1.0 - smoothstep(0.012, 0.056, vs.x)) * side_env * 0.88;
		float micro_chip = (1.0 - smoothstep(0.010, 0.044, voronoi_plate(chev_uv * 2.1 + 3.7).x)) * side_env * 0.52;

		crack_deep = clamp(max(trench * (0.82 + 0.18 * rake_n), striations * 0.78), 0.0, 1.0);
		crack_fine = clamp(max(splinter, micro_chip), 0.0, 1.0);
		chip_lip = clamp(
			smoothstep(half_w * 0.74, half_w * 1.32, d) *
			(1.0 - smoothstep(half_w * 1.32, half_w * 3.45, d)) *
			pow(taper, 0.40) * (0.46 + 0.54 * vnoise(vec2(p.x * 28.0, p.y * 18.0 + seed))),
			0.0, 1.0
		);
		cell_shade = side_env * mix(vs.y, vs.z, 0.5) * 0.68;
		scorch = trench * 0.55 * pow(taper, 0.5);
		h = chip_lip * 0.36 - trench * 1.12 - striations * 0.48 - splinter * 0.64 + (vs.z - 0.5) * 0.22 * side_env;
		core_weight = clamp(crack_deep * 0.90 + crack_fine * 0.44 + pow(taper, 0.6) * 0.24, 0.0, 1.0);
	}

	float grit_m = vnoise(p * 22.0 + seed * 3.3);
	float grit_f = vnoise(p * 52.0 + seed * 5.1);
	float quartz = smoothstep(0.80, 0.97, vnoise(p * 86.0 + seed * 8.9));
	float grit = grit_m * 0.62 + grit_f * 0.38;

	float crack = max(crack_deep, crack_fine);
	float dust = (mode < 0.5)
		? (1.0 - smoothstep(0.14, 0.86 * reveal, r)) * smoothstep(0.32, 0.78, grit) * 0.52
		: (1.0 - smoothstep(0.04, 0.52, abs(p.x))) * smoothstep(0.36, 0.80, grit) * 0.44 * cell_shade;
	float plate_alpha = (mode < 0.5) ? smoothstep(0.08, 0.68, cell_shade) * 0.38 : smoothstep(0.10, 0.58, cell_shade) * 0.24;

	// Imperceptible outside-in lossless healing: dust and fine hairlines silently knit into stone before deep cores soften away
	float heal_t = clamp(fade, 0.0, 1.0);
	float heal_noise = grit * 0.28 + core_weight * 0.72;
	float heal_env = (heal_t >= 0.995) ? 1.0 : smoothstep(1.0 - heal_t * 1.18, 1.24 - heal_t * 1.08, heal_noise) * smoothstep(0.0, 0.28, heal_t);

	float alpha = clamp((crack_deep * 0.98 + crack_fine * 0.82 + chip_lip * 0.84 + dust * 0.62 + plate_alpha) * heal_env, 0.0, 0.96);
	if (alpha < 0.02) {
		discard;
	}

	// Zero-extra-tap analytic screen-space normal perturbation clamped cleanly to stay dry matte granite (zero metallic glare)
	vec3 dp_dx = dFdx(VERTEX);
	vec3 dp_dy = dFdy(VERTEX);
	vec3 surf_n = normalize(NORMAL);
	vec3 r1 = cross(dp_dy, surf_n);
	vec3 r2 = cross(surf_n, dp_dx);
	float det = dot(dp_dx, r1);
	if (abs(det) > 1e-6) {
		float relief = mix(0.08, 0.24, heal_t);
		float gx = clamp(dFdx(h), -0.35, 0.35);
		float gy = clamp(dFdy(h), -0.35, 0.35);
		vec3 grad = sign(det) * (gx * r1 + gy * r2);
		NORMAL = normalize(abs(det) * surf_n - grad * relief);
	}

	vec3 crevice_col = vec3(0.016, 0.013, 0.011);
	vec3 scorch_col = vec3(0.048, 0.039, 0.033);
	vec3 bruise_col = mix(vec3(0.115, 0.098, 0.084), vec3(0.215, 0.186, 0.160), grit);
	vec3 chip_col = mix(vec3(0.30, 0.26, 0.22), vec3(0.42, 0.365, 0.315), grit) + vec3(0.05, 0.045, 0.038) * quartz;
	vec3 dust_col = mix(vec3(0.24, 0.21, 0.18), vec3(0.32, 0.28, 0.24), grit_f);

	float plate_tint = clamp(cell_shade, 0.0, 1.0);
	vec3 col = mix(bruise_col, dust_col, dust);
	col = mix(col, scorch_col, scorch * 0.45 * heal_t);
	col = mix(col, col * (0.76 + plate_tint * 0.38), plate_tint * 0.52);
	col = mix(col, chip_col, chip_lip * 0.86);
	col = mix(col, mix(bruise_col * 0.38, crevice_col, smoothstep(0.08, 0.72, crack_deep)), smoothstep(0.10, 0.78, crack));

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = mix(0.94, 1.0, clamp(crack + dust * 0.75, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = mix(0.08, 0.01, crack_deep);
}
