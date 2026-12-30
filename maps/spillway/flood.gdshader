shader_type spatial;
render_mode cull_disabled;
// The flood below the dam as a function of `clock`, seconds since the gate went: a wall of
// water runs out from the foot of the dam, then the valley fills behind it.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float level = -0.45;
uniform float river = -2.6;
uniform vec2 foot = vec2(0.0, -13.0);
uniform vec3 mud : source_color = vec3(0.27, 0.235, 0.165);
uniform vec3 mud_dark : source_color = vec3(0.165, 0.145, 0.10);
uniform vec3 sky : source_color = vec3(0.62, 0.70, 0.72);
uniform vec3 foam_colour : source_color = vec3(0.80, 0.78, 0.70);

varying vec3 world;
varying float crest;

const float START = 1.15;
const float SPEED = 26.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length((w.xz - foot) * vec2(0.9, 1.0));
	float front = SPEED * (clock - START);
	float behind = smoothstep(0.0, 7.0, front - d);
	float full = smoothstep(START, 5.0, clock);
	float y = mix(river - 0.4, mix(level - 1.0, level, full), behind);
	float off = (d - front + 4.0) / 4.2;
	float wave = exp(-off * off) * step(START, clock);
	wave *= 2.9 * (1.0 - smoothstep(48.0, 95.0, d)) * smoothstep(0.0, 6.0, front);
	y += wave;
	crest = clamp(wave * 0.7, 0.0, 1.0);
	VERTEX.y = y - MODEL_MATRIX[3].y;
	world = vec3(w.x, y, w.z);
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(c), hash(c + vec2(1, 0)), f.x), mix(hash(c + vec2(0, 1)), hash(c + vec2(1, 1)), f.x), f.y);
}

// Foam drawn out into thin, curling lines, as it lies on water after a fall.
float lace(vec2 p) {
	vec2 warp = vec2(smooth_noise(p * 0.45 + TIME * 0.12), smooth_noise(p * 0.45 + 19.0 - TIME * 0.1));
	vec2 q = p * vec2(0.6, 0.85) + warp * 3.4;
	float line = 1.0 - abs(smooth_noise(q) + smooth_noise(q * 2.1 + 7.0) * 0.5 - 0.75) * 7.0;
	return smoothstep(0.25, 0.8, line * (0.1 + 1.25 * smooth_noise(p * 0.62 + warp * 2.0)) - 0.12 * smooth_noise(p * 5.0));
}

// The surface as it looks after drifting `run` metres: x and y tilt it, z is its lace.
vec3 water(vec2 p, vec2 run) {
	vec2 q = p - run;
	vec4 n1 = texture(grime_tex, q / 9.0);
	vec4 n2 = texture(grime_tex, q.yx / 4.1 + 0.3);
	vec4 n4 = texture(grime_tex, mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * q / 13.7);
	return vec3(n1.r - n2.a, n1.a - n2.r, n1.a * 0.34 + n2.r * 0.3 + n4.r * 0.36);
}

// Slope of small waves, by differences, as on the lake.
vec2 ripple(vec2 p, float size, vec2 drift) {
	vec2 uv = p / size + drift * TIME;
	float h = texture(grime_tex, uv).r;
	return vec2(texture(grime_tex, uv + vec2(0.012, 0.0)).r - h, texture(grime_tex, uv + vec2(0.0, 0.012)).r - h);
}

void fragment() {
	vec2 p = world.xz;
	vec2 from = p - foot;
	float d = length(from);
	vec2 way = normalize(from + vec2(0.0, 6.0)) * mix(3.2, 0.9, smoothstep(10.0, 70.0, d));
	// Two drifts that take turns, so the pattern never stretches however long it runs.
	float turn = TIME * 0.4;
	float k1 = fract(turn);
	float k2 = fract(turn + 0.5);
	vec3 a = water(p, way * (k1 - 0.5) * 2.5);
	vec3 b = water(p + 37.0, way * (k2 - 0.5) * 2.5);
	vec3 w = mix(a, b, abs(k1 * 2.0 - 1.0));
	vec4 broad = texture(grime_tex, p / 31.0 - vec2(0.0, TIME * 0.01));
	float churn = exp(-max(d - 6.0, 0.0) / 17.0);
	float far = 1.0 - smoothstep(26.0, 74.0, d);
	float drawn = mix(lace(p - way * (k1 - 0.5) * 2.5), lace(p + 37.0 - way * (k2 - 0.5) * 2.5), abs(k1 * 2.0 - 1.0));
	float foam = smoothstep(0.54 - churn * 0.16, 0.72 - churn * 0.12, w.z + (broad.r - 0.5) * 0.3);
	foam *= clamp(churn * 1.4, 0.0, 1.0);
	foam = max(foam, drawn * (0.07 + 0.72 * far));
	foam = max(foam, crest * smoothstep(0.25, 0.6, w.z + crest * 0.3));
	vec2 chop = ripple(p, 6.1, vec2(0.02, -0.16)) + ripple(mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * p, 9.3, vec2(-0.06, -0.09));
	chop += ripple(mat2(vec2(0.68, -0.73), vec2(0.73, 0.68)) * p, 3.4, vec2(0.15, -0.15));
	vec2 slope = chop * 0.8 + w.xy * mix(0.02, 0.5, max(churn, crest));
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	vec3 col = mix(mud_dark, mud, clamp(0.25 + broad.r * 0.7 + slope.x, 0.0, 1.0));
	// Seen from above, water shows as ripples that catch the sky.
	float sheen = smoothstep(-0.05, 0.3, chop.x + chop.y) * 0.12;
	col = mix(col, sky, sheen);
	ALBEDO = mix(col, foam_colour, clamp(foam, 0.0, 1.0) * 0.85);
	ROUGHNESS = mix(0.36, 0.85, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.3;
}
