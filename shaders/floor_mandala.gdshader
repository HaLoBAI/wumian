shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D brick_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_ao : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D med_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D med_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D med_rough : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D med_ao : filter_linear_mipmap_anisotropic, repeat_disable;

uniform float arena_radius = 15.2;
uniform float tile_meters = 3.85;
uniform float medallion_radius = 6.25;
uniform float wetness = 0.56;

varying vec2 v_world_xz;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	v += 0.55 * vnoise(p);
	v += 0.30 * vnoise(p * 2.17 + vec2(4.2, -1.9));
	v += 0.15 * vnoise(p * 4.43 + vec2(-2.7, 6.1));
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_xz = wp.xz;
}

void fragment() {
	float dist = length(v_world_xz);
	float sq_norm = max(abs(v_world_xz.x), abs(v_world_xz.y)) / 17.2;

	// High-frequency tiled Minnan smoked herringbone red-brick & Quanzhou granite flagstones
	vec2 buv = v_world_xz / tile_meters;
	vec3 b_col = texture(brick_albedo, buv).rgb;
	vec3 b_nrm = texture(brick_normal, buv).rgb;
	float b_rgh = texture(brick_rough, buv).r;
	float b_ao = texture(brick_ao, buv).r;

	// Centered weathered Song-dynasty Quanzhou granite altar medallion & radial brick collar
	vec2 muv = v_world_xz / (medallion_radius * 2.0) + vec2(0.5);
	float r_med = dist / medallion_radius;
	float med_mask = 1.0 - smoothstep(0.76, 0.94, r_med);
	vec2 muv_c = clamp(muv, 0.002, 0.998);
	vec3 m_col = texture(med_albedo, muv_c).rgb;
	vec3 m_nrm = texture(med_normal, muv_c).rgb;
	float m_rgh = texture(med_rough, muv_c).r;
	float m_ao = texture(med_ao, muv_c).r;

	vec3 col = mix(b_col, m_col * 1.06, med_mask);
	vec3 nrm = mix(b_nrm, m_nrm, med_mask);
	float rgh = mix(b_rgh, m_rgh, med_mask);
	float ao = mix(b_ao, m_ao, med_mask);

	// Broad organic grime, subtle soot patches & weathered dampness breaking up tile repetition
	float macro = fbm3(v_world_xz * 0.19 + vec2(1.7, -3.4));
	float micro = fbm3(v_world_xz * 0.62 + vec2(-5.1, 2.8));
	float damp_field = macro * 0.68 + micro * 0.32 + (1.0 - ao) * 0.18;
	// Subtle after-rain dark wet apron & isolated shallow puddles reflecting red lanterns & moonlight
	float damp = smoothstep(0.42, 0.68, damp_field) * wetness;
	float puddle = smoothstep(0.64, 0.77, damp_field) * wetness;

	// Subtle dark border along the straight square granite cliff terrace balustrade
	float edge_vig = 1.0 - smoothstep(0.82, 1.04, sq_norm) * 0.44;
	float macro_tint = mix(0.78, 1.12, macro);
	col *= vec3(0.66, 0.60, 0.57) * macro_tint * edge_vig;
	// Wet porous clay brick & granite darken slightly and enrich saturation slightly
	float wet_dark = mix(1.0, 0.56, damp * 0.65 + puddle * 0.35);
	col *= wet_dark;

	// Subtle cool-indigo rain reflection lift inside recessed seam puddles + controlled night gloss
	float final_rough = mix(rgh, 0.42, damp * 0.62);
	final_rough = mix(final_rough, 0.20, puddle);
	vec3 final_nrm = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.82);

	// Slight incised seam darkening right where the radial brick ring locks into the plaza field
	float ring_seam = 1.0 - exp(-pow((r_med - 0.88) / 0.022, 2.0)) * 0.34;
	col *= ring_seam;

	ALBEDO = col;
	NORMAL_MAP = final_nrm;
	NORMAL_MAP_DEPTH = mix(1.18, 0.25, puddle);
	ROUGHNESS = clamp(final_rough, 0.12, 0.96);
	AO = mix(0.48, 1.0, ao);
	AO_LIGHT_AFFECT = 0.55;
	METALLIC = mix(0.04, 0.12, puddle);
	SPECULAR = mix(0.46, 0.86, max(damp * 0.5, puddle));
}
