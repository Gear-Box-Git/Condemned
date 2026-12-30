shader_type spatial;
render_mode cull_disabled;
// Home-sprayed car paint: colour over primer over steel. It chips from the edges in, more
// where the car has been hit, and rusts where it has been bare for a while.

#include "car_dents.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.8, 0.02, 0.01);
// A second colour sprayed over the first: 0 none, 1 primer patches, 2 two-tone, 3 stripes,
// 4 hazard bars, 5 checks. See Looks. Most of the car always stays in `paint`.
uniform int pattern = 0;
uniform vec3 trim : source_color = vec3(1.0);
uniform float base_wear = 0.36;
uniform sampler2D grunge : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Soft step as wide as a pixel, so edges stay clean at a distance.
float over(float edge, float x) {
	float w = fwidth(x) + 0.004;
	return smoothstep(edge - w, edge + w, x);
}

float trim_at(vec3 p, float grain) {
	float along = p.z / half_size.y;
	if (pattern == 1) {
		float near = distance(p.xz, vec2(0.45, -0.62 * half_size.y)) / 0.52;
		near = min(near, distance(p.xz, vec2(-0.55, 0.72 * half_size.y)) / 0.46);
		near = min(near, distance(p.zy, vec2(0.1, 0.65)) / 0.40);
		return 1.0 - smoothstep(0.75, 1.0, near + (grain - 0.5) * 0.35);
	}
	if (pattern == 2) {
		return max(1.0 - over(0.70, p.y), over(1.22, p.y));
	}
	if (pattern == 3) {
		return 1.0 - over(0.10, abs(abs(p.x) - 0.17));
	}
	if (pattern == 4) {
		float bars = abs(fract((abs(p.x) + p.z - p.y) * 1.9) - 0.5) * 2.0;
		return over(0.5, bars) * over(0.62, abs(along));
	}
	if (pattern == 5) {
		float board = sin(p.x * 20.94) * sin((p.z - p.y) * 20.94);
		return over(0.0, board) * (1.0 - over(0.45, abs(p.x)));
	}
	return 0.0;
}

void vertex() {
	car_pos = VERTEX + part_at.xyz;
	hurt = crush(VERTEX, NORMAL, car_pos);
	zone_wear = wear_here(car_pos);
}

void fragment() {
	vec3 g = texture(grunge, UV * 0.55 + part_at.xz * 0.37).rgb;
	vec3 g2 = texture(grunge, UV.yx * 1.9 + part_at.zy * 0.71).rgb;
	float edge = COLOR.r;
	float shade = COLOR.g;

	float wear = clamp(base_wear + COLOR.b + zone_wear * 0.62 + total_wear * 0.16, 0.0, 1.0);
	float flake = g.r * 0.72 + g2.r * 0.28 + edge * edge * (0.10 + 0.25 * wear) + hurt * 0.30;
	float line = mix(1.02, 0.56, wear);
	float primer = smoothstep(line, line + 0.012, flake);
	float bare = smoothstep(line + 0.045, line + 0.06, flake);
	float scratch = smoothstep(0.35, 0.8, g2.g) * smoothstep(0.12, 0.7, wear + hurt);
	bare = max(bare, scratch * hurt * smoothstep(0.3, 0.7, g.r));

	// Paint: sun-faded in patches, never one flat colour.
	vec3 deep = pow(paint, vec3(1.12)); // bright film-like tone mapping washes colour out; start richer
	deep *= mix(1.0, 0.62, clamp(paint.r - paint.g * 1.6, 0.0, 1.0)); // red goes pink first
	deep *= mix(vec3(1.0), vec3(0.93, 0.86, 0.5), clamp(min(paint.r, paint.g) * 1.8, 0.0, 1.0)); // then yellow, cream
	if (pattern > 0) {
		deep = mix(deep, trim, trim_at(car_pos, g.r));
	}
	vec3 col = deep * mix(0.58, 0.82, g.b);
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) + 0.03, 0.10 * smoothstep(0.55, 1.0, g2.b));
	col = mix(col, col * 1.3 + 0.03, scratch * 0.6);
	float rough = mix(0.34, 0.52, g.b) + scratch * 0.15;
	float metal = 0.0;

	vec3 under = mix(vec3(0.33, 0.30, 0.27), vec3(0.24, 0.11, 0.075), step(0.5, g.b));
	col = mix(col, under, primer);
	rough = mix(rough, 0.75, primer);
	metal = mix(metal, 0.0, primer);
	float rust = smoothstep(0.45, 0.62, g2.b * 0.6 + g.b * 0.5 - hurt * 0.35);
	vec3 steel = mix(vec3(0.27, 0.265, 0.26) * mix(0.7, 1.15, g2.b), vec3(0.24, 0.075, 0.025) * (0.6 + g2.r * 0.9), rust);
	col = mix(col, steel, bare);
	rough = mix(rough, mix(0.46, 0.9, rust), bare);
	metal = mix(metal, 0.75 * (1.0 - rust), bare);

	// Road dirt: thick at the sills, a film elsewhere, dust in the hollows.
	float low = smoothstep(0.62, 0.22, car_pos.y + (g.b - 0.5) * 0.35);
	float film = 0.10 * g2.b + 0.22 * (1.0 - shade) + 0.7 * low;
	film *= 0.55 + 0.45 * g.r;
	col = mix(col, vec3(0.20, 0.145, 0.095), clamp(film, 0.0, 0.85));
	rough = mix(rough, 0.92, clamp(film * 1.2, 0.0, 1.0));
	metal *= 1.0 - clamp(film, 0.0, 1.0);

	// Fire: soot black with ash and scorched rust.
	float soot = clamp(burnt * (1.15 + g.b * 0.5) + smoothstep(0.62, 1.0, zones.x) * smoothstep(-0.35, -0.9, car_pos.z / half_size.y) * g.b * 0.7, 0.0, 0.97);
	vec3 char_col = mix(vec3(0.012), vec3(0.11, 0.05, 0.03), smoothstep(0.70, 0.90, g.r));
	char_col = mix(char_col, vec3(0.17, 0.16, 0.15), smoothstep(0.86, 0.95, g2.r) * 0.7);
	col = mix(col, char_col, soot);
	rough = mix(rough, 0.95, soot);
	metal *= 1.0 - soot;

	ALBEDO = col * mix(0.55, 1.0, shade);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
	CLEARCOAT = (1.0 - primer) * (1.0 - clamp(film * 2.0, 0.0, 1.0)) * (1.0 - soot) * 0.35;
	CLEARCOAT_ROUGHNESS = 0.12;
	NORMAL_MAP = texture(sheet_normal, UV * 2.3).rgb;
	NORMAL_MAP_DEPTH = 0.10 + hurt * 0.9 + bare * 0.3 + soot * 0.4;
	if (!FRONT_FACING) {
		ALBEDO *= 0.25;
		CLEARCOAT = 0.0;
		ROUGHNESS = 0.9;
	}
}
