shader_type spatial;
// Quarry floor and bench tops. COLOR.r is 1 on bare sand and falls to 0 on loose rock at
// the foot of a face; COLOR.g darkens.

#include "res://assets/materials/pit_sand.gdshaderinc"

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world;
varying float up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	Sand sand = sand_at(p);
	vec3 rock = texture(rock_tex, p / 2.3 + world.y * 0.21).rgb * vec3(0.92, 0.86, 0.80);
	float lumps = texture(grime_tex, p / 3.1).b;
	float bare = clamp((1.0 - COLOR.r) * 1.1 + smoothstep(0.86, 0.7, up), 0.0, 1.0);
	bare = smoothstep(0.35, 0.65, bare * 0.75 + (lumps - 0.5) * 0.9 * step(0.02, bare) + bare * 0.25);
	ALBEDO = mix(sand.col, rock, bare) * COLOR.g;
	NORMAL_MAP = mix(sand.nrm, texture(rock_normal_tex, p / 2.3 + world.y * 0.21).xyz, bare);
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = 0.96;
	SPECULAR = 0.25;
	AO = sand.orm.r;
	AO_LIGHT_AFFECT = 0.35;
}
