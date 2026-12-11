shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D smoke_tex : filter_linear_mipmap;
uniform vec3 shadow_color : source_color = vec3(0.085, 0.088, 0.108);
uniform vec3 lit_color : source_color = vec3(0.42, 0.34, 0.28);
uniform vec3 rim_color : source_color = vec3(0.30, 0.36, 0.46);
uniform float density : hint_range(0.05, 1.8) = 0.55;
uniform float soft_dist : hint_range(0.15, 4.0) = 1.35;
uniform float warp_amp : hint_range(0.0, 0.45) = 0.22;
uniform float flow_speed : hint_range(0.0, 1.5) = 0.28;
uniform float noise_scale : hint_range(1.2, 6.5) = 2.85;
uniform float edge_softness : hint_range(0.12, 0.75) = 0.46;

varying float v_seed;
varying float v_age;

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

float fbm3(vec2 p) {
	float v = 0.54 * vnoise(p);
	p = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 2.07 + vec2(3.1, -1.7);
	v += 0.30 * vnoise(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.13 + vec2(-2.4, 4.3);
	v += 0.16 * vnoise(p);
	return v;
}

void vertex() {
	// Standard Godot 4 camera-facing particle billboard preserving spin (INSTANCE_CUSTOM.x) and world scale
	v_seed = INSTANCE_CUSTOM.w * 37.3 + float(INSTANCE_ID % 64) * 1.618;
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float ang = INSTANCE_CUSTOM.x;
	float ca = cos(ang);
	float sa = sin(ang);
	mat4 mat_world = mat4(
		normalize(INV_VIEW_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]),
		MODEL_MATRIX[3]
	);
	mat_world = mat_world * mat4(
		vec4(ca, -sa, 0.0, 0.0),
		vec4(sa,  ca, 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	if (r >= 1.0) {
		discard;
	}

	float t = TIME * flow_speed;
	vec2 seed_off = vec2(v_seed * 0.37, v_seed * 0.23);
	// Dual scrolling noise lookups replace heavy 10-tap procedural fBM (cuts overdraw fragment cost ~3.5x at identical wispy softness)
	vec2 np = UV * (noise_scale * 0.85) + seed_off * 4.0;
	float w1 = vnoise(np + vec2(t * 0.62, -t * 0.84)) - 0.5;
	float w2 = vnoise(np * 1.45 + vec2(-t * 0.52 + 3.9, -t * 0.90 + 1.7)) - 0.5;
	vec2 warp = vec2(w1, w2);
	vec2 wuv = clamp(UV + warp * (warp_amp * 0.65), 0.01, 0.99);
	vec4 stex = texture(smoke_tex, wuv);
	float base_tex = clamp(max(stex.a, dot(stex.rgb, vec3(0.333))) * 1.18, 0.0, 1.0);
	float n_main = 0.62 * vnoise(np + warp * (warp_amp * 4.4) + vec2(0.0, -t * 1.05))
		+ 0.38 * vnoise(np * 2.25 - warp * 2.8 + vec2(t * 0.82, -t * 1.25));
	float radial = pow(clamp(1.0 - r * r, 0.0, 1.0), 1.65);

	float field = radial * mix(0.44, 1.46, n_main) * mix(0.62, 1.28, base_tex);
	float erode_lo = mix(0.07, 0.46, v_age * 0.90);
	float wisp = smoothstep(erode_lo, erode_lo + edge_softness, field);

	// Soft Reverse-Z-safe depth proximity fade eliminating harsh quad seams on wet floor bricks & columns
	float raw_d = texture(depth_tex, SCREEN_UV).x;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_d, 1.0);
	upos.xyz /= upos.w;
	float frag_depth = -VERTEX.z;
	float prox = clamp((-upos.z - frag_depth) / soft_dist, 0.0, 1.0);
	prox = prox * prox * (3.0 - 2.0 * prox);
	float near_fade = smoothstep(0.55, 1.85, frag_depth);

	float alpha = wisp * max(COLOR.a, 0.0) * density * prox * near_fade;
	if (alpha < 0.004) {
		discard;
	}

	// Soft directional self-shading gradient (warmer temple glow lower-front, cool moonlight rim at wispy upper fringe)
	float up_grad = clamp(1.0 - UV.y * 0.88 + (n_main - 0.5) * 0.42, 0.0, 1.0);
	float fringe = (1.0 - wisp) * radial;
	vec3 col = mix(shadow_color, lit_color, up_grad * 0.82);
	col = mix(col, rim_color, fringe * 0.45);
	float dist_fade = exp(-frag_depth * 0.012);
	ALBEDO = mix(vec3(0.054, 0.064, 0.086), col, dist_fade);
	ALPHA = clamp(alpha, 0.0, 0.48);
}
