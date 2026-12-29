shader_type spatial;
render_mode cull_disabled;
// Everything on a car that is not painted bodywork: steel, rubber, timber, cloth, lamps.

#include "car_dents.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.1);
uniform vec3 worn_tint : source_color = vec3(0.3);
uniform float roughness = 0.6;
uniform float metallic = 0.0;
// How much rust, dirt and edge rubbing this material shows.
uniform float rust = 0.0;
uniform float dirt = 0.5;
uniform float rub = 0.5;
uniform float bump = 0.3;
uniform float timber = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float ribs = 0.0;
uniform sampler2D grunge : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	car_pos = VERTEX + part_at.xyz;
	hurt = crush(VERTEX, NORMAL, car_pos);
	zone_wear = wear_here(car_pos);
}

void fragment() {
	vec3 g = texture(grunge, UV * 0.8 + part_at.xz * 0.31).rgb;
	vec3 g2 = texture(grunge, UV.yx * 2.7 + part_at.zy * 0.53).rgb;
	float shade = COLOR.g;
	vec3 col = tint * mix(0.78, 1.15, g.b);
	float rough = roughness * mix(0.85, 1.2, g2.b);
	float metal = metallic;
	if (timber > 0.0) {
		col = texture(timber_map, UV * vec2(3.0, 0.9)).rgb * tint;
	}

	float rusty = smoothstep(1.0 - rust, 1.08 - rust * 0.75, g.r * 0.65 + g2.b * 0.35 + 0.12 * (1.0 - shade));
	vec3 oxide = mix(vec3(0.10, 0.032, 0.014), vec3(0.34, 0.125, 0.04), g2.r * g.b * 1.3);
	col = mix(col, oxide, rusty);
	rough = mix(rough, 0.93, rusty);
	metal *= 1.0 - rusty * 0.9;

	float shine = smoothstep(0.55, 0.85, COLOR.r * 0.75 + g2.r * 0.45) * rub;
	shine = max(shine, smoothstep(0.4, 0.8, g2.g) * rub * (0.35 + hurt));
	col = mix(col, worn_tint, shine);
	rough = mix(rough, min(rough, 0.45), shine);

	float low = smoothstep(0.75, 0.2, car_pos.y + (g.b - 0.5) * 0.4);
	float film = clamp((0.16 * g2.b + 0.25 * (1.0 - shade) + 0.6 * low) * dirt, 0.0, 0.85);
	col = mix(col, vec3(0.20, 0.145, 0.095), film);
	rough = mix(rough, 0.95, film);
	metal *= 1.0 - film;

	float soot = clamp(burnt * (1.1 + g.b * 0.4), 0.0, 0.96);
	col = mix(col, mix(vec3(0.012), vec3(0.12, 0.05, 0.028), smoothstep(0.68, 0.9, g.r) * smoothstep(0.02, 0.2, rust)), soot);
	rough = mix(rough, 0.95, soot);
	metal *= 1.0 - soot * 0.8;

	ALBEDO = col * mix(0.5, 1.0, shade);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metal;
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = texture(sheet_normal, UV * 3.1).rgb;
	NORMAL_MAP_DEPTH = bump + hurt * 0.6;
	float lens = ribs > 0.0 ? 0.65 + 0.35 * sin(UV.x * 420.0) * sin(UV.y * 420.0) : 1.0;
	EMISSION = glow * glow_energy * lens * (1.0 - burnt) * (1.0 - smoothstep(0.5, 0.9, hurt));
}
