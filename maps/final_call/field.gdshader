shader_type spatial;
// Airfield grass that nobody has cut: straw and olive over dry earth, textured by place.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	vec2 turned = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p;
	vec3 earth = texture(albedo_tex, p / 5.0).rgb;
	vec3 orm = texture(orm_tex, p / 5.0).rgb;
	vec4 broad = texture(grime_tex, p / 67.0);
	vec4 mid = texture(grime_tex, turned / 13.0);
	vec4 fine = texture(grime_tex, p / 3.7);
	vec4 blades = texture(grime_tex, turned * vec2(0.71, 0.33));
	// Fine grain fades with distance, so it never shows as a pattern.
	float near = 1.0 - smoothstep(0.05, 0.35, fwidth(p.x) + fwidth(p.y));
	float tuft = mix(0.85, 0.45 + 0.8 * mix(fine.a, blades.b, 0.5), 0.35 + 0.65 * near);
	vec3 grass = mix(vec3(0.150, 0.150, 0.062), vec3(0.300, 0.255, 0.120), smoothstep(0.35, 0.65, mid.a + (broad.g - 0.5) * 0.6));
	grass *= tuft * (0.9 + 0.5 * (broad.r - 0.5));
	float bare = smoothstep(0.56, 0.70, broad.a * 0.5 + mid.b * 0.5 + (fine.r - 0.5) * 0.18);
	ALBEDO = mix(grass, earth * vec3(0.80, 0.76, 0.66), bare * 0.7) * COLOR.rgb;
	NORMAL_MAP = texture(normal_tex, p / 5.0).xyz;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
	AO = mix(tuft, orm.r, bare);
	AO_LIGHT_AFFECT = 0.4;
}
