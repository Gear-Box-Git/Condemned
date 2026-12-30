shader_type spatial;
// Waste ground, textured by world position so any mesh can use it. Two scales and a slow
// blend keep the tiling out of sight; dry grass, gravel and damp ground come and go.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float metres = 5.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	vec2 turned = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p;
	float pick = smoothstep(0.42, 0.58, texture(grime_tex, p / 23.0).a);
	vec3 col = mix(texture(albedo_tex, p / metres).rgb, texture(albedo_tex, turned / (metres * 1.37)).rgb, pick);
	vec3 orm = mix(texture(orm_tex, p / metres).rgb, texture(orm_tex, turned / (metres * 1.37)).rgb, pick);
	vec4 broad = texture(grime_tex, p / 71.0);
	vec4 mid = texture(grime_tex, turned / 13.0);
	col *= 0.98 + (broad.r - 0.5) * 0.85 + (mid.a - 0.5) * 0.45;
	// Old hardstanding: grey, tighter ground under the dust.
	float hard = smoothstep(0.53, 0.60, broad.a + (mid.b - 0.5) * 0.10);
	col = mix(col, vec3(0.235, 0.222, 0.205) * (0.55 + 0.7 * orm.r) * (0.8 + mid.a * 0.4), hard * 0.72);
	// Thin dry grass.
	float green = smoothstep(0.55, 0.7, broad.r + (mid.b - 0.5) * 0.3) * (1.0 - hard);
	col = mix(col, vec3(0.205, 0.19, 0.095) * (0.5 + 0.9 * mid.b), green * 0.5);
	// Meshes may darken it: burnt or freshly dug ground.
	ALBEDO = col * COLOR.rgb;
	NORMAL_MAP = texture(normal_tex, p / metres).xyz;
	NORMAL_MAP_DEPTH = 1.0 - pick * 0.4;
	ROUGHNESS = 0.96;
	SPECULAR = 0.3;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
}
