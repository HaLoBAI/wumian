shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D flare_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_color : source_color = vec3(0.18, 0.96, 3.25);
uniform vec3 core_color : source_color = vec3(3.60, 4.10, 4.50);

void vertex() {
	float u = clamp(progress, 0.0, 1.0);
	// Quick optical swell right at the sword tip, then razor-stretch horizontally on the lethal release beat
	float swell = sin(pow(u, 0.72) * 3.14159265);
	float snap = exp(-pow((u - 0.72) / 0.16, 2.0));
	float sx = length(MODEL_MATRIX[0].xyz) * (0.48 + swell * 0.68 + snap * 0.58);
	float sy = length(MODEL_MATRIX[1].xyz) * (0.48 + swell * 0.62 + snap * 0.16);
	float ang = (u - 0.5) * 0.22;
	float ca = cos(ang);
	float sa = sin(ang);
	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 rx = (cam_r * ca + cam_u * sa) * sx;
	vec3 ry = (-cam_r * sa + cam_u * ca) * sy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(rx, 0.0),
		vec4(ry, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float u = clamp(progress, 0.0, 1.0);
	float lum = texture(flare_tex, UV).r;
	if (lum < 0.008) {
		discard;
	}
	float fade_in = smoothstep(0.0, 0.12, u);
	float fade_out = 1.0 - smoothstep(0.78, 1.0, u);
	float snap = 1.0 + exp(-pow((u - 0.72) / 0.15, 2.0)) * 0.85;
	float rays = pow(lum, 0.82);
	float core = pow(lum, 2.65);
	float env = fade_in * fade_out * snap;
	ALBEDO = (outer_color * rays + core_color * core) * env;
	ALPHA = clamp(rays * env, 0.0, 1.0);
}
