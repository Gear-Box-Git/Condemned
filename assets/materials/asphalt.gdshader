shader_type spatial;
// The road. UV.x is metres from the centre line, UV.y metres along it. `lap` must be the
// line's length so markings and wear meet at the join.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
/// R cracks, G tar and patches, B oil and rubber, A paint that is left.
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float lap = 375.0;
uniform float half_width = 5.6;
uniform float edge_line = 5.12;
uniform vec3 white_paint : source_color = vec3(0.80, 0.78, 0.73);
uniform vec3 yellow_paint : source_color = vec3(0.80, 0.60, 0.18);
uniform vec3 dust_colour : source_color = vec3(0.56, 0.49, 0.40);

float band(float x, float centre, float half_w, float soft) {
	return 1.0 - smoothstep(half_w - soft, half_w + soft, abs(x - centre));
}

float dashes(float v, float period, float on) {
	float n = max(round(lap / period), 1.0);
	float x = fract(v / lap * n) * (lap / n);
	float soft = max(fwidth(v), 0.02);
	return smoothstep(0.0, soft, x) * (1.0 - smoothstep(on, on + soft, x));
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float tiles = max(round(lap / 4.0), 1.0);
	vec2 uv = vec2(u / 4.0, v / lap * tiles);
	vec3 col = texture(albedo_tex, uv).rgb;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).xyz;

	// The wear strip is mirrored every other length, so repeats are 90 m apart.
	float runs = max(round(lap / 89.6), 1.0) * 2.0;
	float at = v / lap * runs;
	float flip = mod(floor(at), 2.0) * 2.0 - 1.0;
	vec4 wear = textureGrad(detail_tex, vec2(u * flip / 11.2 + 0.5, at),
			vec2(dFdx(u) / 11.2, dFdx(v) / 44.8), vec2(dFdy(u) / 11.2, dFdy(v) / 44.8));

	float broad_n = max(round(lap / 31.0), 1.0);
	vec4 broad = texture(grime_tex, vec2(u / 31.0, v / lap * broad_n));
	vec4 mid = texture(grime_tex, vec2(u / 9.0, v / lap * max(round(lap / 9.4), 1.0)));

	// Sun-bleached surface, polished wheel tracks.
	float track = band(abs(u), 1.55, 0.35, 0.45) + band(abs(u), 4.1, 0.35, 0.45);
	col *= vec3(1.10, 1.13, 1.18) * (1.0 + (broad.r - 0.5) * 0.6 + (mid.a - 0.5) * 0.35);
	col *= 1.0 - track * 0.13;
	float rough = orm.g - track * 0.06;
	float depth = 1.0 - track * 0.3;

	// Repairs: smoother and darker, with a sealed black edge.
	float tar = smoothstep(0.7, 0.95, wear.g);
	float patchy = smoothstep(0.25, 0.5, wear.g);
	col = mix(col, col * vec3(0.66, 0.66, 0.69), patchy * 0.85);
	col = mix(col, vec3(0.022, 0.021, 0.022), tar * 0.8);
	rough = mix(rough, 0.55, tar * 0.8);
	depth *= 1.0 - patchy * 0.35;

	// Markings, worn through where the stones stand proud.
	float soft = max(fwidth(u), 0.012);
	float edge = band(abs(u), edge_line, 0.09, soft) * dashes(v, 2.4, 1.5);
	float centre = band(u, 0.0, 0.08, soft) * dashes(v + 2.0, 8.0, 3.1);
	float left = wear.a * (1.0 - tar) * (1.0 - patchy * 0.75) * smoothstep(0.2, 0.75, orm.r + 0.25);
	left = clamp(left * 1.25, 0.0, 1.0) * (0.78 + 0.22 * mid.b);
	col = mix(col, white_paint * (0.75 + 0.3 * orm.r), clamp(edge * left, 0.0, 1.0));
	col = mix(col, yellow_paint * (0.75 + 0.3 * orm.r), clamp(centre * left, 0.0, 1.0));
	rough = mix(rough, 0.62, (edge + centre) * left);

	col = mix(col, col * vec3(0.33, 0.32, 0.33), clamp(wear.b, 0.0, 1.0) * 0.72);
	rough -= wear.b * 0.16;

	float crack = smoothstep(0.08, 0.4, wear.r);
	col = mix(col, vec3(0.02, 0.018, 0.016), crack * 0.88);
	// Broken edges catch pale dust.
	col = mix(col, dust_colour * 0.6, smoothstep(0.03, 0.12, wear.r) * (1.0 - crack) * 0.35);

	// Dust gathers in the gutters and drifts in patches.
	float gutter = smoothstep(half_width - 0.75, half_width + 0.1, abs(u) + (mid.a - 0.5) * 0.9);
	float drift = smoothstep(0.55, 0.75, broad.a + (mid.b - 0.5) * 0.25) * 0.16;
	float dust = clamp(gutter * 0.8 + drift, 0.0, 1.0) * (0.55 + 0.6 * mid.b);
	col = mix(col, dust_colour * (0.6 + 0.5 * orm.r), clamp(dust, 0.0, 0.85));
	rough = mix(rough, 0.97, clamp(dust, 0.0, 1.0));

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = depth;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	SPECULAR = 0.4;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
}
