shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 fog_color : source_color = vec3(0.058, 0.072, 0.098);
uniform vec3 tint_color : source_color = vec3(0.82, 0.87, 0.94);
uniform float aerial_fog : hint_range(0.0, 0.75) = 0.24;
uniform float base_mist_height : hint_range(0.0, 0.55) = 0.22;
uniform float base_alpha_fade : hint_range(0.0, 0.5) = 0.0;
uniform float exposure : hint_range(0.3, 1.8) = 0.96;
uniform float lamp_boost : hint_range(0.0, 2.5) = 0.65;
uniform float phase = 0.0;

void fragment() {
	vec4 s = texture(albedo_tex, UV);
	if (s.a < 0.025) {
		discard;
	}
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 col = s.rgb * tint_color * exposure;

	// Subtle organic candle breath preserved strictly on tiny warm amber pagoda sanctuary door lamps
	float warm = clamp((s.r - s.b - 0.16) / 0.24, 0.0, 1.0) * clamp(s.r - 0.25, 0.0, 1.0);
	float pulse = 0.90 + 0.10 * sin(TIME * 2.1 + phase + h * 9.0);
	col += vec3(1.0, 0.52, 0.16) * warm * lamp_boost * pulse;

	// Soft nocturnal aerial perspective & denser mist pooling low behind the temple corridor eaves
	float low_mist = (1.0 - smoothstep(0.0, max(0.001, base_mist_height), h)) * 0.62;
	float fog_f = clamp(aerial_fog * (1.0 - h * 0.28) + low_mist, 0.0, 0.86) * (1.0 - warm * 0.65);
	ALBEDO = mix(col, fog_color, fog_f);
	float alpha_fade = base_alpha_fade > 0.001 ? smoothstep(0.03, 0.03 + base_alpha_fade, h) : 1.0;
	ALPHA = s.a * alpha_fade;
}
