shader_type spatial;
render_mode diffuse_lambert_wrap;
// Snow, laid on by world position so drifts, roofs and lumps all share one grain.
// 1 - COLOR.a is ground that has been driven on: greyer and harder.

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/// R hollows, G crumbs, B crystals that glint.
uniform sampler2D data_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color = vec3(0.905, 0.925, 0.955);
uniform vec3 hollow : source_color = vec3(0.66, 0.76, 0.90);
uniform float metres = 4.0;

varying vec3 world;
varying vec3 up_face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec3 n = abs(up_face);
	vec2 p = n.y > 0.5 ? world.xz : (n.x > n.z ? world.zy : world.xy);
	vec3 d = texture(data_tex, p / metres).rgb;
	vec3 wide = texture(data_tex, p.yx / (metres * 3.7)).rgb;
	vec4 broad = texture(grime_tex, world.xz / 37.0);
	float open = clamp(d.r * 0.6 + wide.r * 0.4, 0.0, 1.0);
	vec3 col = mix(hollow, lit, smoothstep(0.15, 0.85, open));
	col *= 0.97 + (broad.r - 0.5) * 0.14;
	float worn = 1.0 - COLOR.a;
	col = mix(col, col * vec3(0.80, 0.85, 0.92), worn * (0.6 + 0.6 * broad.a));
	ALBEDO = col;
	vec3 a = texture(normal_tex, p / metres).xyz;
	vec3 b = texture(normal_tex, p.yx / (metres * 3.7)).xyz;
	NORMAL_MAP = mix(a, b, 0.45);
	NORMAL_MAP_DEPTH = 0.9;
	// Crystals flash near the lens and fade out before they turn to noise.
	float glint = d.b * smoothstep(34.0, 8.0, -VERTEX.z);
	ROUGHNESS = mix(0.82, 0.25, glint);
	SPECULAR = mix(0.3, 1.0, glint);
	AO = mix(1.0, open, 0.5);
	AO_LIGHT_AFFECT = 0.15;
	BACKLIGHT = vec3(0.05, 0.07, 0.10);
}
