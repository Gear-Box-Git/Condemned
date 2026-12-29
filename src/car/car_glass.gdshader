shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// Tinted, dusty glass. It crazes near a blow and falls out when the car burns.

#include "car_dents.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.012, 0.016, 0.02);
uniform sampler2D grunge : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

vec2 cell_point(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5);
}

// Distance to the nearest line between cells, and that cell's own number.
vec2 crack(vec2 p) {
	vec2 i = floor(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 q = cell_point(c);
			float d = distance(p, c + q);
			if (d < a) {
				b = a;
				a = d;
				id = q.x;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return vec2(b - a, id);
}

void vertex() {
	car_pos = VERTEX + part_at.xyz;
	hurt = crush(VERTEX, NORMAL, car_pos);
	zone_wear = wear_here(car_pos);
}

void fragment() {
	vec3 g = texture(grunge, UV * 0.9).rgb;
	float broken = clamp(hurt * 1.3 + smoothstep(0.35, 0.9, zone_wear) * 0.8 + total_wear * 0.2, 0.0, 1.0);
	vec2 c = crack(UV * 13.0 + g.b * 0.7);
	vec2 big = crack(UV * 4.0 + g.b * 0.4);
	float lines = max(smoothstep(0.05, 0.0, c.x) * smoothstep(0.45, 0.8, broken), smoothstep(0.02, 0.0, big.x) * smoothstep(0.15, 0.4, broken));
	if (burnt > 0.5 && big.y < 0.8) {
		discard;
	}
	float dust = 0.03 + smoothstep(0.7, 1.0, g.b) * 0.05 + (1.0 - COLOR.g) * 0.18 + smoothstep(0.4, 0.9, g.g) * 0.05;
	ALBEDO = mix(mix(tint, vec3(0.28, 0.23, 0.17), dust), vec3(0.62, 0.68, 0.68), lines * 0.8);
	ROUGHNESS = mix(0.06, 0.5, clamp(dust * 2.0 + lines, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = clamp(0.80 + dust * 0.4 + lines * 0.2 - broken * 0.08, 0.0, 1.0);
	AO = COLOR.g;
}
