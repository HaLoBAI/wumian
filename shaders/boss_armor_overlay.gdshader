shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 hit_color : source_color = vec4(0.0);
uniform float invuln_strength : hint_range(0.0, 1.0) = 0.0;
uniform float clang_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.76, 0.84, 0.96);

void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.75);
	float sharp_rim = pow(1.0 - ndotv, 5.2);
	float inv_a = invuln_strength * (fresnel * 0.44 + sharp_rim * 0.42);
	float clang_a = clang_flash * (0.18 + fresnel * 0.82);
	vec3 col = hit_color.rgb * hit_color.a + rim_color * inv_a + vec3(1.18, 1.24, 1.38) * clang_a;
	float out_a = clamp(hit_color.a + inv_a + clang_a, 0.0, 0.90);
	if (out_a < 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = out_a;
}
