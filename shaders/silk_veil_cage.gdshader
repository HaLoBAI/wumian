shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_never;

uniform sampler2D cocoon_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cocoon_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cocoon_rough : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hessian_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(4.5, 2.2);
uniform float detail_scale = 3.6;
uniform vec3 tint_col : source_color = vec3(0.76, 0.67, 0.54);
uniform vec3 stain_col : source_color = vec3(0.24, 0.042, 0.032);
uniform float opacity_scale : hint_range(0.0, 1.5) = 0.88;
uniform float alpha_cut_bias : hint_range(-0.2, 0.4) = 0.08;
uniform float sway_amp = 0.08;
uniform float drop_progress : hint_range(0.0, 1.0) = 1.0;
uniform float height_fade_start = 4.6;
uniform float height_fade_end = 12.2;
uniform float stain_height = 0.78;
uniform float rim_fade : hint_range(0.0, 1.0) = 0.34;
uniform float is_cocoon_wrap : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying float v_uv_y;

void vertex() {
	v_uv_y = UV.y;
	float h_pin = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	if (is_cocoon_wrap < 0.5) {
		float w1 = sin(TIME * 2.9 + UV.x * 18.8495 + UV.y * 5.2);
		float w2 = cos(TIME * 5.4 - UV.x * 31.4159 + UV.y * 11.0) * 0.36;
		VERTEX += NORMAL * ((w1 + w2) * sway_amp * h_pin);
	} else {
		float pulse = sin(TIME * 22.0 + UV.y * 14.0) * sway_amp;
		VERTEX += NORMAL * (pulse * h_pin);
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Rapid eerie plunge-from-rafters reveal on UV.y (1 = top dome, 0 = floor stakes)
	float cut_v = 1.0 - drop_progress;
	float ragged = texture(cocoon_tex, UV * uv_scale * vec2(1.4, 0.7)).r * 0.14;
	float reveal = smoothstep(cut_v - 0.08, cut_v + 0.06, v_uv_y + ragged);
	if (reveal <= 0.01) {
		discard;
	}

	vec2 uv_m = UV * uv_scale;
	vec4 tex = texture(cocoon_tex, uv_m);
	// Secondary faint counter-draped depth layer adds genuine tangled multi-plane cocoon richness
	float a_main = smoothstep(alpha_cut_bias, 0.80, tex.a);
	float raw_a = pow(a_main, 1.08);

	// Soft tattered edge taper near bottom stake seam and fading seamlessly into abyssal rafters up top
	float bot_fade = (is_cocoon_wrap > 0.5)
		? smoothstep(0.0, 0.14, v_uv_y) * (1.0 - smoothstep(0.86, 1.0, v_uv_y))
		: smoothstep(0.0, 0.04, v_uv_y + tex.r * 0.05);
	float top_fade = (is_cocoon_wrap > 0.5)
		? 1.0
		: (1.0 - smoothstep(height_fade_start, height_fade_end, max(0.0, v_world_pos.y)));

	// Gently sheer out face-on veil middle on the outer cage so combat readability remains crisp while grazed rims read thick & draped
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = mix(1.0, 1.0 - rim_fade * pow(ndv, 1.25), 1.0 - is_cocoon_wrap);

	float alpha = raw_a * reveal * bot_fade * top_fade * fres * opacity_scale;
	if (alpha < 0.035) {
		discard;
	}

	vec3 n1 = texture(cocoon_norm, uv_m).rgb * 2.0 - 1.0;
	vec3 n2 = texture(hessian_norm, uv_m * detail_scale).rgb * 2.0 - 1.0;
	vec3 n_mix = normalize(vec3(n1.xy * 1.15 + n2.xy * 0.45, max(0.15, n1.z)));
	NORMAL_MAP = n_mix * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.55;

	// Desaturate warm scan amber into eerie weathered bone-ivory funeral hemp & smoke-stained raw silk
	float tl = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(tl), tex.rgb, 0.38) * tint_col;
	// Subtle weathered dried-cinnabar / temple soot stain creeping upward from the bloodied stone floor hem
	if (is_cocoon_wrap < 0.5 && stain_height > 0.01) {
		float st = (1.0 - smoothstep(0.02, stain_height + tex.r * 0.34, max(0.0, v_world_pos.y))) * 0.62;
		col = mix(col, stain_col * (0.45 + tl * 0.95), st);
	} else if (is_cocoon_wrap > 0.5) {
		float pinch_ao = 0.62 + 0.38 * pow(abs(sin(v_uv_y * 18.8495)), 0.65);
		col *= pinch_ao;
	}

	float rough = texture(cocoon_rough, uv_m).r;
	// Cool-ivory dry-silk grazing silhouette catching subtle temple candlelight without turning orange
	float edge_glow = pow(1.0 - ndv, 2.4) * (0.16 + 0.22 * tl);
	ALBEDO = col + vec3(0.36, 0.34, 0.30) * edge_glow * top_fade;
	ALPHA = clamp(alpha, 0.0, 0.95);
	ROUGHNESS = rough;
	METALLIC = 0.02;
	SPECULAR = 0.36;
	BACKLIGHT = vec3(0.24, 0.21, 0.18) * (0.4 + 0.6 * (1.0 - a_main * 0.5));
}
