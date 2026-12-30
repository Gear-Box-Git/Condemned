shader_type spatial;
// Haul road: rolled stone with tyre tracks worn into it, fading into the sand at the edges.
// UV.x is metres from the centre line, UV.y metres along it; `lap` is the line's length.

#include "res://assets/materials/pit_sand.gdshaderinc"

uniform sampler2D haul_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D haul_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D haul_orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haul_tint : source_color = vec3(1.0);
uniform float lap = 393.0;
uniform float half_width = 6.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float track(float u, float centre, float width) {
	return 1.0 - smoothstep(width * 0.55, width, abs(u - centre));
}

void fragment() {
	vec2 p = world.xz;
	float u = UV.x;
	float k = UV.y / lap;
	Sand sand = sand_at(p);
	vec4 mid = texture(grime_tex, p / 9.0);
	vec4 broad = texture(grime_tex, p / 37.0);
	vec4 fine = texture(grime_tex, p / 2.3);

	vec3 col = mix(texture(haul_tex, p / 4.0).rgb, texture(haul_tex, p.yx / 5.7).rgb, smoothstep(0.4, 0.6, mid.a));
	vec3 orm = texture(haul_orm_tex, p / 4.0).rgb;
	vec3 nrm = texture(haul_normal_tex, p / 4.0).xyz;
	col *= haul_tint * (1.0 + (broad.r - 0.5) * 0.5 + (mid.b - 0.5) * 0.22);

	// Four worn lines that wander a little and never quite repeat.
	float sway = sin(k * TAU * 7.0) * 0.30 + sin(k * TAU * 17.0 + 1.0) * 0.16;
	float worn = 0.0;
	worn += track(u, -3.55 + sway, 0.75) * 0.8;
	worn += track(u, -1.35 + sway * 0.7, 0.70);
	worn += track(u, 1.30 - sway * 0.6, 0.72);
	worn += track(u, 3.45 - sway, 0.75) * 0.75;
	worn *= 0.55 + 0.75 * broad.a;
	worn = clamp(worn * (0.8 + 0.5 * (fine.a - 0.5)), 0.0, 1.0);
	// Tread marks across the lines.
	float lug = smoothstep(0.25, 0.75, sin(UV.y / 0.21 + abs(fract(u * 1.4) - 0.5) * 7.0) * 0.5 + 0.5);
	float print = worn * smoothstep(0.45, 0.7, mid.r) * (1.0 - smoothstep(20.0, 45.0, -VERTEX.z));
	col = mix(col, col * vec3(0.70, 0.67, 0.65), worn * 0.8);
	col *= 1.0 - lug * print * 0.22;

	// Loose sand between the lines and over the edges.
	float ragged = (mid.a - 0.5) * 2.2 + (fine.b - 0.5) * 0.9;
	float drift = smoothstep(0.56, 0.72, broad.g + (mid.b - 0.5) * 0.3) * (1.0 - worn * 0.8) * 0.55;
	float edge = smoothstep(half_width - 1.1, half_width + 0.5, abs(u) + ragged * smoothstep(7.3, 6.2, abs(u)));
	float over = clamp(max(edge, drift), 0.0, 1.0);
	over = max(over, smoothstep(6.7, 7.2, abs(u)));

	ALBEDO = mix(col, sand.col, over);
	NORMAL_MAP = mix(nrm, sand.nrm, over);
	NORMAL_MAP_DEPTH = mix(0.9 - worn * 0.3, 1.1, over);
	ROUGHNESS = mix(orm.g - worn * 0.08, 0.96, over);
	SPECULAR = 0.3;
	AO = mix(orm.r, sand.orm.r, over);
	AO_LIGHT_AFFECT = 0.35;
}
