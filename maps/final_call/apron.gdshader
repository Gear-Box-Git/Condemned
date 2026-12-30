shader_type spatial;
// Parking apron: poured slabs with tarred joints, oil, and weeds where the tar has gone.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float slab = 7.5;
uniform vec3 tint : source_color = vec3(0.98, 0.95, 0.90);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	vec2 cell = floor(p / slab);
	vec2 in_slab = (fract(p / slab) - 0.5) * slab;
	float pick = fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.6);
	vec2 uv = p / 3.0 + pick * 7.0;
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec4 fine = texture(grime_tex, p / 3.1);
	vec4 mid = texture(grime_tex, p / 11.0);
	vec4 broad = texture(grime_tex, p / 47.0);
	col *= 0.86 + 0.22 * pick + (broad.r - 0.5) * 0.45 + (mid.a - 0.5) * 0.3;
	// Oil and rubber in old standing places.
	float oil = smoothstep(0.60, 0.74, broad.a * 0.6 + mid.g * 0.4 + (fine.b - 0.5) * 0.1);
	col = mix(col, col * vec3(0.36, 0.34, 0.33), oil * 0.75);
	// Joints: dark tar, with soil and weeds in some of them.
	float to_joint = slab * 0.5 - max(abs(in_slab.x), abs(in_slab.y));
	float soft = max(fwidth(p.x) + fwidth(p.y), 0.01);
	float wide = 0.02 + 0.05 * fine.a;
	float joint = 1.0 - smoothstep(wide, wide + soft, to_joint);
	col = mix(col, vec3(0.035, 0.030, 0.026), joint * 0.85 * wide / (wide + soft * 0.6));
	float weeds = (1.0 - smoothstep(0.02, 0.16, to_joint + fine.g * 0.12)) * smoothstep(0.62, 0.72, broad.b * 0.5 + mid.b * 0.5);
	col = mix(col, vec3(0.13, 0.115, 0.05) * (0.6 + 0.9 * fine.r), weeds * 0.8);
	// A few cracked corners.
	float crack = smoothstep(0.012, 0.0, abs(mid.r - 0.52 + (fine.a - 0.5) * 0.06)) * step(0.62, pick);
	col = mix(col, vec3(0.04, 0.035, 0.03), crack * 0.7);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, uv).xyz;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = clamp(orm.g - oil * 0.3, 0.3, 1.0);
	SPECULAR = 0.35;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
}
