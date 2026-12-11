shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never;

uniform sampler2D decal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7) + seed);
	p += dot(p, p + 19.19);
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
	float r = length(UV - vec2(0.5)) * 2.0;
	float grain = n2(UV * 12.5) * 0.62 + n2(UV * 29.0) * 0.38;
	float tex_a = texture(decal_tex, UV).a;
	if (tex_a < 0.03) {
		discard;
	}
	float spread_mask = 1.0 - smoothstep(max(0.05, grow * 1.18 - 0.16), max(0.08, grow * 1.18), r - (grain - 0.5) * 0.18);
	float h = tex_a * spread_mask * (0.86 + grain * 0.22);
	float alpha = smoothstep(0.14, 0.28, h);
	if (alpha < 0.02) {
		discard;
	}

	float eps = 0.0042;
	float hx = texture(decal_tex, clamp(UV + vec2(eps, 0.0), vec2(0.002), vec2(0.998))).a
		- texture(decal_tex, clamp(UV - vec2(eps, 0.0), vec2(0.002), vec2(0.998))).a;
	float hy = texture(decal_tex, clamp(UV + vec2(0.0, eps), vec2(0.002), vec2(0.998))).a
		- texture(decal_tex, clamp(UV - vec2(0.0, eps), vec2(0.002), vec2(0.998))).a;
	float micro_x = (n2(UV * 44.0 + vec2(0.08, 0.0)) - n2(UV * 44.0 - vec2(0.08, 0.0))) * 0.14;
	float micro_y = (n2(UV * 44.0 + vec2(0.0, 0.08)) - n2(UV * 44.0 - vec2(0.0, 0.08))) * 0.14;
	vec3 bump_n = normalize(vec3(-(hx * 2.4 + micro_x), -(hy * 2.4 + micro_y), 1.0));
	NORMAL_MAP = bump_n * 0.5 + vec3(0.5);
	NORMAL_MAP_DEPTH = 0.88;

	float pool_depth = smoothstep(0.24, 0.80, h);
	vec3 rim_blood = vec3(0.26, 0.0095, 0.0085);
	vec3 deep_clot = vec3(0.075, 0.0028, 0.0025);
	ALBEDO = mix(rim_blood, deep_clot, pool_depth);
	ROUGHNESS = mix(0.32, 0.15, pool_depth);
	METALLIC = 0.0;
	SPECULAR = 0.32;
	CLEARCOAT = 0.25;
	CLEARCOAT_ROUGHNESS = 0.17;
	EMISSION = mix(vec3(0.028, 0.0010, 0.0008), vec3(0.008, 0.0003, 0.0003), pool_depth);
	ALPHA = alpha * mix(0.72, 0.90, pool_depth);
}
