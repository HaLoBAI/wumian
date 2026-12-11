shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float phase = 0.0;
uniform float brightness = 1.15;

void fragment() {
	// Vertical profile: warmest inner candle belly centered slightly below equator, deep aged crimson near wooden rims
	float v = UV.y;
	float belly = exp(-pow((v - 0.54) / 0.31, 2.0));
	float cap_shade = smoothstep(0.0, 0.13, v) * smoothstep(1.0, 0.87, v);

	// Fine vertical bamboo frame ribs & faint horizontal oiled-paper coil weave
	float rib_v = pow(abs(sin(UV.x * 14.0 * 3.14159265)), 0.34);
	float rib_h = 0.90 + 0.10 * pow(abs(sin(v * 20.0 * 3.14159265)), 0.38);
	float frame = mix(0.20, 1.0, rib_v) * rib_h * mix(0.32, 1.0, cap_shade);

	// Gentle breath modulation (no jarring strobe)
	float pulse = 0.94 + 0.06 * sin(TIME * 2.25 + phase) * cos(TIME * 1.13 + phase * 0.7);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);

	vec3 silk_deep = vec3(0.26, 0.014, 0.008);
	vec3 silk_mid = vec3(0.64, 0.055, 0.016);
	vec3 core_glow = vec3(1.18, 0.17, 0.032);

	ALBEDO = mix(silk_deep, silk_mid, belly) * frame;
	vec3 emit_col = mix(vec3(0.28, 0.018, 0.006), core_glow, belly * (1.0 - fres * 0.52));
	EMISSION = emit_col * frame * pulse * brightness;
	ROUGHNESS = 0.76;
	SPECULAR = 0.22;
}
