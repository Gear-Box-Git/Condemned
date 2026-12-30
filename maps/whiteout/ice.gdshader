shader_type spatial;
// Pond ice. COLOR.r is 0 at the edge of a sheet and 1 a metre inside, COLOR.g is 1 on top
// and 0 on the broken side. `cracked` (0 to 2) opens the lines the sheets will part along.

uniform sampler2D ice_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float cracked = 0.0;
/// Swept sheets are dark and clear; 1 is half buried in snow.
uniform float snowy = 0.25;

void fragment() {
	vec2 p = UV;
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec2 slip = eye.xz / max(eye.y, 0.25);
	vec3 top = texture(ice_tex, p / 8.0).rgb;
	vec3 deep = texture(ice_tex, (p - slip * 0.35).yx / 11.0 + 0.3).rgb;
	vec4 broad = texture(grime_tex, p / 17.0);
	vec3 col = mix(vec3(0.09, 0.19, 0.25), vec3(0.24, 0.40, 0.48), clamp(broad.r * 1.1 + deep.g * 0.6, 0.0, 1.0));
	col += vec3(0.30, 0.41, 0.46) * (deep.r * 0.35 + deep.b * 0.2);
	col = mix(col, vec3(0.66, 0.80, 0.88), clamp(top.r * 0.85 + top.b * 0.45, 0.0, 1.0));
	float frost = clamp(top.g * 0.55 + smoothstep(0.56 - snowy * 0.5, 0.78, broad.a) * 0.9, 0.0, 1.0);
	col = mix(col, vec3(0.80, 0.86, 0.92), frost * 0.85);
	float edge = COLOR.r + (texture(grime_tex, p * 0.6).b - 0.5) * 0.10;
	float open = cracked * 0.045;
	float bruise = (1.0 - smoothstep(0.0, 0.16 + 0.16 * cracked, edge)) * min(cracked, 1.0);
	col = mix(col, vec3(0.86, 0.93, 0.97), bruise * 0.75);
	col = mix(col, vec3(0.004, 0.02, 0.03), 1.0 - smoothstep(open * 0.6, open + 0.001, edge));
	// The broken side: pale, bubbled, green in the depth.
	vec3 side = mix(vec3(0.20, 0.50, 0.56), vec3(0.72, 0.88, 0.92), texture(ice_tex, UV * 0.4).g * 0.8 + 0.25);
	ALBEDO = mix(side, col, COLOR.g);
	NORMAL_MAP = texture(normal_tex, p / 5.0).xyz;
	NORMAL_MAP_DEPTH = mix(0.05, 0.6, max(frost, bruise));
	ROUGHNESS = mix(0.09, 0.72, max(frost, bruise * 0.8));
	SPECULAR = 0.6;
}
