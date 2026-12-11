shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 0.12) = 0.036;
uniform vec3 rim_tint : source_color = vec3(1.1, 0.78, 0.48);

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	if (r > 1.0 || r < 0.001) {
		discard;
	}
	float ring_r = mix(0.12, 0.88, 1.0 - pow(1.0 - progress, 2.6));
	float band = mix(0.18, 0.075, progress);
	float d = (r - ring_r) / max(0.01, band);
	float wave = exp(-d * d) * (1.0 - progress);
	float edge_mask = 1.0 - smoothstep(0.84, 1.0, r);
	float disp = -d * wave * (strength * 0.44) * edge_mask;
	vec2 dir = p / r;
	vec2 suv = clamp(SCREEN_UV + dir * disp, vec2(0.002), vec2(0.998));

	// Pure, subtle air-compression lens distortion with restrained chromatic edge split (no murky halo circle)
	float ca = disp * 0.10;
	vec3 refr;
	refr.r = textureLod(screen_tex, clamp(suv + dir * ca, vec2(0.002), vec2(0.998)), wave * 0.35).r;
	refr.g = textureLod(screen_tex, suv, wave * 0.25).g;
	refr.b = textureLod(screen_tex, clamp(suv - dir * ca, vec2(0.002), vec2(0.998)), wave * 0.35).b;

	vec3 col = refr + rim_tint * (wave * 0.025 * (1.0 - progress));
	float a = clamp(wave * 1.15 * edge_mask, 0.0, 0.88);
	if (a < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
