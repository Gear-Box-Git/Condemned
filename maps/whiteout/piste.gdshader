shader_type spatial;
render_mode diffuse_lambert_wrap;
// The road: snow packed by tyres until it is half ice. UV.x is metres from the centre line,
// UV.y metres along it.

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D data_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 packed_snow : source_color = vec3(0.72, 0.79, 0.88);
uniform vec3 polished : source_color = vec3(0.43, 0.53, 0.66);
uniform vec3 loose : source_color = vec3(0.90, 0.92, 0.955);

float band(float x, float centre, float half_w, float soft) {
	return 1.0 - smoothstep(half_w - soft, half_w + soft, abs(x - centre));
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	vec4 slow = texture(grime_tex, vec2(u / 19.0, v / 47.0));
	// Long streaks where wheels have dragged; two scales so they never line up.
	float streak = texture(grime_tex, vec2(u * 0.55, v * 0.021)).a;
	float fine = texture(grime_tex, vec2(u * 1.7 + 0.37, v * 0.05)).b;
	float wander = (slow.r - 0.5) * 1.6;
	float ruts = band(u + wander, -1.75, 0.55, 0.5) + band(u + wander, 1.75, 0.55, 0.5);
	ruts += 0.6 * (band(u - wander, -3.9, 0.4, 0.45) + band(u - wander, 3.9, 0.4, 0.45));
	float ice = clamp(ruts * (0.55 + 0.9 * streak) + smoothstep(0.55, 0.8, slow.a) * 0.4, 0.0, 1.0);
	ice = clamp(ice + (fine - 0.5) * 0.45, 0.0, 1.0);
	vec3 d = texture(data_tex, vec2(u, v) / 4.0).rgb;
	vec3 col = mix(packed_snow, polished, ice * 0.85);
	col *= 0.80 + 0.28 * d.r;
	// Snow thrown out of the ruts lies in ridges and against the banks.
	float ridge = band(u + wander, 0.0, 0.35, 0.4) * smoothstep(0.35, 0.6, fine);
	float verge = smoothstep(4.5, 5.6, abs(u) + (slow.b - 0.5) * 1.4 + d.g * 0.4);
	float white = clamp(max(verge, ridge * 0.55) + d.g * 0.35 * (1.0 - ice), 0.0, 1.0);
	col = mix(col, loose * (0.86 + 0.14 * d.r), white);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, vec2(u, v) / 4.0).xyz;
	NORMAL_MAP_DEPTH = mix(0.75, 0.22, ice * (1.0 - white));
	ROUGHNESS = mix(mix(0.7, 0.34, ice), 0.85, white);
	SPECULAR = 0.45;
	AO = mix(1.0, d.r, 0.4);
	AO_LIGHT_AFFECT = 0.2;
}
