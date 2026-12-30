// Foam shared by the flood and the surge of the solo job.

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
