shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec3 core_color : source_color = vec3(0.052, 0.0018, 0.0015);
uniform vec3 edge_color : source_color = vec3(0.50, 0.016, 0.012);
uniform vec3 rim_emit : source_color = vec3(0.22, 0.0075, 0.0055);

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	// Restrained dark venous oxblood body catching crisp warm firelight along droplet curvature (no neon glow)
	float thin = pow(1.0 - ndotv, 1.90);
	float core_fres = pow(1.0 - ndotv, 3.6);
	vec3 col = mix(core_color, edge_color, thin) * COLOR.rgb;
	vec3 key_h = normalize(v + normalize(vec3(0.36, 0.78, 0.50)));
	float wet_dot = pow(max(0.0, dot(n, key_h)), 90.0);
	ALBEDO = col;
	ROUGHNESS = 0.088;
	METALLIC = 0.0;
	SPECULAR = 0.46;
	CLEARCOAT = 0.72;
	CLEARCOAT_ROUGHNESS = 0.055;
	EMISSION = rim_emit * (0.26 + thin * 0.62 + core_fres * 0.30) + vec3(0.96, 0.40, 0.32) * wet_dot * 0.34;
	ALPHA = COLOR.a;
}
