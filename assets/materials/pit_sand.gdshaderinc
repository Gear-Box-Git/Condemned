// The quarry floor, by world position, shared by the ground and the edges of the haul road
// so that no join shows between them.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metres = 5.0;

struct Sand {
	vec3 col;
	vec3 nrm;
	vec3 orm;
};

Sand sand_at(vec2 p) {
	Sand o;
	vec2 turned = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p;
	float pick = smoothstep(0.42, 0.58, texture(grime_tex, p / 23.0).a);
	o.col = mix(texture(albedo_tex, p / metres).rgb, texture(albedo_tex, turned / (metres * 1.43)).rgb, pick);
	o.orm = mix(texture(orm_tex, p / metres).rgb, texture(orm_tex, turned / (metres * 1.43)).rgb, pick);
	o.nrm = mix(texture(normal_tex, p / metres).xyz, texture(normal_tex, p / (metres * 0.37)).xyz, 0.35);
	vec4 broad = texture(grime_tex, p / 83.0);
	vec4 mid = texture(grime_tex, turned / 17.0);
	o.col *= tint * (0.95 + (broad.r - 0.5) * 0.55 + (mid.a - 0.5) * 0.3);
	// Paler where wind has laid dust, darker where the crust is still damp.
	o.col = mix(o.col, o.col * vec3(0.80, 0.76, 0.72), smoothstep(0.52, 0.68, broad.a) * 0.6);
	o.col = mix(o.col, vec3(0.60, 0.45, 0.30) * (0.7 + 0.3 * o.orm.r), smoothstep(0.55, 0.75, mid.g) * 0.25);
	return o;
}
