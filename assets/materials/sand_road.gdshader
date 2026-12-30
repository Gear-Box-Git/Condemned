shader_type spatial;
// Hard-driven sand. UV.x is metres from the centre line, UV.y metres along it; past the
// half width it turns back into the beach.

#include "sand.gdshaderinc"

uniform float lap = 510.0;
uniform float half_width = 5.6;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float rut(float u, float centre, float w) {
	float x = (u - centre) / w;
	return exp(-x * x);
}

void fragment() {
	vec3 orm;
	float pick;
	vec3 beach = dry_sand(world.xz, orm, pick);
	float turns = max(round(lap / 46.0), 1.0);
	vec4 wander = texture(grime_tex, vec2(0.37, UV.y / lap * turns));
	vec4 along = texture(grime_tex, vec2(UV.x / 5.0, UV.y / lap * max(round(lap / 38.0), 1.0)));
	vec4 mid = texture(grime_tex, world.xz / 9.0);
	vec4 fine = texture(grime_tex, world.xz / 2.3);
	float u = UV.x + (wander.r - 0.5) * 2.4;

	// Packed ground is browner, tighter and shows where the wheels go.
	vec3 packed = texture(albedo_tex, world.xz / 2.7).rgb * vec3(0.66, 0.575, 0.485);
	packed *= 0.98 + (along.a - 0.5) * 0.50 + (mid.r - 0.5) * 0.22 + (fine.a - 0.5) * 0.16;
	float ruts = rut(u, -3.1, 0.42) + rut(u, -1.5, 0.42) + rut(u, 1.2, 0.42) + rut(u, 2.8, 0.42);
	ruts = clamp(ruts, 0.0, 1.0) * (0.55 + 0.6 * along.r);
	packed *= 1.0 - ruts * 0.27;
	// Loose sand thrown up between and beside the ruts.
	float loose = smoothstep(0.55, 0.78, mid.a + (fine.b - 0.5) * 0.3) * (1.0 - ruts);
	packed = mix(packed, beach * 0.86, loose * 0.45);

	float edge = smoothstep(half_width - 0.9, half_width + 0.75, abs(UV.x) + (mid.a - 0.5) * 1.5 + (fine.r - 0.5) * 0.5);
	ALBEDO = mix(packed, beach, edge);
	NORMAL_MAP = texture(normal_tex, world.xz / metres).xyz;
	NORMAL_MAP_DEPTH = mix(0.55 + ruts * 0.3, 1.0 - pick * 0.35, edge);
	ROUGHNESS = mix(0.88, 0.95, edge);
	SPECULAR = 0.25;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
}
