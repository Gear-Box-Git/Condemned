shader_type spatial;
// Something added to the road: blown-open asphalt, or cement. UV is in metres. COLOR.rgb is the
// look of the finished thing; `wet` darkens and glosses it, `plain` evens out the texture.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float metres = 1.6;
uniform float plain : hint_range(0.0, 1.0) = 0.0;
uniform float bumps = 1.4;
uniform float wet : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base = texture(albedo_tex, UV / metres).rgb;
	base = mix(base, vec3(0.36, 0.355, 0.34), plain);
	vec4 broad = texture(grime_tex, UV * 0.17);
	vec4 fine = texture(grime_tex, UV * 0.6);
	base *= COLOR.rgb * (0.72 + 0.5 * broad.r) * (0.86 + 0.28 * fine.b);
	// Water stands in the hollows and sand shows on the lumps.
	float pool = wet * smoothstep(0.35, 0.65, broad.a * 0.5 + fine.r * 0.5);
	ALBEDO = mix(base, base * vec3(0.27, 0.285, 0.3), wet * (0.72 + 0.28 * pool));
	NORMAL_MAP = texture(normal_tex, UV / metres).xyz;
	NORMAL_MAP_DEPTH = mix(bumps, bumps * 0.35, pool);
	ROUGHNESS = mix(0.93, mix(0.42, 0.12, pool), wet);
	SPECULAR = mix(0.35, 0.6, wet);
}
