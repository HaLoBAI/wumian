shader_type spatial;
render_mode unshaded;

uniform float reflected : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_obj;
varying vec3 v_nrm;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.23));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z
	);
}

void vertex() {
	v_obj = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	vec3 p = normalize(v_obj) * 3.2;
	float t = TIME * 2.9;
	float a = n3(p + vec3(t, -t * 0.72, t * 0.48));
	float b = n3(p * 2.25 + vec3(-t * 1.35, t * 1.08, a * 1.35));
	float heat = clamp(a * 0.54 + b * 0.66, 0.0, 1.0);
	float fres = pow(1.0 - max(0.0, dot(normalize(NORMAL), normalize(VIEW))), 2.1);

	vec3 fire_col = mix(vec3(0.22, 0.025, 0.01), vec3(1.9, 0.48, 0.04), smoothstep(0.26, 0.62, heat));
	fire_col = mix(fire_col, vec3(3.4, 2.75, 1.35), smoothstep(0.65, 0.94, heat));
	fire_col += vec3(2.2, 0.72, 0.12) * fres * 1.3;

	vec3 jade_col = mix(vec3(0.04, 0.24, 0.26), vec3(0.55, 2.25, 2.02), smoothstep(0.24, 0.64, heat));
	jade_col = mix(jade_col, vec3(2.8, 3.0, 2.1), smoothstep(0.65, 0.94, heat));
	jade_col += vec3(0.95, 2.6, 2.4) * fres * 1.35;

	ALBEDO = mix(fire_col, jade_col, reflected);
}
