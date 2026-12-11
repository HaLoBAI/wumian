shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.40;
uniform float clamp_limit : hint_range(0.02, 0.25) = 0.12;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 n = texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	// Restrained unsharp / RCAS-style local contrast boost clamped tightly to avoid halo ringing
	vec3 avg = (n + s + e + w) * 0.25;
	vec3 hi = clamp((c - avg) * strength * 2.2, vec3(-clamp_limit), vec3(clamp_limit));
	vec3 mn = min(c, min(min(n, s), min(e, w)));
	vec3 mx = max(c, max(max(n, s), max(e, w)));
	COLOR = vec4(clamp(c + hi, mn * 0.92, mx * 1.08), 1.0);
}
