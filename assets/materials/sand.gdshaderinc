// Dry sand by world position, shared by the beach and the road across it so they meet
// without a seam.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float metres = 4.0;

/// `pick` returns the blend of the two scales, to calm the normal map by.
vec3 dry_sand(vec2 p, out vec3 orm, out float pick) {
	vec2 turned = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	pick = smoothstep(0.40, 0.60, texture(grime_tex, p / 29.0).a);
	vec3 col = mix(texture(albedo_tex, p / metres).rgb, texture(albedo_tex, turned / (metres * 1.43)).rgb, pick);
	orm = mix(texture(orm_tex, p / metres).rgb, texture(orm_tex, turned / (metres * 1.43)).rgb, pick);
	vec4 broad = texture(grime_tex, p / 83.0);
	vec4 mid = texture(grime_tex, turned / 17.0);
	col *= 0.97 + (broad.r - 0.5) * 0.42 + (mid.a - 0.5) * 0.20;
	// Rust washed out of the scrap stains it here and there.
	float stain = smoothstep(0.60, 0.78, broad.g * 0.6 + mid.r * 0.4);
	return mix(col, col * vec3(0.92, 0.70, 0.52), stain * 0.35);
}
