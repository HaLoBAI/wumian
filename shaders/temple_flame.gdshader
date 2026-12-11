shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float phase : hint_range(0.0, 20.0) = 0.0;
uniform float intensity : hint_range(0.5, 6.0) = 2.6;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	// Cylindrical Y-axis billboard facing active camera cleanly
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 world_pos = MODEL_MATRIX[3].xyz;
	vec3 to_cam = cam_pos - world_pos;
	to_cam.y = 0.0;
	if (length(to_cam) > 0.001) {
		vec3 f = normalize(to_cam);
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		vec3 displaced = world_pos + r * (VERTEX.x * sx) + vec3(0.0, VERTEX.y * sy, 0.0);
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(displaced, 1.0);
	}
}

void fragment() {
	float t = TIME * 3.1 + phase;
	vec2 uv = vec2(UV.x, 1.0 - UV.y); // uv.y = 0 base, 1 tip
	float sway = (noise2(vec2(uv.y * 2.4 - t * 0.9, phase)) - 0.5) * 0.42 * pow(uv.y, 1.35);
	float x = (uv.x - 0.5 + sway) * 2.0;
	float n1 = noise2(vec2(x * 2.1 + 1.3, uv.y * 3.6 - t * 1.65));
	float n2 = noise2(vec2(x * 4.4 - 0.7, uv.y * 6.8 - t * 2.55));
	float turb = n1 * 0.62 + n2 * 0.38;

	float width = mix(0.86, 0.02, pow(uv.y, 0.76)) * (0.72 + turb * 0.56);
	float body = 1.0 - smoothstep(width * 0.25, max(0.01, width), abs(x));
	float base_fade = smoothstep(0.0, 0.14, uv.y);
	float tip_fade = 1.0 - smoothstep(0.45, 0.98, uv.y + (0.5 - turb) * 0.38);
	float flame = clamp(body * base_fade * tip_fade, 0.0, 1.0);
	if (flame < 0.015) {
		discard;
	}

	float core = clamp((1.0 - abs(x) / max(0.04, width * 0.52)) * (1.0 - uv.y * 1.25) * (0.7 + n2 * 0.5), 0.0, 1.0);
	vec3 col_outer = vec3(1.15, 0.18, 0.02);
	vec3 col_mid = vec3(1.95, 0.68, 0.08);
	vec3 col_core = vec3(3.1, 2.55, 1.45);
	vec3 col = mix(col_outer, col_mid, smoothstep(0.18, 0.68, flame + turb * 0.25));
	col = mix(col, col_core, smoothstep(0.15, 0.85, core));
	ALBEDO = col * (intensity * 0.52);
	ALPHA = flame * 0.94;
}
