shader_type spatial;
render_mode depth_draw_opaque;
// The sea off Breaker's Beach. The shore runs along x; `floor_z` and `slope` describe the
// beach under it (level inland), so the water knows how deep it is without reading the depth buffer.

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.03, 0.27, 0.29);
uniform vec3 shallow : source_color = vec3(0.22, 0.52, 0.47);
uniform vec3 foam_colour : source_color = vec3(0.93, 0.95, 0.92);
/// Where the beach starts to fall away, how fast, and its height there.
uniform float floor_z = -44.0;
uniform float slope = 0.05;
uniform float floor_y = -0.06;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = world.xz;
	float swash = 0.5 + 0.5 * sin(TIME * 0.55 + texture(grime_tex, vec2(p.x / 90.0, 0.2)).r * 7.0);
	float depth = world.y - (floor_y - max(floor_z - p.y, 0.0) * slope) + (swash - 0.5) * 0.10;
	float wob = (texture(grime_tex, p / 47.0 + vec2(TIME * 0.004, 0.0)).a - 0.5);
	vec4 lace = texture(grime_tex, p / 6.0 + vec2(TIME * 0.012, TIME * 0.02));
	float out_at = floor_z - p.y;

	vec3 col = mix(shallow, deep, smoothstep(0.1, 1.9, depth + wob * 0.9));
	col *= 0.9 + 0.35 * texture(grime_tex, p / 130.0 + TIME * 0.002).r;

	// Breakers: long lines rolling in, ragged, thinning out to sea.
	float phase = out_at / 15.0 + TIME * 0.075 + wob * 1.5 + texture(grime_tex, vec2(p.x / 160.0, 0.6)).r * 1.6;
	float roll = fract(phase);
	float crest = smoothstep(0.86, 0.96, roll) * (1.0 - smoothstep(0.96, 1.0, roll));
	float trail = smoothstep(0.55, 0.95, roll) * smoothstep(0.52, 0.72, lace.a);
	float near_shore = 1.0 - smoothstep(16.0, 62.0, out_at);
	float broken = smoothstep(0.35, 0.6, texture(grime_tex, vec2(p.x / 37.0, floor(phase) * 0.37)).a);
	float foam = (crest * (0.45 + lace.r) + trail * 0.35) * near_shore * broken;
	// The lace where it runs out on the sand.
	float rim = 1.0 - smoothstep(0.0, 0.11, depth);
	foam = max(foam, rim * smoothstep(0.35, 0.6, lace.a + rim * 0.25));
	foam = clamp(foam, 0.0, 1.0);

	ALBEDO = mix(col, foam_colour, foam);
	vec3 a = texture(normal_tex, p / 12.0 + vec2(TIME * 0.012, TIME * 0.03)).xyz;
	vec3 b = texture(normal_tex, p.yx / 21.0 + vec2(-TIME * 0.018, TIME * 0.011)).xyz;
	NORMAL_MAP = (a + b) * 0.5;
	NORMAL_MAP_DEPTH = 0.9 - foam * 0.4;
	ROUGHNESS = mix(0.14, 0.85, foam);
	SPECULAR = 0.5;
	ALPHA = clamp(smoothstep(-0.005, 0.05, depth) * mix(0.55, 1.0, smoothstep(0.0, 0.7, depth) + foam), 0.0, 1.0);
}
