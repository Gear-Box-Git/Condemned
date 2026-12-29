shader_type spatial;
render_mode diffuse_lambert_wrap;
// The avalanche as a pure function of `clock`. The mesh is the settled snow; UV2.x is how
// deep it lies there and UV2.y when the front arrives. COLOR.r is 1 where it is broken blocks.

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D data_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;

varying vec3 world;
varying float moving;

void vertex() {
	float since = clock - UV2.y;
	float k = clamp(since / 0.55, 0.0, 1.0);
	float rise = k * k * (3.0 - 2.0 * k);
	float front = exp(-pow((since - 0.32) / 0.30, 2.0)) * step(0.0, since) * min(UV2.x, 1.0);
	vec2 roll = VERTEX.xz * 0.021 + vec2(0.05, -0.32) * clock;
	float boil = (textureLod(grime_tex, roll, 4.0).a + textureLod(grime_tex, roll.yx * 2.3 + 0.4, 4.0).r - 1.0) * 2.4;
	moving = clamp(1.0 - (since - 0.3) / 0.9, 0.0, 1.0);
	VERTEX.y += -UV2.x * (1.0 - rise) + front * (2.4 + 1.3 * boil) + moving * rise * boil * 0.4 * clamp(UV2.x, 0.0, 1.0);
	// Before it comes, the snow it will be lies under the ground.
	VERTEX.y -= since <= 0.0 ? 1.0 : 0.0;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec3 d = texture(data_tex, world.xz / 4.0).rgb;
	vec3 wide = texture(data_tex, world.zx / 9.0).rgb;
	float open = clamp(d.r * 0.55 + wide.r * 0.45, 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.55, 0.76), vec3(0.80, 0.835, 0.89), smoothstep(0.12, 0.8, open));
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	flat_n *= sign(dot(flat_n, VIEW));
	NORMAL = normalize(mix(NORMAL, flat_n, max(moving, COLOR.r * 0.35)));
	NORMAL_MAP = mix(texture(normal_tex, world.xz / 4.0).xyz, texture(normal_tex, world.zx / 9.0).xyz, 0.5);
	NORMAL_MAP_DEPTH = 1.5;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	AO = mix(1.0, open, 0.6);
	AO_LIGHT_AFFECT = 0.2;
	BACKLIGHT = vec3(0.05, 0.07, 0.10);
}
