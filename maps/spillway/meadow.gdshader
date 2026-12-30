shader_type spatial;
// The valley: grass over earth, by world position. COLOR.r is bare gravel, COLOR.g is wet
// ground by water (only where COLOR.b is 0). Steep banks show earth and stone.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;

varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	vec2 turned = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p;
	vec4 broad = texture(grime_tex, p / 67.0);
	vec4 mid = texture(grime_tex, turned / 11.0);
	vec4 fine = texture(grime_tex, p / 1.9);
	vec3 orm = texture(orm_tex, p / 4.3).rgb;
	vec3 earth = mix(texture(albedo_tex, p / 4.3).rgb, texture(albedo_tex, turned / 6.1).rgb, 0.5);
	earth *= 0.85 + 0.4 * (mid.a - 0.5);

	// Grass: olive and straw in drifts, blades suggested by the finest layer.
	float straw = smoothstep(0.36, 0.68, broad.r + (mid.b - 0.5) * 0.35);
	vec3 lush = vec3(0.075, 0.098, 0.022);
	vec3 dry = vec3(0.205, 0.178, 0.062);
	vec3 grass = mix(lush, dry, straw * 0.85 + 0.08);
	grass *= 0.55 + 0.75 * fine.a + 0.35 * (texture(grime_tex, turned / 0.63).r - 0.5) + 0.3 * (mid.r - 0.5);
	grass *= 0.82 + 0.4 * broad.a;

	float slope = 1.0 - normalize(up).y;
	float bare = smoothstep(0.09, 0.2, slope + (mid.a - 0.5) * 0.09) * 0.85;
	bare = max(bare, smoothstep(0.66, 0.78, mid.r + (broad.b - 0.5) * 0.4) * 0.6);
	float gravel = smoothstep(0.3, 0.7, COLOR.r + (fine.a - 0.5) * 0.5 + (mid.a - 0.5) * 0.3);
	vec3 col = mix(grass, earth, clamp(bare, 0.0, 1.0));
	col = mix(col, vec3(0.30, 0.275, 0.235) * (0.45 + 0.8 * orm.r) * (0.75 + 0.5 * fine.r), gravel * 0.9);
	float wet = COLOR.g * (1.0 - COLOR.b);
	col *= mix(1.0, 0.45, clamp(wet * 1.4, 0.0, 1.0));

	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, p / 4.3).xyz;
	NORMAL_MAP_DEPTH = mix(0.55, 1.0, max(bare, gravel));
	ROUGHNESS = mix(0.95, 0.35, clamp(wet, 0.0, 1.0));
	SPECULAR = 0.25;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.2;
}
