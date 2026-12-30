shader_type spatial;
// The beach. COLOR.r is how wet it is, 1 - COLOR.g how churned up.

#include "sand.gdshaderinc"

varying vec3 world;

/// Turn down for sand that is dug up, not soaked.
uniform float soak = 1.0;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec3 orm;
	float pick;
	vec3 col = dry_sand(world.xz, orm, pick);
	float churned = 1.0 - COLOR.g;
	vec4 mid = texture(grime_tex, world.xz / 7.0);
	col = mix(col, col * vec3(0.70, 0.62, 0.54), churned * smoothstep(0.25, 0.7, mid.a + churned * 0.3));
	float damp = COLOR.r * soak;
	float wet = clamp(damp * 1.5 - 0.25 + (texture(grime_tex, world.xz / 31.0).a - 0.5) * 0.35, 0.0, 1.0);
	wet *= step(0.001, damp);
	col = mix(col, col * vec3(0.50, 0.44, 0.38), wet);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, world.xz / metres).xyz;
	NORMAL_MAP_DEPTH = (1.0 - pick * 0.35) * (1.0 - wet * 0.75);
	ROUGHNESS = mix(0.95, 0.28, wet * wet);
	SPECULAR = mix(0.25, 0.5, wet);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
}
