shader_type spatial;
// Still, deep water: the lake behind the dam and the outflow below it. `flow` is how fast
// the ripples travel along +Z.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.035, 0.17, 0.20);
uniform vec3 lit : source_color = vec3(0.09, 0.30, 0.32);
uniform float flow = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 ripple(vec2 p, float size, vec2 drift) {
	// Slope of a noise layer, by differences.
	vec2 uv = p / size + drift * TIME;
	float e = 0.012;
	float h = texture(grime_tex, uv).r;
	return vec2(texture(grime_tex, uv + vec2(e, 0.0)).r - h, texture(grime_tex, uv + vec2(0.0, e)).r - h);
}

void fragment() {
	vec2 p = world.xz;
	vec2 slope = ripple(p, 5.3, vec2(0.012, 0.008 - flow * 0.12)) + ripple(p.yx, 8.1, vec2(-0.009 - flow * 0.08, 0.011));
	slope += 0.7 * ripple(p, 1.7, vec2(-0.02, 0.017 - flow * 0.3));
	float dist = length(VERTEX);
	slope *= 1.1 / (1.0 + dist * 0.008);
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
	float wind = texture(grime_tex, p / 95.0 + TIME * 0.0015).r;
	ALBEDO = mix(deep, lit, smoothstep(0.35, 0.75, wind + slope.x * 2.0) * 0.6);
	ROUGHNESS = mix(0.10, 0.24, smoothstep(0.4, 0.65, wind));
	SPECULAR = 0.55;
}
