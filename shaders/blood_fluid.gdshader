shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_never;

uniform sampler2D splash_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float erode : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.2, 2.0) = 1.0;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	// Subtle forward shearing advection as droplets separate mid-flight
	vec2 uv = UV;
	uv.x = clamp(uv.x - erode * 0.055 * (1.0 - uv.x), 0.002, 0.998);
	float raw_a = texture(splash_tex, uv).a;
	if (raw_a < 0.025) {
		discard;
	}
	float turb = n2(vec2(uv.x * 5.2 - erode * 1.4, uv.y * 11.5)) * 0.60 + n2(uv * 22.0) * 0.40;
	// Erode thinner trailing webs earlier while dense leading bead ligaments persist cleanly
	float lead_keep = mix(0.86, 1.14, uv.x);
	float cut = erode * 0.78;
	float field = raw_a * lead_keep * (0.76 + turb * 0.44);
	float alpha = smoothstep(cut + 0.04, cut + 0.15, field) * (1.0 - smoothstep(0.78, 1.0, erode));
	if (alpha < 0.03) {
		discard;
	}

	// Finite-difference wet surface-tension normal turns flat card into glistening sculpted arterial filaments
	float eps = 0.0038;
	float hx = texture(splash_tex, clamp(uv + vec2(eps, 0.0), vec2(0.002), vec2(0.998))).a
		- texture(splash_tex, clamp(uv - vec2(eps, 0.0), vec2(0.002), vec2(0.998))).a;
	float hy = texture(splash_tex, clamp(uv + vec2(0.0, eps), vec2(0.002), vec2(0.998))).a
		- texture(splash_tex, clamp(uv - vec2(0.0, eps), vec2(0.002), vec2(0.998))).a;
	vec3 bump_n = normalize(vec3(-hx * 3.1, -hy * 3.1, 1.0));
	NORMAL_MAP = bump_n * 0.5 + vec3(0.5);
	NORMAL_MAP_DEPTH = 0.95;

	float thickness = smoothstep(0.05, 0.58, field - cut);
	vec3 backlit_ruby = vec3(0.58, 0.020, 0.015);
	vec3 deep_oxblood = vec3(0.14, 0.005, 0.004);
	vec3 col = mix(backlit_ruby, deep_oxblood, thickness) * darkness;

	vec3 view_n = normalize(vec3(-hx * 2.4, -hy * 2.4, 1.0));
	vec3 key_l = normalize(vec3(0.45, 0.72, 0.52));
	float ridge_spec = pow(max(0.0, dot(view_n, normalize(key_l + vec3(0.0, 0.0, 1.0)))), 34.0);
	float thin_rim = (1.0 - thickness) * smoothstep(0.02, 0.35, length(vec2(hx, hy)));

	ALBEDO = col;
	ROUGHNESS = 0.14;
	METALLIC = 0.0;
	SPECULAR = 0.46;
	CLEARCOAT = 0.32;
	CLEARCOAT_ROUGHNESS = 0.14;
	EMISSION = vec3(0.26, 0.009, 0.006) * (0.36 + thin_rim * 0.62) + vec3(0.95, 0.40, 0.24) * ridge_spec * 0.34;
	ALPHA = alpha * mix(0.84, 0.98, thickness);
}
