shader_type spatial;
// Every solid surface. UV is in metres; `metres` is how much one texture tile covers.
// COLOR.rgb tints where the texture's mask says so (paint chips stay rusty), and
// 1 - COLOR.a is dirt baked into the model: under sills, below ledges, at the ground.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metres = 2.0;
uniform float depth = 1.0;
uniform float metal = 0.0;
uniform float shine = 0.5;
uniform float rough_scale = 1.0;
/// Large soft light and dark areas, so no wall is one flat colour.
uniform float blotch = 0.35;
uniform float runs = 0.3;
uniform vec3 dirt_colour : source_color = vec3(0.17, 0.14, 0.115);
/// Splashed earth on the bottom metre of a wall.
uniform float splash = 0.0;

group_uniforms coat;
/// Old paint or render flaking off the surface beneath. 0 is bare.
uniform float coat = 0.0;
uniform vec3 coat_colour : source_color = vec3(0.6, 0.68, 0.7);
uniform sampler2D coat_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms chimney;
/// Things that move must not take their weathering from where they stand.
uniform bool anchored = true;
/// 0 sound, 1 first cracks, 2 all of them. The mask wraps once round and once up.
uniform float cracked = 0.0;
uniform float sooty = 0.0;
uniform vec2 crack_span = vec2(12.0, 34.0);
uniform sampler2D crack_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world;
varying flat float shift;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shift = anchored ? fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.291))) : 0.4;
}

void fragment() {
	vec2 uv = UV / metres;
	vec3 base = texture(albedo_tex, uv).rgb;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).xyz;
	vec2 far_uv = UV * 0.043 + shift * vec2(3.7, 1.9);
	vec4 broad = texture(grime_tex, far_uv);
	vec4 fine = texture(grime_tex, UV * 0.21 + shift);
	base *= mix(vec3(1.0), COLOR.rgb, orm.b) * tint;
	float rough = orm.g;
	float nd = depth;

	if (coat > 0.0) {
		float where = broad.r * 0.62 + texture(grime_tex, UV * 0.13 + shift * 5.0).a * 0.38;
		where += (fine.b - 0.5) * 0.10 + (orm.r - 0.6) * 0.05;
		float gone = 1.0 - coat;
		float on = smoothstep(gone - 0.006, gone + 0.006, where);
		float lip = on * (1.0 - smoothstep(gone + 0.004, gone + 0.022, where));
		vec3 paint = texture(coat_tex, UV / 3.0).rgb * coat_colour;
		paint *= 0.86 + 0.14 * orm.r;
		paint = mix(paint, paint * 1.12 + 0.02, lip);
		base = mix(base * (1.0 - 0.35 * (1.0 - on) * smoothstep(gone - 0.03, gone, where)), paint, on);
		rough = mix(rough, 0.72, on);
		nd *= mix(1.0, 0.5, on);
	}

	float dark = smoothstep(0.42, 0.72, broad.a) * blotch;
	float run = smoothstep(0.46, 0.78, texture(grime_tex, vec2(UV.x * 0.29 + shift, UV.y * 0.06)).g);
	base *= 1.0 + (broad.r - 0.5) * blotch * 0.9;
	base = mix(base, base * dirt_colour * 2.6, dark * 0.6);
	base = mix(base, dirt_colour * 0.8, run * runs * 0.55);
	float baked = (1.0 - COLOR.a) * (0.55 + 0.75 * smoothstep(0.35, 0.65, fine.g));
	base = mix(base, dirt_colour * 0.65, clamp(baked, 0.0, 0.9));
	float low = 1.0 - smoothstep(0.0, 0.5 + fine.a * 1.6, world.y);
	base = mix(base, vec3(0.30, 0.245, 0.185), low * splash * 0.75);

	if (sooty > 0.0) {
		// Smoke-blackened mouth, paler and rain-washed below.
		float top = smoothstep(crack_span.y * 0.72, crack_span.y, -UV.y + (broad.a - 0.5) * 9.0);
		base = mix(base, base * vec3(0.36, 0.33, 0.32), top * sooty * 0.8);
	}
	if (cracked > 0.0) {
		vec3 c = texture(crack_tex, vec2(UV.x / crack_span.x, UV.y / crack_span.y)).rgb;
		float open = max(c.r * min(cracked, 1.0), c.g * clamp(cracked - 1.0, 0.0, 1.0));
		base = mix(base, base * 1.35 + 0.03, c.b * 0.35 * step(0.02, open + c.b * min(cracked, 1.0) * c.r));
		base = mix(base, vec3(0.012, 0.010, 0.009), smoothstep(0.15, 0.55, open));
	}

	ALBEDO = base;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = nd;
	ROUGHNESS = clamp(rough * rough_scale + low * splash * 0.1, 0.04, 1.0);
	METALLIC = metal * orm.b;
	SPECULAR = shine;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
}
