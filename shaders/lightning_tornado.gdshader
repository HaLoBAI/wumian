shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float reflected : hint_range(0.0, 1.0) = 0.0;
uniform float shell_layer : hint_range(0.0, 1.0) = 0.0; // 0 = dense dark inner core, 1 = ragged swirling outer wind veil
uniform float seed_val = 0.0;
uniform float intensity : hint_range(0.0, 1.5) = 1.0;

varying float v_h;
varying float v_ang;
varying vec3 v_world_nrm;
varying vec3 v_world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031 + vec3(0.13, 0.19, 0.27));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash31(i), hash31(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 0.0)), hash31(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0.0, 0.0, 1.0)), hash31(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 1.0)), hash31(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z
	);
}

float fbm(vec3 p) {
	float v = 0.56 * n3(p);
	p = p * 2.08 + vec3(3.7, -2.1, 1.9);
	v += 0.29 * n3(p);
	p = p * 2.12 + vec3(-1.8, 4.3, -2.6);
	v += 0.15 * n3(p);
	return v;
}

void vertex() {
	float h = clamp(UV.y, 0.0, 1.0);
	v_h = h;
	v_ang = UV.x * 6.2831853;
	float t = TIME;

	// Living sinuous S-curve column sway & traveling vortex expansion pulses
	float sway_env = smoothstep(0.0, 0.85, h);
	float sway_amp = mix(0.38, 0.56, shell_layer) * sway_env;
	float sx = sin(h * 3.8 - t * 6.8 + seed_val) * sway_amp + cos(h * 7.2 - t * 11.2 + seed_val * 1.7) * (sway_amp * 0.26);
	float sz = cos(h * 3.5 - t * 6.3 + seed_val * 1.3) * sway_amp + sin(h * 6.8 - t * 10.6 - seed_val) * (sway_amp * 0.26);

	float rib = 1.0 + sin(h * 11.5 - t * 14.5 + v_ang * 2.0 + seed_val) * mix(0.075, 0.13, shell_layer) * (0.25 + 0.75 * h);
	VERTEX.xz = VERTEX.xz * rib + vec2(sx, sz);

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = v_h;
	float t = TIME;
	float spin_spd = mix(9.2, 6.6, shell_layer);
	float twist = h * mix(10.8, 7.6, shell_layer) - t * spin_spd + seed_val;
	float a = v_ang + twist;

	// Sample on seamless helical cylinder coordinates so there is zero vertical UV seam
	float rad_c = mix(1.45, 2.05, shell_layer);
	vec3 sp = vec3(cos(a) * rad_c, h * mix(5.2, 4.0, shell_layer) - t * mix(4.2, 3.1, shell_layer), sin(a) * rad_c + seed_val * 0.7);
	float warp = fbm(sp * 0.92);
	float ribbons = fbm(sp * vec3(1.15, 1.85, 1.15) + vec3(warp * 1.35, -warp * 0.9, warp * 1.15));

	// Tight diagonal shear striations conveying violent gale speed
	float a2 = v_ang * 2.0 + h * 15.5 - t * 13.4 + warp * 3.2 + seed_val;
	float streak = pow(clamp(0.5 + 0.5 * sin(a2), 0.0, 1.0), 2.4);

	float n_dot_v = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_soft = smoothstep(0.04, mix(0.46, 0.58, shell_layer), n_dot_v);
	float rim_glow = pow(1.0 - n_dot_v, 2.25);

	float bot_fade = smoothstep(0.0, 0.09, h);
	float top_fade = smoothstep(1.0, mix(0.68, 0.60, shell_layer), h);
	float density_field = ribbons * 0.76 + streak * 0.42;
	float lo = mix(0.32, 0.44, shell_layer) + (1.0 - top_fade) * 0.24;
	float hi = lo + mix(0.40, 0.36, shell_layer);
	float mask = smoothstep(lo, hi, density_field) * bot_fade * top_fade * edge_soft;

	// Stuttering internal storm-cloud sheet lightning & razor-thin plasma veins inside the dark funnel
	float flick_t = floor(t * 16.0 + seed_val * 5.0);
	float bolt_gate = step(0.46, hash31(vec3(flick_t, floor(h * 3.5), seed_val)));
	float bolt_a = v_ang + h * 13.0 - t * 11.0 + (warp - 0.5) * 4.6 + seed_val * 2.1;
	float vein_wave = abs(sin(bolt_a));
	float vein = pow(clamp(1.0 - vein_wave, 0.0, 1.0), mix(34.0, 44.0, shell_layer)) * (0.28 + 0.88 * bolt_gate);
	float sheet_flash = pow(clamp(ribbons * 1.12 - 0.28, 0.0, 1.0), 3.4) * (0.16 + 0.56 * bolt_gate);

	// Ground-skimming warm red-brick temple dust fading upward into a bold dark soot-slate tempest funnel
	vec3 base_dust = vec3(0.30, 0.23, 0.19);
	vec3 core_dark = vec3(0.030, 0.036, 0.052);
	vec3 gale_mid = vec3(0.20, 0.23, 0.30);
	vec3 wind_col = mix(core_dark, gale_mid, smoothstep(0.26, 0.88, density_field));
	wind_col = mix(base_dust * 0.90, wind_col, smoothstep(0.0, 0.28, h));

	vec3 storm_bolt = vec3(0.48, 0.86, 1.95);
	vec3 storm_core = vec3(1.55, 2.02, 2.95);
	vec3 jade_bolt = vec3(0.22, 1.48, 1.32);
	vec3 jade_core = vec3(1.20, 2.55, 2.28);

	vec3 elec_col = mix(storm_bolt, jade_bolt, reflected);
	vec3 elec_hot = mix(storm_core, jade_core, reflected);

	vec3 final_col = wind_col;
	final_col += elec_col * (sheet_flash * mix(0.42, 0.26, shell_layer) + rim_glow * mix(0.26, 0.42, shell_layer));
	final_col += mix(elec_col, elec_hot, smoothstep(0.40, 0.95, vein)) * vein * mix(1.05, 1.35, shell_layer);

	float alpha_base = mask * mix(0.90, 0.58, shell_layer);
	float alpha_arc = vein * bot_fade * top_fade * mix(0.48, 0.62, shell_layer);
	float alpha = clamp((alpha_base + alpha_arc) * intensity, 0.0, 0.94);
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = alpha;
}
